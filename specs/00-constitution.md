# BBMA Oma Ally EA — Constitution

> The rules in this file cannot be broken. Every spec, plan, task, and line of code must follow them.
> You may only change this file on purpose: bump the version and add a line to the Amendment Log.

**Version:** 1.0.0
**Status:** Draft
**Date:** 2026-12-01

---

## 1. Purpose

Build an MQL5 Expert Advisor for MetaTrader 5 that trades the BBMA (Oma Ally) method using
clear, deterministic rules that can be tested. Every trade the EA takes must trace back to a written rule in `specs/`.

## 2. Scope of v1

| Item | v1 Decision |
|---|---|
| Setup | **Reentry only** |
| Context timeframe (HTF) | **M15** — sets direction and confirms the Reentry context |
| Entry timeframe (LTF) | **M5** — gives the entry trigger |
| Direction | Buy and Sell |
| Trading hours | 24h, except a blocked window around **high-impact news** (USD events) |
| Symbols | Chart symbol; v1 is designed and verified on **XAUUSD** (broker suffixes allowed, e.g. `XAUUSDm`, `GOLD`) |
| CSAK / CSM | **Detected as building blocks only.** Reentry needs them (M15 context + M5 confirmation), but the EA never trades CSAK/CSM on their own in v1 |
| Other setups (Extreme, MHV, Momentum, standalone CSAK/CSM, …) | **Out of scope.** Add only after v1 passes the Verification Gate (§7) |

Anything not listed in this table is out of scope for v1.

## 3. Core Principles

### P1 — Spec before code
No code is written for behavior that isn't described in `specs/`. To change behavior, update the spec,
then the plan and tasks, then the code. If the code and the spec disagree, the code has the bug until
the spec is changed.

### P2 — Determinism
The same price data and the same inputs must always give the same signals and the same orders.
No randomness, and no behavior that depends on when the EA was attached to the chart.

### P3 — Closed bars only, no repaint
Every signal is calculated from **closed bars** (index ≥ 1). The forming bar (index 0) is never used for
a signal decision. For multi-timeframe logic, the EA uses only the **last closed M15 bar**, never the
M15 bar that is still forming.

### P4 — Every term is defined exactly
Every BBMA term (Reentry, Top/Bottom BB, MA5/MA10 High/Low, EMA50, …) has one exact definition in
`specs/01-glossary.md` or `specs/02-patterns/`. Definitions use bar indices and comparison operators
(`>`, `>=`, …), not descriptive words. If something could be read more than one way, record the chosen
reading in that file's **Decisions** section.

### P5 — Pure logic separate from side effects
Pattern detection and signal logic are **pure functions**: price arrays go in, a signal struct comes
out. They never call the trade API, never touch global state, and never read the chart. Order sending,
position management, and logging are separate layers. This is what makes the logic testable.

### P6 — No magic numbers
Every tunable value (periods, deviations, risk %, SL/TP rules, spread limits, sessions) is an `input`
listed in `specs/05-inputs.md` with its default value and allowed range. Fixed BBMA definitions
(e.g., BB 20/2) are named constants and are documented in the glossary.

### P7 — Every decision is observable
Every signal, whether taken or not, is logged to CSV with: time, symbol, timeframe, setup, direction,
key indicator values, decision, and the reason for any rejection. If a trade can't be explained from
the log, that counts as a defect.

## 4. Risk & Safety Principles

- **R1** — Every order goes out with a stop loss. No order is ever sent without one.
- **R2** — Lot size: **risk % of equity** using the SL distance [default], or a fixed lot when `InpFixedLot > 0`.
- **R2a** — SL/TP mode (input): (a) fixed SL/TP distance, or (b) pattern-based SL/TP. **v1 implements (a) only**;
  (b) is out of scope until it is defined in a spec.
  SL/TP inputs are in **pips**, with a fixed pip size `PIP_SIZE = 0.10` price (glossary §1). The pip size is
  a constant, never taken from the broker's digits, so 100 pips means the same distance (10.00) on every
  broker. All distances are inputs (P6).
- **R3** — Maximum one open position per symbol per magic number in v1.
- **R4** — Before every order, the EA checks the spread limit, margin, broker stop levels, and lot step and min/max. If a check fails, the EA skips the trade and logs why. It never forces the order through.
- **R5** — The EA uses a unique magic number and touches only its own positions.
- **R6** — The EA must recover correctly after a restart or disconnect. It rebuilds its state from open positions and history and never relies only on in-memory state.

## 5. Engineering Standards

- Language: MQL5. Use the `CTrade` class for orders.
- Layout:
  - `src/Experts/` — EA entry point (thin; it only wires the modules together)
  - `src/Indicators/` — the signal visualizer indicator
  - `src/Include/BBMA/` — modules (`.mqh`)
  - `src/Scripts/` — test runners
