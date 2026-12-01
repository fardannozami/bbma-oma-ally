# BBMA Oma Ally EA — Tasks (v1)

> Ordered work list for `plan/architecture.md`. Do tasks in order; each **Checkpoint** must pass before
> moving on. A task is done only when its "Done when" is true.
> Status: `[ ]` todo · `[~]` in progress · `[x]` done

---

## Phase 0 — Setup

- [x] **T0.1 — Repo.** *(Owner initialized git and commits manually.)* `git init`, `.gitignore` (`*.ex5`, logs, tester caches), first commit of `specs/`, `plan/`, `tasks/`, `docs/`.
  *Done when:* clean `git status` after commit.
- [x] **T0.2 — MT5 link & build.** Find the MT5 data folder (Wine), create symlinks to `src/` (plan §11), write a `build.sh` that compiles every `.mq5` and fails on any error or warning.
  *Done when:* an empty `BBMA_EA.mq5` compiles through `build.sh` with 0/0.

## Phase 1 — Foundations

- [x] **T1.1 — Types & Constants.** `Types.mqh`, `Constants.mqh` (plan §2; Inputs §2).
  *Done when:* compiles; no literal BBMA numbers outside `Constants.mqh` (P6).
- [x] **T1.2 — Logger.** *(TestLogger passed in MT5.)* CSV writer in `FILE_COMMON`, header from plan §8.
  *Done when:* a test script writes 3 rows that open correctly in a spreadsheet.

## Phase 2 — Detection

- [x] **T2.1 — Patterns.** `Classify()` for CSAK, CSM, Touch buy/sell; G1–G10. Each rule has a `// spec:` comment.
  *Specs:* Glossary §3.
- [x] **T2.2 — Pattern unit tests.** *(34/34 PASS in MT5 after the switch to Touch, G10.)* `TestPatterns.mq5` with hand-made bars: every condition true/false, CSAK vs. CSM boundary (G4), "first bar" rule (G3), wick vs. close (G1), exact-equal values (`<=`, `>=`).
  *Done when:* all PASS.
- [x] **T2.3 — IndicatorSet.** *(`TestIndicatorSet.mq5`: 50 bars on M15 and M5 match values recalculated from raw prices within 0.01; replaces the manual Data Window check.)* Handles for M15 and M5; `BarData` for closed bars; "not ready" handling.
  *Done when:* a script prints `BarData` for the last 3 closed M15 bars and the values match the MT5 Data Window.
- [~] **T2.4 — Golden case file.** *(File + format ready. `ReviewExport.mq5` exported XAUUSD M15 2026-11-23…27 to `docs/review/2026-11-23_M15/` for the owner to mark; confirmed rows become golden cases. 5 owner-confirmed rows so far, 5/5 PASS.)* Create `specs/acceptance/golden-cases.csv` (columns: `symbol,tf,bar_time,expected,note`). Fill it from your charts: start with the two H4 examples (exact bar times needed), then M15/M5 examples from 2026.
  *Done when:* ≥ 10 rows to start (Gate target: 30 positive + 20 negative).
- [x] **T2.5 — Golden runner.** `RunGoldenTests.mq5` loads real bars at each `bar_time` and compares `Classify()` with `expected`.
  *Done when:* runs and reports per-row PASS/FAIL.

## Phase 3 — Reentry Engine

- [x] **T3.1 — ReentryEngine.** State machine for RE-CTX-1…4, RE-SIG-1…4, RE-CONF-1…3, RE-ENT-2, RE-ORD-1, entry counting (RE-D7, RE-D14) (plan §2).
  *Specs:* Reentry §2–5.
- [x] **T3.2 — Engine unit tests.** *(64/64 PASS: AC-01…AC-22 for BUY and SELL, plus RE-SIG-1.4, RE-SIG-3.)* `TestReentryEngine.mq5`: one test per AC-01…AC-22, plus sell mirrors (AC-23).
  *Done when:* all PASS.
