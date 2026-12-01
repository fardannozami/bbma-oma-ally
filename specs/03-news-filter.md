# BBMA Oma Ally EA — News Filter

> Implements Constitution §2 (Trading hours), D3, D8, D9.

**Version:** 0.2.0 (Draft)
**Date:** 2026-12-01

---

## 1. Rules

- **NEWS-EVT-1** — A **news event** is an economic calendar event with **high importance**
  (`CALENDAR_IMPORTANCE_HIGH`) for **USD** (`NEWS_CURRENCY`).
- **NEWS-EVT-2** — Only events with an **exact time** (`CALENDAR_TIMEMODE_DATETIME`) count. All-day,
  tentative, and "no time" events are ignored, because they have no moment to block around. *(Decision NW-D6)*
- **NEWS-WIN-1** — The **blocked window** for an event at time `T` is
  `[T − InpNewsMinutes, T + InpNewsMinutes]`, inclusive (default **±10 minutes**).
- **NEWS-BLK-1** — The EA sends **no new order** while the current server time is inside any blocked window.
  A blocked entry follows RE-ENT-3: it is logged and the pending Reentry stays active.
- **NEWS-BLK-2** — The filter blocks **new entries only**. Open positions are not closed or changed
  during news (they keep their SL/TP).
- **NEWS-BLK-3** — Signal detection keeps running during news. Contexts, Reentries, and cancellations
  are still tracked, so the state stays identical with or without the filter.

## 2. Data Source

- **NEWS-SRC-1** — Live trading uses the MQL5 Economic Calendar. The Strategy Tester uses the CSV file
  (§3), because the calendar does not work there. This is fixed, not an input.
- **NEWS-SRC-2** — If the news source cannot be loaded (missing file, bad format, calendar error) the EA
  **refuses to trade** and logs an error. It never silently trades without the filter. If
  `InpNewsFilter = false`, no source is needed.

## 3. CSV File

- **NEWS-CSV-1** — Location: the terminal's **Common\Files** folder (`FILE_COMMON`), so the live terminal
  and the Strategy Tester agents read the same file.
- **NEWS-CSV-2** — Format: UTF-8, comma-separated, one header line:

  ```csv
  time_server,currency,importance,event
  2026-01-09 15:30,USD,HIGH,Nonfarm Payrolls
  2026-01-13 15:30,USD,HIGH,CPI m/m
  ```

  - `time_server`: `YYYY-MM-DD HH:MM` in the **broker's server time**, the same clock as the chart bars.
  - Only `HIGH` rows for `NEWS_CURRENCY` are used; other rows are ignored.
  - Any row that cannot be parsed makes the whole load fail (NEWS-SRC-2): a half-read file is never used.
- **NEWS-CSV-3** — The file is produced by a script, `src/Scripts/ExportNewsCsv.mq5`, run on a live
  terminal **of the same broker** used for backtesting. It reads `CalendarValueHistory` (which returns
  server time) for the chosen period and writes the file. This keeps time zones and DST consistent.
- **NEWS-CSV-4** — The file must cover the whole backtest period (D5: 2026-01-01 → 2026-11-30).
  The EA logs a warning if the tester period goes past the last event in the file.

## 4. Acceptance Criteria

| ID | Given | When | Then | Rules |
|---|---|---|---|---|
| AC-N1 | NFP at 15:30 | M5 confirmation → entry time 15:20 | Blocked, logged | NEWS-WIN-1, BLK-1 |
| AC-N2 | NFP at 15:30 | Entry time 15:40 | Blocked (window is inclusive) | NEWS-WIN-1 |
| AC-N3 | NFP at 15:30 | Entry time 15:45 | Allowed | NEWS-WIN-1 |
| AC-N4 | Medium-importance event at 15:30 | Entry time 15:30 | Allowed | NEWS-EVT-1 |
| AC-N5 | Entry blocked by news | Next M5 CSAK_BUY after the window | Order sent from the same pending Reentry | NEWS-BLK-1, RE-ENT-3 |
| AC-N6 | Position open at 15:25 | NFP at 15:30 | Position untouched | NEWS-BLK-2 |
| AC-N7 | `InpNewsFilter = true`, CSV file missing | EA starts | No trading, error logged | NEWS-SRC-2 |

## 5. Decisions

| ID | Decision | Source |
|---|---|---|
| NW-D1 | Window ±10 min, inclusive | Owner (D8) + inclusive **proposed** |
| NW-D2 | CSV for backtesting | Owner (D9) |
| NW-D3 | Only USD high-impact events by default (gold reacts mainly to USD news) | Owner |
| NW-D4 | CSV times in broker server time, exported from the same broker | **Proposed** |
| NW-D5 | Missing news data blocks trading (fail-safe) | **Proposed** |
| NW-D6 | Events without an exact time are ignored | **Proposed** |