- Module boundaries: `Indicators → PatternDetector → SignalEngine → RiskManager → TradeExecutor`, with `Logger` used by all of them.
- Every function that implements a spec rule has a comment pointing to that rule, e.g. `// spec: 02-patterns/reentry.md#R-BUY-3`.
- Compile with **0 errors and 0 warnings**.
- Indicator handles are created once in `OnInit` and released in `OnDeinit`, never created per tick.
- Heavy logic runs only once per new bar, not on every tick.

## 6. Testing Principles

- **T1 — Indicator first.** A visual indicator (`BBMA_Signals.mq5`) using the same `PatternDetector`
  must exist and be checked by eye before the EA places any trades.
- **T2 — Golden cases.** `specs/acceptance/golden-cases.csv` holds hand-checked historical examples
  (symbol, TF, bar time, expected signal or *no* signal). They must include both positive and negative cases.
- **T3 — Automated check.** `RunGoldenTests.mq5` runs the detector on every golden case and must report 100% pass.
- **T4 — Tester runs.** Use the Strategy Tester with "Every tick based on real ticks". Save the reports to `docs/backtests/` with the version and the input settings.
- **T5 — Spec compliance comes before profit.** A test passes when the EA does what the spec says.
  Profitability is judged separately. If the strategy needs to change, change it in the spec.

## 7. Verification Gate (must pass before adding a new setup)

v1 (Reentry M15→M5) is **verified** only when all of the following are true:

1. [ ] Every Reentry rule in the spec has at least one acceptance criterion.
2. [ ] Golden cases: ≥ 30 positive and ≥ 20 negative cases, with 100% pass.
3. [ ] The indicator matches manual chart reading on a reviewed sample of [DECIDE: N] signals.
4. [ ] The Strategy Tester run over 2026-01-01 → 2026-11-30 on XAUUSD has no unexplained trades (P7).
5. [ ] R1–R6 are each covered by a test or a documented manual check.
6. [ ] The build is clean (0 errors, 0 warnings).

Only after this gate passes may a new setup spec (e.g., Extreme) be started.

## 8. Change Process

1. Open a change note: what changes, why, and which spec sections it affects.
2. Update the spec, including its Decisions section and acceptance criteria.
3. Update the plan and tasks.
4. Implement.
5. Re-run the golden tests and the affected tester runs.
6. Bump the version: **MAJOR** for a new setup or a breaking change to a rule, **MINOR** for a new input or option, **PATCH** for a bug fix with no rule change.

## 9. Open Decisions (resolve before writing specs/02)

| ID | Question | Answer |
|---|---|---|
| D1 | Risk % per trade (default)? | **1.0%** of equity |
| D2 | Max spread allowed? | **10 pips** (= 1.00 price on XAUUSD) |
| D3 | Trading sessions / time filter, or 24h? | **24h**, avoid high-impact news (window: see D8/D9) |
| D4 | Primary symbols for testing? | **XAUUSD** |
| D5 | Backtest period for the Verification Gate? | **2026-01-01 → 2026-11-30** (end date fixed so results are reproducible, P2) |
| D6 | Your Reentry reference? | Owner's rule set, recorded in `01-glossary.md` §3 and `02-patterns/reentry.md` |
| D7 | Indicator settings? | **BB(20, 2.0, close)**; **MA5/MA10 LWMA** on High and on Low; **EMA50** (price source: see glossary) |
| D8 | News window: how many minutes before/after a high-impact event to block? | **10 min before, 10 min after** |
| D9 | News data source in the Strategy Tester? | **CSV file** of high-impact events (see `03-news-filter.md`) |

## Amendment Log

| Version | Date | Change |
|---|---|---|
| 1.0.0 | 2026-12-01 | Initial constitution. v1 scope = Reentry, M15 → M5. |
| 1.0.0 | 2026-12-01 | (Draft edit) Symbol fixed to XAUUSD; R2 split into lot mode (R2) and SL/TP mode (R2a); fixed SL/TP as price distance. |
| 1.0.0 | 2026-12-01 | (Draft edit) D1–D7 answered; CSAK/CSM allowed as building blocks for Reentry; news filter added to scope; D8–D9 opened. |
| 1.0.0 | 2026-12-01 | (Draft edit) D2 changed by owner to 1.00; v1 uses fixed SL/TP only (R2a). |
| 1.0.0 | 2026-12-01 | (Draft edit) Inputs simplified to 9 (see `05-inputs.md`); R2 lot mode now set by `InpFixedLot`. |
| 1.0.0 | 2026-12-01 | (Draft edit) SL/TP inputs changed to pips (`PIP_SIZE = 0.10`); spread stays a price distance. |
| 1.0.0 | 2026-12-01 | (Draft edit) Max spread also in pips (`InpMaxSpreadPips = 10`). |
| 1.0.0 | 2026-12-01 | (Draft edit) D8 = ±10 min news window; D9 = CSV news data. All open decisions answered. |
