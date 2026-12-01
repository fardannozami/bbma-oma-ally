# BBMA Oma Ally EA — Architecture Plan (v1)

> HOW the specs in `specs/` are built. This file changes when the design changes; behavior changes go
> to `specs/` first (Constitution P1).

**Version:** 0.1.0 (Draft)
**Date:** 2026-12-01
**Implements:** Constitution 1.0.0, Glossary 0.2.0, Reentry 0.1.0, News Filter 0.1.0, Inputs 0.1.0

---

## 1. Module Overview

```
                ┌───────────────────── BBMA_EA.mq5 (thin wiring) ─────────────────────┐
                │ OnInit: create modules, recover state   OnTick: new-bar dispatcher  │
                └──────┬──────────────────────────┬──────────────────────────┬────────┘
                       │ closed bars              │ engine actions           │
                ┌──────▼──────┐   BarData   ┌─────▼─────────┐  EntryIntent  ┌▼──────────────┐
                │ IndicatorSet├────────────►│ Patterns      │               │ EntryGate     │
                │ (M15 + M5)  │             │ (pure)        │               │ news, spread, │
                └─────────────┘             └─────┬─────────┘               │ position (R3) │
                                                  │ BarClass                └──────┬────────┘
                                            ┌─────▼─────────┐                      │ allowed
                                            │ ReentryEngine │                ┌─────▼────────┐
                                            │ (pure state   ├── EntryIntent─►│ RiskManager  │
                                            │  machine)     │                │ lot, SL/TP   │
                                            └───────────────┘                └─────┬────────┘
                                                                                   │ OrderRequest
                    Logger (CSV) ◄──── every module reports events          ┌─────▼────────┐
                                                                            │TradeExecutor │
                    NewsFilter (CSV / Calendar) ──► EntryGate               │ (CTrade)     │
                                                                            └──────────────┘
```

| Module | File | Pure? | Responsibility | Specs |
|---|---|---|---|---|
| Types | `src/Include/Types.mqh` | yes | Enums, structs (`BarData`, `BarClass`, `EngineState`, `EntryIntent`, …) | — |
| Constants | `src/Include/Constants.mqh` | yes | BB/MA/EMA settings, TFs, replay depth | Inputs §2 |
| IndicatorSet | `src/Include/IndicatorSet.mqh` | no | Creates handles once per TF; fills `BarData` for closed bars | Glossary §2, Const. §5 |
| Patterns | `src/Include/Patterns.mqh` | **yes** | Classifies one bar: CSAK/CSM/Rejection buy/sell | Glossary §3 |
| ReentryEngine | `src/Include/ReentryEngine.mqh` | **yes** | State machine: context, Reentry, pending, confirmation | Reentry §2–5 |
| NewsFilter | `src/Include/NewsFilter.mqh` | no | Loads events (CSV / Calendar); `IsBlocked(time)` | News §1–3 |
| EntryGate | `src/Include/EntryGate.mqh` | no | Runs news, spread, position, margin checks; returns allow/deny + reason | R3, R4, RE-ENT-3 |
| RiskManager | `src/Include/RiskManager.mqh` | no | Lot size, SL/TP prices, broker limits | R1, R2, R2a, RE-TM |
| TradeExecutor | `src/Include/TradeExecutor.mqh` | no | Sends orders via `CTrade`, sets magic and comment | R5 |
| Logger | `src/Include/Logger.mqh` | no | Signal/decision CSV | P7 |
| Recovery | `src/Include/Recovery.mqh` | no | Rebuilds engine state on start | R6 |

**Pure** modules take data in and return data out. They never call `iMA`, `CopyBuffer`, `TimeCurrent`,
`PositionSelect`, or any trade function (Constitution P5). This lets test scripts feed them
hand-made data.

## 2. Core Data Types

```cpp
struct BarData {                 // one CLOSED bar plus its indicator values
   datetime time;                // bar open time
   double   o, h, l, c;
   double   bbTop, bbMid, bbLow;
   double   ma5h, ma10h, ma5l, ma10l, ema50;
};

struct BarClass {                // output of Patterns for one bar
   datetime time;
   bool csakBuy, csakSell, csmBuy, csmSell;
   bool rejLow, rejHigh;
};

enum EngineEvent { EV_CONTEXT_START, EV_CONTEXT_END, EV_REENTRY, EV_REENTRY_MAX_REACHED,
                   EV_PENDING_REPLACED, EV_PENDING_CANCELLED, EV_CONFIRMED };

struct EntryIntent {             // produced when a pending Reentry is confirmed on M5
   int      dir;                 // +1 buy, -1 sell
   datetime reentryTime;         // M15 Reentry bar open time (the trade's identity)
   datetime confirmTime;         // M5 confirming bar open time
};
```

