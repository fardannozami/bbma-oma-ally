# Pattern Spec — Reentry (M15 context → M5 confirmation)

> Uses the building blocks in `01-glossary.md` §3. All bars are closed bars (Constitution P3).
> Rule IDs (e.g. `RE-CTX-1`) are what code comments reference (Constitution §5).

**Version:** 0.2.0 (Draft)
**Date:** 2026-12-01

---

## 1. Summary

1. **M15 context:** a CSAK or CSM on M15 sets the direction.
2. **M15 Reentry:** after that, a rejection of the MA5/10 zone in the same direction is a Reentry.
3. **M5 confirmation:** after the Reentry bar closes, the EA waits for a CSAK on M5 in the same direction.
4. **Entry:** market order at the open of the next M5 bar, SL 100 pips, TP 200 pips.
5. **Repeat:** after the position closes by SL or TP, the same M15 context can give another Reentry and
   another entry, until it is cancelled or `InpMaxReentry` successful entries have been opened.

Only **one position** is open at any time (Constitution R3).

Example (sell):

| Step | Event | EA |
|---|---|---|
| 1 | M15 CSM_SELL | SELL context starts, `entry_count = 0` |
| 2 | M15 rejection of MA5/10 High | Reentry SELL pending |
| 3 | M5 CSAK_SELL | Market SELL #1, `entry_count = 1` |
| 4 | #1 hits SL or TP | Context still SELL; wait for the next Reentry |
| 5 | M15 rejection of MA5/10 High again | Reentry SELL pending |
| 6 | M5 CSAK_SELL | Market SELL #2 if `InpMaxReentry` allows (`0` or ≥ 2) |
| — | M15 CSAK_BUY (or CSM_BUY) at any point | SELL context and all its remaining Reentries cancelled; BUY context starts |

Buy is described below. **Sell is the exact mirror** (swap High↔Low, Top↔Low BB, BUY↔SELL).

## 2. State

The EA keeps one **context** and at most one **pending Reentry**:

| Field | Meaning |
|---|---|
| `ctx_dir` | `NONE`, `BUY`, or `SELL` |
| `ctx_start` | Open time of the M15 bar that started the context |
| `entry_count` | Number of positions **successfully opened** in the current context |
| `pending` | The Reentry waiting for M5 confirmation (or none) |
| `pending_time` | Close time of the M15 Reentry bar (= its open time + 15 min) |
| `opp_csm_count` | Number of opposite-direction M5 CSM bars since `pending_time` |

State must be rebuilt from history on restart (Constitution R6), by replaying closed M15/M5 bars and
matching this EA's deals to their context (see plan §5).

## 3. Rules — M15 Context

- **RE-CTX-1** — When an M15 bar closes as **CSAK_BUY or CSM_BUY**, set `ctx_dir = BUY`,
  `ctx_start = that bar`, `entry_count = 0`, and cancel any pending Reentry.
- **RE-CTX-2** — A new CSAK_BUY / CSM_BUY while `ctx_dir = BUY` restarts the context (RE-CTX-1 again),
  so `entry_count` resets to 0. *(Decision RE-D4)*
- **RE-CTX-3** — When an M15 bar closes as **CSAK_SELL or CSM_SELL** while `ctx_dir = BUY`, the BUY
  context ends: the pending Reentry and **all remaining Reentry opportunities** of that context are
  cancelled, and a SELL context starts on that bar (RE-CTX-1 mirrored). *(Decision RE-D1)*
- **RE-CTX-4** — A context has **no time limit**. It ends only through RE-CTX-2 or RE-CTX-3. It does
  **not** end when a position opens or closes.
- **RE-CTX-5** — A context change never touches an open position. It keeps its SL/TP (RE-TM-3).

## 4. Rules — M15 Reentry

- **RE-SIG-1** — An M15 bar `j` is a **REENTRY_BUY** when all of these are true:
  1. `ctx_dir = BUY`
  2. bar `j` is **after** `ctx_start` (the context bar itself cannot be a Reentry)
  3. bar `j` is **REJECT_LOW** (glossary §3.3)
  4. bar `j` is not itself a CSAK/CSM (if it is, the context rules apply instead)
  5. `InpMaxReentry = 0` **or** `entry_count < InpMaxReentry`. Otherwise the bar is logged as
     "max entries reached" and ignored.
  6. **No position** of this EA is open when bar `j` closes. A rejection while a position is open is
     logged and ignored; after SL/TP a **new** rejection is needed. *(Decision RE-D14)*
- **RE-SIG-2** — On REENTRY_BUY: set `pending = REENTRY_BUY`, `pending_time = close time of bar j`,
  `opp_csm_count = 0`.
- **RE-SIG-3** — A new REENTRY_BUY while one is already pending replaces it (fresh `pending_time`,
  `opp_csm_count = 0`). *(Decision RE-D5)*
- **RE-SIG-4** — Reentry **signals are not counted**. Only successfully opened positions count
  toward `InpMaxReentry` (RE-ENT-2). *(Decision RE-D7)*

