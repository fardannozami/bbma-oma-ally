# BBMA Oma Ally EA — Glossary

> Exact definitions for every term used in the specs (Constitution P4).
> Notation: `X[i]` = value of X on bar index `i` of the stated timeframe. `i = 1` is the last **closed** bar.
> Bar `0` (still forming) is never used (P3).

**Version:** 0.2.0 (Draft)
**Date:** 2026-12-01

---

## 1. Price

| Term | Definition |
|---|---|
| `O[i]`, `H[i]`, `L[i]`, `C[i]` | Open, High, Low, Close of bar `i` |
| Bullish bar | `C[i] > O[i]` |
| Bearish bar | `C[i] < O[i]` |
| Price distance | An absolute difference in quote price (e.g., `1.00` on XAUUSD = $1.00). Used internally; inputs are in pips |
| Pip (`PIP_SIZE`) | Fixed constant `0.10` price distance (owner's convention for XAUUSD). 100 pips = `10.00` (e.g., 4310 → 4320). Used for the SL, TP, and spread inputs (Constitution R2a, D2). Never derived from broker digits |
| Spread | `Ask − Bid` at the moment of the order check. Compared in pips: `(Ask − Bid) / PIP_SIZE` |

## 2. Indicators

All indicators are calculated on the timeframe where they are used (M15 or M5). Shift = 0.

| Term | MQL5 definition | Notes |
|---|---|---|
| `BB_Top[i]` | `iBands(sym, tf, 20, 0, 2.0, PRICE_CLOSE)` upper line | Top Bollinger Band |
| `BB_Mid[i]` | same, middle line (SMA 20 of close) | Mid BB |
| `BB_Low[i]` | same, lower line | Low Bollinger Band |
| `MA5H[i]` | `iMA(sym, tf, 5, 0, MODE_LWMA, PRICE_HIGH)` | MA5 High |
| `MA10H[i]` | `iMA(sym, tf, 10, 0, MODE_LWMA, PRICE_HIGH)` | MA10 High |
| `MA5L[i]` | `iMA(sym, tf, 5, 0, MODE_LWMA, PRICE_LOW)` | MA5 Low |
| `MA10L[i]` | `iMA(sym, tf, 10, 0, MODE_LWMA, PRICE_LOW)` | MA10 Low |
| `EMA50[i]` | `iMA(sym, tf, 50, 0, MODE_EMA, PRICE_CLOSE)` | Calculated and logged, but **not used by any v1 rule** |

Helper values:

| Term | Definition |
|---|---|
| `MAH_top[i]` | `max(MA5H[i], MA10H[i])`: the outer (higher) MA High line |
| `MAL_bot[i]` | `min(MA5L[i], MA10L[i])`: the outer (lower) MA Low line |

## 3. Pattern Building Blocks

### 3.1 CSAK (Candle Sukses Arah Kuat)

> Source: "BREAK MA5/10 HIGH AND BREAK MID BB" (buy) / "BREAK MA5/10 LOW AND BREAK MID BB" (sell)

Helper state (the breaks do **not** have to happen in one candle, G3):
- `ABOVE[i]` = `C[i] > MAH_top[i]` **and** `C[i] > BB_Mid[i]`
- `BELOW[i]` = `C[i] < MAL_bot[i]` **and** `C[i] < BB_Mid[i]`

**CSAK_BUY on bar i** when all of these are true:
1. `ABOVE[i]`: closes above MA5 High, MA10 High, and Mid BB
2. `not ABOVE[i-1]`: bar `i` is the **first** bar that completes all the breaks. They may have happened
   over several candles (e.g. one candle breaks the MAs, a later one breaks Mid BB) *(G3, Q8)*
3. `C[i] <= BB_Top[i]`: does not close above Top BB (otherwise the bar is a CSM)

**CSAK_SELL on bar i** is the mirror image:
1. `BELOW[i]`
2. `not BELOW[i-1]`
3. `C[i] >= BB_Low[i]`

### 3.2 CSM (Candle Sukses Momentum)

> Source: "BREAK MA5/10 HIGH AND BREAK UPPER BB" (buy) / "BREAK MA5/10 LOW AND BREAK LOWER BB" (sell)

**CSM_BUY on bar i**:
1. `C[i] > MAH_top[i]`
2. `C[i] > BB_Top[i]`: closes outside Top BB

**CSM_SELL on bar i**:
1. `C[i] < MAL_bot[i]`
2. `C[i] < BB_Low[i]`: closes outside Low BB

A bar is never both CSAK and CSM: when it meets both sets of conditions, it is a **CSM** (Decision G4).

### 3.3 Rejection

> Source: "REJECTED MA5/10 LOW" (buy) / "REJECTED MA5/10 HIGH" (sell)

**REJECT_LOW on bar i** (buy side):
1. `L[i] <= MAL_bot[i]`: the wick touches or pierces the outer MA Low line
2. `C[i] > MAL_bot[i]`: the bar closes back inside, above the outer MA Low line

**REJECT_HIGH on bar i** (sell side):
1. `H[i] >= MAH_top[i]`
2. `C[i] < MAH_top[i]`

Patterns that combine these blocks (Reentry M15 + M5 confirmation) are defined in
`02-patterns/reentry.md`.

## 4. Decisions

| ID | Decision | Source |
|---|---|---|
| G1 | "Break" means the bar **closes** beyond the line. A wick alone is not a break | Owner, Q1 |
| G2 | CSAK must close beyond **all** of MA5, MA10, and Mid BB | Owner, Q2 |
| G3 | CSAK does **not** need to cross Mid BB within one candle. The breaks may happen across several candles; the CSAK is the first bar that closes beyond all of them | Owner (Q3) + "first bar" **proposed, Q8** (supported by the owner's charts, `02-patterns/reentry.md` §7a) |
| G4 | A bar that meets both CSAK and CSM conditions is a CSM | Owner, Q4 |
| G5 | The CSM sell rule uses the **Lower** BB (the source text said "upper", which was a typo) | Owner, Q5 |
| G6 | EMA50 uses close price and has no role in v1 | Owner, Q6 |
| G7 | Rejection: the wick touches the outer MA line; the close returns inside | Owner, Q7 |
| G8 | **No candle-colour rule.** A bar's colour (close vs open) is not part of CSAK, CSM, or Rejection | Owner (kept glossary rules over the old engine) |
| G9 | **Every** bar that meets the CSM conditions is a CSM (not only the first bar outside the BB) | Owner (kept glossary rules over the old engine) |

## 5. Open Questions

| ID | Question | Default used until answered |
|---|---|---|
| Q8 | Is only the **first** candle that closes beyond MA5/10 + Mid BB a CSAK, or is **every** candle that stays there a CSAK? (If every candle counts, a trend of 10 candles = 10 CSAKs, and each one restarts the M15 context and resets the Reentry count, RE-CTX-2.) | First candle only |
