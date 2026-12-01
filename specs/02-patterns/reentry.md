# Pattern Spec — Reentry (M15 context → M5 confirmation)

> Uses the building blocks in `01-glossary.md` §3. All bars are closed bars (Constitution P3).
> Rule IDs (e.g. `RE-CTX-1`) are what code comments reference (Constitution §5).

**Version:** 0.1.0 (Draft)
**Date:** 2026-12-01

---

## 1. Summary

1. **M15 context:** a CSAK or CSM on M15 sets the direction.
2. **M15 Reentry:** after that, a rejection of the MA5/10 zone in the same direction is a Reentry.
3. **M5 confirmation:** after the Reentry bar closes, the EA waits for a CSAK on M5 in the same direction.
4. **Entry:** market order at the open of the next M5 bar, with fixed SL/TP.

Buy is described below. **Sell is the exact mirror** (swap High↔Low, Top↔Low BB, BUY↔SELL).

## 2. State

The EA keeps one **context** and at most one **pending Reentry**:

| Field | Meaning |
|---|---|
| `ctx_dir` | `NONE`, `BUY`, or `SELL` |
| `ctx_start` | Open time of the M15 bar that started the context |
| `reentry_count` | Number of Reentry signals in the current context |
| `pending` | The Reentry waiting for M5 confirmation (or none) |
| `pending_time` | Close time of the M15 Reentry bar (= its open time + 15 min) |
| `opp_csm_count` | Number of opposite-direction M5 CSM bars since `pending_time` |

State must be rebuilt from history on restart (Constitution R6), by replaying closed M15/M5 bars.

## 3. Rules — M15 Context

- **RE-CTX-1** — When an M15 bar closes as **CSAK_BUY or CSM_BUY**, set `ctx_dir = BUY`,
  `ctx_start = that bar`, `reentry_count = 0`, and cancel any pending Reentry.
- **RE-CTX-2** — A new CSAK_BUY / CSM_BUY while `ctx_dir = BUY` restarts the context (RE-CTX-1 again),
  so `reentry_count` resets. *(Decision RE-D4)*
- **RE-CTX-3** — When an M15 bar closes as **CSAK_SELL or CSM_SELL** while `ctx_dir = BUY`, the BUY
  context ends (**Reentry fails**) and a SELL context starts on that bar (RE-CTX-1 mirrored). *(Decision RE-D1)*
- **RE-CTX-4** — A context has **no time limit**. It ends only through RE-CTX-2 or RE-CTX-3.

## 4. Rules — M15 Reentry

- **RE-SIG-1** — An M15 bar `j` is a **REENTRY_BUY** when all of these are true:
  1. `ctx_dir = BUY`
  2. bar `j` is **after** `ctx_start` (the context bar itself cannot be a Reentry)
  3. bar `j` is **REJECT_LOW** (glossary §3.3)
  4. bar `j` is not itself a CSAK/CSM (if it is, the context rules apply instead)
  5. `InpMaxReentry = 0` **or** `reentry_count < InpMaxReentry`
- **RE-SIG-2** — On REENTRY_BUY: `reentry_count += 1`, set `pending = REENTRY_BUY`,
  `pending_time = close time of bar j`, `opp_csm_count = 0`.
- **RE-SIG-3** — A new REENTRY_BUY while one is already pending replaces it (fresh `pending_time`,
  `opp_csm_count = 0`). *(Decision RE-D5)*
- **RE-SIG-4** — A Reentry signal counts toward `reentry_count` whether or not it later leads to a trade.

## 5. Rules — M5 Confirmation & Entry

Only M5 bars that **open at or after `pending_time`** are considered.

- **RE-CONF-1** — The pending REENTRY_BUY is **confirmed** by the first such M5 bar that closes as
  **CSAK_BUY**. A CSM_BUY on M5 does **not** confirm.
- **RE-CONF-2** — The pending Reentry **fails** (cancelled, logged) when either:
  1. the M15 context ends (RE-CTX-3), or
  2. `opp_csm_count` reaches `OPP_CSM_CANCEL` (fixed **2**): each M5 bar that closes as
     **CSM_SELL** adds 1. The bars do not need to be consecutive. *(Decision RE-D2)*
- **RE-CONF-3** — There is **no time limit** on confirmation apart from RE-CONF-2.
- **RE-ENT-1** — On confirmation, open a **BUY market order at the open of the next M5 bar**
  (first tick after the confirming bar closes).