## 5. Rules — M5 Confirmation & Entry

Only M5 bars that **open at or after `pending_time`** are considered.

- **RE-CONF-1** — The pending REENTRY_BUY is **confirmed** by the first such M5 bar that closes as
  **CSAK_BUY**. A CSM_BUY on M5 does **not** confirm.
- **RE-CONF-2** — The pending Reentry **fails** (cancelled, logged) when either:
  1. the M15 context ends (RE-CTX-3), or
  2. `opp_csm_count` reaches `OPP_CSM_CANCEL` (fixed **2**): each M5 bar that closes as
     **CSM_SELL** adds 1. The bars do not need to be consecutive. This cancels only the pending
     Reentry, not the M15 context. *(Decision RE-D2)*
- **RE-CONF-3** — There is **no time limit** on confirmation apart from RE-CONF-2.
- **RE-ENT-1** — On confirmation, open a **BUY market order at the open of the next M5 bar**
  (first tick after the confirming bar closes).
- **RE-ENT-2** — When the order is **successfully opened** (position exists): `entry_count += 1` and the
  pending Reentry is cleared (one position per Reentry).
- **RE-ENT-3** — If the order is blocked (news window, spread > `InpMaxSpreadPips`, position already
  open, any R4 check) **or rejected by the broker**, the EA logs the reason, `entry_count` does **not**
  change, and the **pending Reentry stays active**, so a later M5 CSAK_BUY can still confirm it.
  *(Decision RE-D3)*
- **RE-ENT-4** — An order is only sent for a confirmation on the **most recent** closed M5 bar. A
  confirmation found late (e.g. while catching up after a disconnect) is logged as stale and handled
  like RE-ENT-3: no order, pending stays. *(Decision RE-D12)*
- **RE-ORD-1** — When an M15 bar and an M5 bar close at the same time, the **M15 bar is processed
  first**. So an opposite M15 CSAK/CSM cancels the pending Reentry before that M5 bar can confirm it,
  and a new M15 Reentry only looks at M5 bars that open from its close time on. *(Decision RE-D13)*

## 6. Rules — Trade Management

- **RE-TM-1** — SL = entry − `InpSLPips × PIP_SIZE` (default **100 pips** = 10.00). TP = entry + `InpTPPips × PIP_SIZE`
  (default **200 pips** = 20.00). Sell is mirrored.
- **RE-TM-2** — Lot size: risk `InpRiskPercent` (default **1%**) of equity over the SL distance, or `InpFixedLot` when > 0 (Constitution R2).
- **RE-TM-3** — In v1 a position exits **only** by SL or TP. No breakeven, trailing, or close on opposite
  signal or context change. *(Decision RE-D6)*
- **RE-TM-4** — Never more than one open position (Constitution R3). The next entry is only possible
  after the current position has closed by SL or TP.

## 7. Acceptance Criteria

Each AC becomes one or more golden cases (Constitution T2). Times are filled in from real XAUUSD charts.

| ID | Given | When | Then | Rules |
|---|---|---|---|---|
| AC-01 | No context | M15 bar closes CSAK_BUY | `ctx_dir = BUY`, `entry_count = 0` | RE-CTX-1 |
| AC-02 | No context | M15 bar closes CSM_BUY | `ctx_dir = BUY` | RE-CTX-1 |
| AC-03 | BUY context, no position | M15 bar closes REJECT_LOW | REENTRY_BUY signal, pending set | RE-SIG-1, 2 |
| AC-04 | BUY context | M15 bar closes REJECT_HIGH only | No signal | RE-SIG-1 |
| AC-05 | No context | M15 bar closes REJECT_LOW | No signal | RE-SIG-1 |
| AC-06 | BUY context, `InpMaxReentry = 2`, 2 positions already opened in it | REJECT_LOW | No signal, logged "max entries reached" | RE-SIG-1.5 |
| AC-07 | BUY context, `InpMaxReentry = 0`, 5 positions already opened in it | REJECT_LOW | REENTRY_BUY signal | RE-SIG-1.5 |
| AC-08 | Pending REENTRY_BUY | M5 bar closes CSAK_BUY | BUY order at next M5 open, SL −100 pips, TP +200 pips; `entry_count` +1 | RE-CONF-1, RE-ENT-1, RE-ENT-2, RE-TM-1 |
| AC-09 | Pending REENTRY_BUY | M5 bar closes CSM_BUY | No order | RE-CONF-1 |
| AC-10 | Pending REENTRY_BUY | M5 CSAK_BUY bar opened **before** `pending_time` | No order | §5 |
| AC-11 | Pending REENTRY_BUY | M15 closes CSAK_SELL | Pending and BUY context cancelled, SELL context starts | RE-CTX-3, RE-CONF-2 |
| AC-12 | Pending REENTRY_BUY | M15 closes CSM_SELL | Pending and BUY context cancelled, SELL context starts | RE-CTX-3 |
| AC-13 | Pending REENTRY_BUY | 2nd M5 CSM_SELL (non-consecutive) | Pending cancelled; BUY context continues | RE-CONF-2 |
| AC-14 | Pending REENTRY_BUY, 1 M5 CSM_SELL | M5 CSAK_BUY | Order sent | RE-CONF-2 |
| AC-15 | BUY context, position open | M15 bar closes REJECT_LOW | No pending, logged "position open" | RE-SIG-1.6 |
| AC-16 | Pending REENTRY_BUY, spread > 10 pips (1.00) | M5 CSAK_BUY | No order, logged; pending stays; `entry_count` unchanged | RE-ENT-3 |
| AC-17 | Order opened from a Reentry | Another M5 CSAK_BUY | No 2nd order from the same Reentry | RE-ENT-2 |
| AC-18 | BUY context, position #1 closed by TP or SL, `InpMaxReentry = 2` | New REJECT_LOW, then M5 CSAK_BUY | Order #2 opened, `entry_count = 2` | RE-CTX-4, RE-SIG-1, RE-ENT-2 |
| AC-19 | `InpMaxReentry = 2`, 3 Reentry signals so far but only 1 position opened | New REJECT_LOW | REENTRY_BUY signal (signals are not counted) | RE-SIG-4 |
| AC-20 | Pending REENTRY_BUY | M5 CSAK_BUY, broker rejects order | `entry_count` unchanged, pending stays | RE-ENT-3 |
| AC-21 | BUY context, `InpMaxReentry = 2`, 2 positions opened | M15 closes a new CSAK_BUY, then REJECT_LOW | `entry_count` reset to 0, REENTRY_BUY signal | RE-CTX-2 |
| AC-22 | BUY position open | M15 closes CSAK_SELL | SELL context starts; BUY position untouched | RE-CTX-3, RE-CTX-5 |
| AC-23 | All sell-side mirrors of AC-01…AC-22 | | | all |