`Patterns` API (all `bool`, all pure):

```cpp
BarClass Classify(const BarData &cur, const BarData &prev);   // prev needed for CSAK "first bar" (G3)
```

`ReentryEngine` API:

```cpp
void OnM15Bar(const BarClass &bc, EngineEventList &out);
bool OnM5Bar (const BarClass &bc, datetime closeTime, EngineEventList &out, EntryIntent &intent);
void OnEntryOpened(datetime t, EngineEventList &out); // RE-ENT-2: entry_count += 1, clears pending (only after a successful open)
void SetPositionOpen(bool open); // RE-SIG-1.6: rejections are ignored while a position is open
EngineState GetState() const;    // for logging and recovery checks
```

`BarMerge.mqh` holds `MergeRun(engine, m15[], m5[], sink)`: it feeds both timeframes in close-time order
(M15 first on ties, RE-ORD-1) and hands confirmations to a `CMergeSink` (EA, indicator, replay, tests),
with an `isLatest` flag for RE-ENT-4.

The engine knows nothing about prices, news, or positions. `EntryGate` decides whether an
`EntryIntent` becomes an order. When it doesn't, the engine keeps the pending Reentry (RE-ENT-3).

## 3. Event Loop

`OnTick` does almost nothing until a new **M5** bar opens. Then, in this order:

1. **Catch up.** Find every M15 and M5 bar that closed since the last processed bar (normally one M5
   bar, plus one M15 bar every third time).
2. **Merge by close time.** Process bars in ascending close time. When an M15 bar and an M5 bar close
   at the **same time** (e.g. both close at 10:15), the **M15 bar is processed first** (RE-ORD-1).
3. For each bar: `IndicatorSet` → `Patterns.Classify` → `ReentryEngine.OnM15Bar/OnM5Bar` → `Logger`.
4. If the engine returns an `EntryIntent` **from the most recent closed M5 bar** (bar 1):
   `EntryGate` → `RiskManager` → `TradeExecutor`. The order goes out on the first tick of the new
   bar, which is "the open of the next M5 bar" (RE-ENT-1).
5. An `EntryIntent` from an **older** bar (found during catch-up after a disconnect) is stale. It is
   logged and treated like a blocked entry: the pending Reentry stays (RE-ENT-4).

This means heavy work runs once per M5 bar, never per tick (Constitution §5).

## 4. Indicators

- `IndicatorSet` holds one handle per indicator per TF: `iBands`, 4× `iMA` LWMA (High/Low × 5/10),
  `iMA` EMA50, created in `OnInit`, released in `OnDeinit`.
- Before reading, it checks `BarsCalculated(handle) >= needed`. If data isn't ready, it returns
  "not ready" and the EA waits for the next tick. It never reads partial buffers.
- Buffers are read with `CopyBuffer` starting at shift 1 (closed bars only, P3).

## 5. State Recovery (R6)

The M15 context has no time limit (RE-CTX-4), so the engine state depends on history.

1. On `OnInit` (and after a reconnect), create a **fresh** engine.
2. **Replay** the last `REPLAY_M15_BARS` (constant, default 2000 ≈ 4 weeks) M15 bars and the
   matching M5 bars through the same merge loop as §3, with trading disabled.
3. Replay links trades to their context and Reentry through the **order comment**:
   `BBMA|<ctx_start>|<reentry_time>` (Unix seconds, 26 chars, within the 31-char limit). During replay,
   every entry deal with this magic is applied at its time: `OnEntryOpened()` for the matching Reentry,
   and `SetPositionOpen()` for the time the position was open. So `entry_count` and RE-SIG-1.6 survive
   restarts (RE-ENT-2, RE-D7).
4. Replay gives the same state the EA would have had if it had never stopped (P2). The tester uses the
   same path, so the backtest starts with a context already built from earlier data.

## 6. Risk & Order Placement

- **Lot (risk mode):** `risk_money = equity × InpRiskPercent / 100`;
  `sl_dist = InpSLPips × PIP_SIZE`; `loss_per_lot = sl_dist / SYMBOL_TRADE_TICK_SIZE × SYMBOL_TRADE_TICK_VALUE_LOSS`;
  `lot = floor(risk_money / loss_per_lot / volume_step) × volume_step`.
  If `lot < SYMBOL_VOLUME_MIN` → **skip and log** (never round up to the minimum, R4). Clamp to `VOLUME_MAX`.
- **SL/TP:** based on the expected fill price (Ask for buy, Bid for sell) ± `InpSLPips × PIP_SIZE` /
  `InpTPPips × PIP_SIZE`, normalized to tick size. Checked against `SYMBOL_TRADE_STOPS_LEVEL`. If too close → skip and log.