- **RE-ENT-2** — One trade per Reentry: after an order is sent, the pending Reentry is cleared.
- **RE-ENT-3** — If the order is blocked (position already open (R3), news window, spread > `InpMaxSpreadPips`,
  or any R4 check), the EA skips it, logs the reason, and the **pending Reentry stays active**, so a
  later M5 CSAK_BUY can still confirm it. *(Decision RE-D3)*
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
  signal. *(Decision RE-D6)*

## 7. Acceptance Criteria

Each AC becomes one or more golden cases (Constitution T2). Times are filled in from real XAUUSD charts.

| ID | Given | When | Then | Rules |
|---|---|---|---|---|
| AC-01 | No context | M15 bar closes CSAK_BUY | `ctx_dir = BUY`, count 0 | RE-CTX-1 |
| AC-02 | No context | M15 bar closes CSM_BUY | `ctx_dir = BUY` | RE-CTX-1 |
| AC-03 | BUY context | M15 bar closes REJECT_LOW | REENTRY_BUY signal, pending set | RE-SIG-1, 2 |
| AC-04 | BUY context | M15 bar closes REJECT_HIGH only | No signal | RE-SIG-1 |
| AC-05 | No context | M15 bar closes REJECT_LOW | No signal | RE-SIG-1 |
| AC-06 | BUY context, `InpMaxReentry = 2`, 2 Reentries already | 3rd REJECT_LOW | No signal, logged "max reentry" | RE-SIG-1.5 |
| AC-07 | BUY context, `InpMaxReentry = 0` | 5th REJECT_LOW | REENTRY_BUY signal | RE-SIG-1.5 |
| AC-08 | Pending REENTRY_BUY | M5 bar closes CSAK_BUY | BUY order at next M5 open, SL −10.00, TP +20.00 | RE-CONF-1, RE-ENT-1, RE-TM-1 |
| AC-09 | Pending REENTRY_BUY | M5 bar closes CSM_BUY | No order | RE-CONF-1 |
| AC-10 | Pending REENTRY_BUY | M5 CSAK_BUY bar opened **before** `pending_time` | No order | §5 |
| AC-11 | Pending REENTRY_BUY | M15 closes CSAK_SELL | Pending cancelled, SELL context starts | RE-CTX-3, RE-CONF-2 |
| AC-12 | Pending REENTRY_BUY | M15 closes CSM_SELL | Pending cancelled, SELL context starts | RE-CTX-3 |
| AC-13 | Pending REENTRY_BUY | 2nd M5 CSM_SELL (non-consecutive) | Pending cancelled; BUY context continues | RE-CONF-2 |
| AC-14 | Pending REENTRY_BUY, 1 M5 CSM_SELL | M5 CSAK_BUY | Order sent | RE-CONF-2 |
| AC-15 | Pending REENTRY_BUY, position already open | M5 CSAK_BUY | No order, logged; pending stays | RE-ENT-3 |
| AC-16 | Pending REENTRY_BUY, spread > 10 pips (1.00) | M5 CSAK_BUY | No order, logged; pending stays | RE-ENT-3 |
| AC-17 | Order sent from a Reentry | Another M5 CSAK_BUY | No 2nd order from the same Reentry | RE-ENT-2 |
| AC-18 | All sell-side mirrors of AC-01…AC-17 | | | all |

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
| RE-D4 | A new same-direction CSAK/CSM on M15 restarts the context and resets `reentry_count` | Owner |
| RE-D5 | A newer Reentry replaces an older pending one | Owner |
| RE-D6 | Exit only by SL/TP in v1 | Owner |
| RE-D7 | Max Reentry is an input; `0` = unlimited (default) | Owner |
| RE-D8 | No time limit for context or confirmation; only invalidation rules end them | Owner |
| RE-D9 | M5 confirmation requires CSAK; CSM does not count | Owner |
| RE-D10 | Entry at the next M5 bar open after the confirming CSAK closes | Owner |
| RE-D11 | Fixed SL 100 pips / TP 200 pips by default (pip = 0.10) | Owner |
| RE-D12 | Late (stale) confirmation does not trade; pending stays | **Proposed (from plan), confirm** |
| RE-D13 | Same close time: M15 before M5 | **Proposed (from plan), confirm** |