## 7a. Reference Examples (owner's charts)

These are XAUUSD **H4** charts. The shape of the pattern is the same on M15. The building blocks
(CSAK, CSM, Rejection) do not depend on the timeframe, so these bars can also become golden cases
for the detector once their exact bar times are recorded.

| File | Direction | What it shows |
|---|---|---|
| `docs/examples/reentry-buy-h4-2023-12.png` | Buy | 19 Dec 2023: one large bullish candle (labelled CSAK) breaks MA5/10 High and Mid BB. 20–21 Dec: several candles pull back to the MA5/10 Low band, wick into it, and close back above it (Reentry zone). Price then rallies (CSM on 21–22 Dec) |
| `docs/examples/reentry-sell-h4-2024-01.png` | Sell | 2–3 Jan 2024: large bearish candle(s) break down through MA5/10 Low and the BB (CSAK/CSM). 4–5 Jan: candles retrace up into the MA5/10 High band, wick into it, and close back below it (Reentry zone). Price then continues down |

What the examples confirm:
- The Reentry happens **after** the CSAK/CSM, not on the same candle (RE-SIG-1.2).
- A Reentry zone often has **several** rejection candles in a row. Each one is a Reentry signal and
  replaces the pending one (RE-SIG-3, RE-D5), up to `InpMaxReentry`.
- The CSAK/CSM label appears **once per move**, not on every candle of the trend. This supports
  "first candle only" for Q8 (glossary G3).

## 8. Decisions

| ID | Decision | Source |
|---|---|---|
| RE-D1 | The M15 context ends on an opposite **CSAK or CSM** | Owner |
| RE-D2 | The 2 opposite M5 CSM bars **do not need to be consecutive**, and they cancel only the pending Reentry, **not** the M15 context | Owner |
| RE-D3 | A blocked entry (position open, news, spread) keeps the pending Reentry active | Owner |
| RE-D4 | A new same-direction CSAK/CSM on M15 restarts the context and resets `entry_count` | Owner |
| RE-D5 | A newer Reentry replaces an older pending one | Owner |
| RE-D6 | Exit only by SL/TP in v1 | Owner |
| RE-D7 | `InpMaxReentry` limits **successfully opened positions** per M15 context; `0` = unlimited (default). Signals, blocked and rejected attempts are not counted | Owner |
| RE-D8 | No time limit for context or confirmation; only invalidation rules end them | Owner |
| RE-D9 | M5 confirmation requires CSAK; CSM does not count | Owner |
| RE-D10 | Entry at the next M5 bar open after the confirming CSAK closes | Owner |
| RE-D11 | Fixed SL 100 pips / TP 200 pips by default (pip = 0.10) | Owner |
| RE-D12 | Late (stale) confirmation does not trade; pending stays | Owner |
| RE-D13 | Same close time: M15 before M5 | Owner |
| RE-D14 | A rejection while a position is open is ignored; after SL/TP the next entry needs a new rejection (owner's flow: "price touches MA5/MA10 again") | Owner flow + **proposed, confirm** |
