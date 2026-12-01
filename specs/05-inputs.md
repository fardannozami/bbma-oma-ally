# BBMA Oma Ally EA — Inputs

> Every tunable value (Constitution P6). Distances are **price distance** (Constitution R2a).

**Version:** 0.1.0 (Draft)
**Date:** 2026-12-01

## 1. Inputs

| Name | Type | Default | Allowed range | Spec |
|---|---|---|---|---|
| `InpMagic` | long | `20261201` | any unique value | R5 |
| `InpLotMode` | enum | `LOT_RISK_PERCENT` | `LOT_RISK_PERCENT`, `LOT_FIXED` | R2 |
| `InpRiskPercent` | double | `1.0` | 0.1 – 5.0 | R2, D1 |
| `InpFixedLot` | double | `0.01` | broker min – max | R2 |
| `InpSLDistance` | double | `10.00` | > broker stop level | R2a, RE-TM-1 |
| `InpTPDistance` | double | `20.00` | > 0 | R2a, RE-TM-1 |
| `InpMaxSpread` | double | `1.00` | > 0 | R4, D2 |
| `InpMaxReentry` | int | `0` (unlimited) | ≥ 0 | RE-SIG-1 |
| `InpOppCsmCancel` | int | `2` | ≥ 1 | RE-CONF-2 |
| `InpNewsFilter` | bool | `true` | | D3 |
| `InpNewsSource` | enum | `NEWS_AUTO` | `NEWS_AUTO`, `NEWS_CSV`, `NEWS_CALENDAR` | NEWS-SRC-1 |
| `InpNewsBeforeMin` | int | `10` | 0 – 240 | D8, NEWS-WIN-1 |
| `InpNewsAfterMin` | int | `10` | 0 – 240 | D8, NEWS-WIN-1 |
| `InpNewsFile` | string | `BBMA_news.csv` | file in Common\Files | D9, NEWS-CSV-1 |
| `InpNewsCurrencies` | string | `USD` | comma-separated | NEWS-EVT-1 |
| `InpLogFile` | string | `BBMA_signals.csv` | | P7 |

## 2. Fixed Constants (not inputs)

| Name | Value | Source |
|---|---|---|
| `HTF` / `LTF` | `PERIOD_M15` / `PERIOD_M5` | Constitution §2 |
| BB | period 20, deviation 2.0, close | Glossary §2 |
| MA High/Low | LWMA 5 and 10 on High and Low | Glossary §2 |
| EMA | 50, close | Glossary §2 |
