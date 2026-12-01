# BBMA Oma Ally EA — Inputs

> Every tunable value (Constitution P6). SL, TP, and spread are in **pips** (1 pip = 0.10).

**Version:** 0.2.0 (Draft)
**Date:** 2026-12-01

## 1. Inputs

| Name | Default | Meaning |
|---|---|---|
| `InpMagic` | `20261201` | Unique ID for this EA's trades (R5) |
| `InpRiskPercent` | `1.0` | Risk per trade, % of equity (R2) |
| `InpFixedLot` | `0` | Fixed lot. `0` = use `InpRiskPercent` instead (R2) |
| `InpSLPips` | `100` | Stop loss in pips (100 pips = 10.00, RE-TM-1) |
| `InpTPPips` | `200` | Take profit in pips (200 pips = 20.00, RE-TM-1) |
| `InpMaxSpreadPips` | `10` | Skip entry if spread is wider (10 pips = 1.00, R4) |
| `InpMaxReentry` | `0` | Max **opened positions** per M15 context. `0` = unlimited (RE-SIG-1, RE-D7) |
| `InpNewsFilter` | `true` | Block entries around high-impact USD news (D3) |
| `InpNewsMinutes` | `10` | Minutes blocked **before and after** each news event (NEWS-WIN-1) |

The EA rejects invalid values in `OnInit` and logs why: `InpRiskPercent` outside 0.1–5.0,
`InpFixedLot` < 0, SL/TP/spread pips ≤ 0, `InpMaxReentry` < 0, `InpNewsMinutes` outside 0–240.

## 2. Fixed Constants (not inputs)

| Name | Value | Source |
|---|---|---|
| `HTF` / `LTF` | `PERIOD_M15` / `PERIOD_M5` | Constitution §2 |
| BB | period 20, deviation 2.0, close | Glossary §2 |
| MA High/Low | LWMA 5 and 10 on High and Low | Glossary §2 |
| EMA | 50, close | Glossary §2 |
| `PIP_SIZE` | `0.10` price distance | Glossary §1 |
| `OPP_CSM_CANCEL` | `2` opposite M5 CSM bars cancel a pending Reentry | RE-CONF-2 |
| `NEWS_CURRENCY` | `USD` | NEWS-EVT-1 |
| News source | Economic Calendar live, CSV file in the Strategy Tester | NEWS-SRC-1 |
| `NEWS_FILE` | `BBMA_news.csv` (Common\Files) | NEWS-CSV-1 |
| `LOG_FILE` | `BBMA_signals.csv` (Common\Files) | P7 |
