# BBMA Oma Ally EA — Glossary

> Exact definitions for every term used in the specs (Constitution P4).
> Notation: `X[i]` = value of X on bar index `i` of the stated timeframe. `i = 1` is the last **closed** bar.
> Bar `0` (still forming) is never used (P3).

**Version:** 0.1.0 (Draft)
**Date:** 2026-12-01

---

## 1. Price

| Term | Definition |
|---|---|
| `O[i]`, `H[i]`, `L[i]`, `C[i]` | Open, High, Low, Close of bar `i` |
| Bullish bar | `C[i] > O[i]` |
| Bearish bar | `C[i] < O[i]` |
| Price distance | An absolute difference in quote price (e.g., `0.30` on XAUUSD = $0.30). Used for SL, TP, and spread (Constitution R2a, D2) |
| Spread | `Ask − Bid` at the moment of the order check, as a price distance |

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
| `EMA50[i]` | `iMA(sym, tf, 50, 0, MODE_EMA, PRICE_CLOSE)` | **[PROPOSED]** price source = close. Not used by any v1 rule yet (see Q6) |

Helper values:

| Term | Definition |
|---|---|
| `MAH_top[i]` | `max(MA5H[i], MA10H[i])`: the higher of the two MA High lines |
| `MAL_bot[i]` | `min(MA5L[i], MA10L[i])`: the lower of the two MA Low lines |

## 3. Pattern Building Blocks

The owner's source rules (D6) are quoted first. The exact definitions after them are **[PROPOSED]**
and must be confirmed. Each one points to a question in §4.

### 3.1 CSAK (Candle Sukses Arah Kuat)

> Source: "BREAK MA5/10 HIGH AND BREAK MID BB" (buy) / "BREAK MA5/10 LOW AND BREAK MID BB" (sell)

**CSAK_BUY on bar i** when all of these are true:
1. `C[i] > MAH_top[i]`: closes above both MA5 High and MA10 High *(Q1, Q2)*
2. `C[i] > BB_Mid[i]`: closes above Mid BB
3. `O[i] < BB_Mid[i]`: the bar crosses Mid BB, so it opened below it *(Q3)*
4. `C[i] < BB_Top[i]`: does not close above Top BB (otherwise the bar is a CSM) *(Q4)*

**CSAK_SELL on bar i** is the mirror image:
1. `C[i] < MAL_bot[i]`
2. `C[i] < BB_Mid[i]`
3. `O[i] > BB_Mid[i]`
4. `C[i] > BB_Low[i]`

### 3.2 CSM (Candle Sukses Momentum)

> Source: "BREAK MA5/10 HIGH AND BREAK UPPER BB" (buy) / "BREAK MA5/10 LOW AND BREAK ~~UPPER~~ **LOWER** BB" (sell, see Q5)

**CSM_BUY on bar i**:
1. `C[i] > MAH_top[i]`
2. `C[i] > BB_Top[i]`: closes outside Top BB

**CSM_SELL on bar i**:
1. `C[i] < MAL_bot[i]`
2. `C[i] < BB_Low[i]`: closes outside Low BB

### 3.3 Rejection

> Source: "REJECTED MA5/10 LOW" (buy) / "REJECTED MA5/10 HIGH" (sell)

**REJECT_LOW on bar i** (buy side): price tests the MA Low zone and is pushed back up.
1. `L[i] <= MAL_bot[i]`: the wick touches or pierces the MA5/10 Low zone *(Q7)*
2. `C[i] > MAL_bot[i]`: but the bar closes back above it *(Q7)*

**REJECT_HIGH on bar i** (sell side) is the mirror image:
1. `H[i] >= MAH_top[i]`
2. `C[i] < MAH_top[i]`

Pattern definitions that combine these blocks (Reentry M15 + M5 confirmation) live in
`02-patterns/reentry.md`.

## 4. Open Questions (answer before `02-patterns/reentry.md`)

| ID | Question | Proposed default |
|---|---|---|
| Q1 | Does "break" mean **close** beyond the line, or is a wick enough? | Close (body) beyond the line |
| Q2 | "MA5/10": must the bar break **both** MA5 and MA10, or just one? | Both |
| Q3 | Must CSAK actually cross Mid BB in that bar (open on one side, close on the other), or is closing beyond it enough? | Must cross within the bar |
| Q4 | If a bar meets both the CSAK and CSM conditions, which one is it? | CSM (CSAK requires a close inside the BB) |
| Q5 | Your CSM sell rule says "BREAK MA5/10 LOW AND BREAK **UPPER** BB". I assume you meant **LOWER** BB. Correct? | Lower BB |
| Q6 | EMA50: what role does it play in v1 (trend filter?), and which price does it use? | Close; not used in v1 |
| Q7 | Rejection: does the wick need to touch the **lower** MA Low line (`min`) or just **any** of MA5L/MA10L? Must the bar close above both lines? | Wick `<= min(MA5L, MA10L)`; close `> min(...)` |