- [x] **T3.3 — Merge loop.** *(`BarMerge.mqh`; RE-ORD-1 and RE-ENT-4 tested.)* Shared code that walks M15 + M5 closed bars in close-time order (plan §3), used by EA, indicator, and recovery.
  *Done when:* a test with a same-time M15/M5 close proves RE-ORD-1.

## Phase 4 — Visual Indicator

- [x] **T4.1 — BBMA_Signals.mq5.** *(Simulates positions from M5 candles for R3 / RE-SIG-1.6 / InpMaxReentry; `ShotsM5.mq5` saves review screenshots to `docs/review/2026-11-23_M5/`.)* Lines + markers for context, Reentry, confirmation, cancellations (plan §9).
- [ ] **Checkpoint A (Constitution T1).** Owner reviews the indicator on XAUUSD M5 over at least 2 weeks of 2026 and compares with their own BBMA indicator. Every difference is resolved as a spec change or a bug fix, and the golden runner is 100% PASS.

## Phase 5 — News Filter

- [x] **T5.1 — ExportNewsCsv.mq5.** *(500 USD HIGH events 2026-01-02 … 2026-12-30; copy in `docs/data/BBMA_news_2026.csv`.)* Writes USD HIGH events in server time to `FILE_COMMON` for a date range (NEWS-CSV-2…4).
  *Done when:* file covers 2026-01-01 → 2026-11-30 and spot-checked against a few known NFP/CPI dates.
- [x] **T5.2 — NewsFilter.** Sources, `IsBlocked()`, fail-safe (plan §7).
- [x] **T5.3 — News tests.** *(19/19 PASS. AC-N5 = engine AC-16/20; AC-N6 is checked in T7.3.)* `TestNewsFilter.mq5` for AC-N1…AC-N7.
  *Done when:* all PASS.

## Phase 6 — Risk & Execution

- [ ] **T6.1 — RiskManager.** Lot sizing (risk % / fixed), SL/TP prices, volume step/min/max, stops level, margin (plan §6).
- [ ] **T6.2 — Risk tests.** Script with fixed symbol properties → expected lot and SL/TP. Includes "lot below min → skip".
- [ ] **T6.3 — EntryGate.** News, spread (`InpMaxSpreadPips`), one position (R3), margin; returns reason codes.
- [ ] **T6.4 — TradeExecutor.** `CTrade`, magic, filling mode, comment `BBMA|<ctx_start>|<reentry_time>`, SL/TP on the order (R1, R5).

## Phase 7 — EA

- [ ] **T7.1 — BBMA_EA.mq5.** Inputs (Inputs §1), wiring, new-bar dispatcher, stale-confirmation rule (RE-ENT-4).
- [ ] **T7.2 — Recovery.** Replay + deal-history matching (plan §5).
  *Done when:* restarting the EA in the middle of a pending Reentry produces the same log afterwards as an uninterrupted run.
- [ ] **T7.3 — Smoke test.** Tester, 1 week, visual mode: every order has SL/TP, matches an indicator arrow, and has a log row.

## Phase 8 — Verification Gate (Constitution §7)

- [ ] **T8.1 — Full backtest.** XAUUSD, real ticks, 2026-01-01 → 2026-11-30, default inputs. Save report to `docs/backtests/v1.0.0/`.
- [ ] **T8.2 — Trade audit.** Every trade traced to log rows and spec rule IDs. No unexplained trades.
- [ ] **T8.3 — Golden cases complete.** ≥ 30 positive, ≥ 20 negative, 100% PASS.
- [ ] **T8.4 — R1–R6 checklist.** Each linked to a test or a documented manual check.
- [ ] **T8.5 — Gate sign-off.** All §7 boxes ticked in the constitution; version tagged `v1.0.0`.

---

## Open Items Blocking Tasks

| Item | Blocks |
|---|---|
| Exact bar times for the H4 examples + 2026 M15/M5 examples | T2.4 |
| `[DECIDE: N]` signals to review in Gate §7.3 | Checkpoint A |