- **Order:** `CTrade` with magic `InpMagic`, filling mode taken from `SYMBOL_FILLING_MODE`, deviation
  as a constant. SL/TP are sent **with** the order (R1), never added afterwards.
- **Margin:** `OrderCalcMargin` vs free margin before sending.

## 7. News Filter

- On init, load events into a sorted array of `datetime` (server time).
  - In the tester (`MQLInfoInteger(MQL_TESTER)`): read `NEWS_FILE`
    from `FILE_COMMON`.
  - Live: `CalendarValueHistory` for the coming days, refreshed
    once per hour.
- `IsBlocked(t)`: binary search for an event in `[t − after, t + before]`.
- Load failure with the filter on → EA stays in "no trading" mode and logs it (NEWS-SRC-2).
- `ExportNewsCsv.mq5` uses the same filter rules (currency, HIGH importance) to write the CSV.

## 8. Logging (P7)

One CSV row per event, in `FILE_COMMON` (so tester agents and live write to a known place):

```
time,tf,event,dir,reentry_time,ctx_start,entry_count,
o,h,l,c,bb_top,bb_mid,bb_low,ma5h,ma10h,ma5l,ma10l,ema50,decision,reason,ticket,lot,sl,tp
```

Events: every `BarClass` with a true flag, every engine event, every gate decision, every order result.

## 9. Visual Indicator (Constitution T1)

`Indicators/BBMA_Signals.mq5`, attached to an **M5** chart:
- Draws BB, MA5/10 High/Low, EMA50 for visual comparison with your existing BBMA indicator.
- Uses the **same** `Patterns.mqh` + `ReentryEngine.mqh` and the same merge loop (§3).
- Marks: M15 CSAK/CSM (context), M15 Reentry, M5 CSAK confirmation (entry arrow), cancellations.
- Indicator ↔ EA differences are impossible by design because they share code; the indicator is for
  comparing **our rules vs. your eye and your reference indicator**.

## 10. Testing

| Level | Tool | What it checks |
|---|---|---|
| Indicator values | `Scripts/TestIndicatorSet.mq5` | `IndicatorSet` values vs. BB/LWMA/EMA recalculated from raw prices |
| Pattern unit tests | `Scripts/TestPatterns.mq5` | Hand-made `BarData` → expected `BarClass` (every glossary rule, including the G3/G4 edge cases) |
| Engine unit tests | `Scripts/TestReentryEngine.mq5` | Hand-made `BarClass` sequences → expected events; one test per AC-01…AC-18 |
| Golden cases | `Scripts/RunGoldenTests.mq5` | Real bars from `specs/acceptance/golden-cases.csv` → expected classification/signal (T2, T3) |
| News tests | `Scripts/TestNewsFilter.mq5` | AC-N1…AC-N7 using a test CSV |
| Visual | `BBMA_Signals.mq5` | Manual comparison with charts (T1) |
| System | Strategy Tester, real ticks, 2026-01-01 → 2026-11-30 | Every trade explainable from the log (Gate §7.4) |

Each test script prints `PASS`/`FAIL` per case and a summary line. `./build.sh run <Script> [Period]`
starts MT5 (demo account) with a startup config, runs the script on XAUUSD, shuts MT5 down, and prints
the script's log lines, so tests can run from the command line.

## 11. Build & Repo Layout

```
src/
├── Experts/BBMA_EA.mq5
├── Indicators/BBMA_Signals.mq5
├── Include/*.mqh          # included as <BBMA_v1/…>
└── Scripts/{TestPatterns,TestReentryEngine,TestNewsFilter,RunGoldenTests,ExportNewsCsv}.mq5
```

- MT5: HFM Metatrader 5 under Wine, **portable mode**, data folder
  `~/.wine/drive_c/Program Files/HFM Metatrader 5/MQL5`.
- `./build.sh link` creates symlinks `MQL5/{Experts,Include,Indicators,Scripts}/BBMA_v1` → `src/…`, so the
  repo stays the only source of truth. The name `BBMA_v1` avoids the older project in `MQL5/*/BBMA`,
  which must not be touched.
- Includes use `#include <BBMA_v1/…>`.
- `./build.sh` compiles every `.mq5` with `MetaEditor64.exe /portable`, using paths relative to the MT5
  folder (MetaEditor does not produce a log for absolute paths through the symlinks). It fails on any
  error **or warning** (Constitution §5). Logs go to `build-logs/` (git-ignored).

## 12. Spec Rules Added by This Plan

The plan raised two behavior questions. They are added to `specs/02-patterns/reentry.md` as
**proposed** rules, because behavior belongs in the spec:

- **RE-ORD-1** — An M15 and M5 bar closing at the same time: process M15 first.
- **RE-ENT-4** — A confirmation found late (catch-up after disconnect) does not trade; the pending stays.
