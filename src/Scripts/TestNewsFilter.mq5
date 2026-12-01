//+------------------------------------------------------------------+
//| TestNewsFilter.mq5 — task T5.3: AC-N1…AC-N7                      |
//| spec: 03-news-filter.md §4                                        |
//| Writes its own CSV files to Common\Files (BBMA_test_news*.csv).   |
//| AC-N5 (pending stays after a block) is the engine rule RE-ENT-3,  |
//| tested as AC-16/20 in TestReentryEngine; AC-N6 (open positions    |
//| untouched) is an EA rule checked in task T7.3.                     |
//+------------------------------------------------------------------+
#property version   "1.00"

#include <BBMA_v1/NewsFilter.mqh>
#include <BBMA_v1/TestUtil.mqh>

#define F_OK      "BBMA_test_news.csv"
#define F_BADROW  "BBMA_test_news_badrow.csv"
#define F_BADHEAD "BBMA_test_news_badhead.csv"
#define F_MISSING "BBMA_test_news_missing.csv"

void WriteFile(const string name, const string content)
  {
   int h = FileOpen(name, FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON);
   FileWriteString(h, content);
   FileClose(h);
  }

bool Blocked(const CNewsFilter &f, const string time, string &ev)
  { return(f.IsBlocked(StringToTime(time), 10, ev)); }

void OnStart()
  {
   //--- out of order on purpose: the loader must sort
   WriteFile(F_OK,
             BBMA_NEWS_CSV_HEADER + "\r\n" +
             "2026-01-13 15:30,USD,MEDIUM,Retail Sales\r\n" +
             "2026-01-09 15:30,USD,HIGH,Nonfarm Payrolls\r\n" +
             "2026-01-08 10:00,EUR,HIGH,ECB Rate\r\n" +
             "2026-01-14 21:00,USD,HIGH,FOMC Statement\r\n" +
             "\r\n");
   WriteFile(F_BADROW, BBMA_NEWS_CSV_HEADER + "\r\n2026-01-09 15:30,USD,HIGH,NFP\r\n2026/01/10 x,USD,HIGH,Bad\r\n");
   WriteFile(F_BADHEAD, "time,currency\r\n2026-01-09 15:30,USD,HIGH,NFP\r\n");
   FileDelete(F_MISSING, FILE_COMMON);

   CNewsFilter f;
   string ev;
   bool loaded = f.LoadCsv(F_OK, "USD");             // load first: MQL5 may evaluate arguments right to left
   Check(loaded && f.Count() == 2, StringFormat("load: 2 USD HIGH events kept (got %d)", f.Count()));
   Check(f.FirstEvent() == D'2026.01.09 15:30' && f.LastEvent() == D'2026.01.14 21:00', "load: events sorted by time");

   //--- AC-N1 … AC-N3: window [T-10, T+10] around NFP 15:30, inclusive
   Check(Blocked(f, "2026.01.09 15:20", ev) && ev == "Nonfarm Payrolls", "AC-N1 15:20 blocked (T-10, inclusive)");
   Check(Blocked(f, "2026.01.09 15:30", ev), "AC-N1 15:30 blocked (event time)");
   Check(Blocked(f, "2026.01.09 15:40", ev), "AC-N2 15:40 blocked (T+10, inclusive)");
   Check(!Blocked(f, "2026.01.09 15:19", ev), "AC-N3 15:19 allowed");
   Check(!Blocked(f, "2026.01.09 15:45", ev), "AC-N3 15:45 allowed");

   //--- AC-N4 + NEWS-EVT-1: medium importance and other currencies are ignored
   Check(!Blocked(f, "2026.01.13 15:30", ev), "AC-N4 medium-importance event does not block");
   Check(!Blocked(f, "2026.01.08 10:00", ev), "NEWS-EVT-1 EUR event does not block");
   Check(Blocked(f, "2026.01.14 20:55", ev) && ev == "FOMC Statement", "last event in the file blocks too");
   Check(!Blocked(f, "2026.01.20 12:00", ev), "time after every event is allowed");

   //--- AC-N7 + NEWS-SRC-2: missing or bad files fail the whole load
   CNewsFilter g;
   Check(!g.LoadCsv(F_MISSING, "USD") && !g.IsLoaded(), "AC-N7 missing file -> load fails");
   Check(!g.LoadCsv(F_BADROW, "USD") && g.Count() == 0, "NEWS-SRC-2 one bad row -> load fails, nothing kept");
   Check(!g.LoadCsv(F_BADHEAD, "USD"), "NEWS-SRC-2 wrong header -> load fails");

   //--- ParseTime accepts both separators, rejects junk
   Check(CNewsFilter::ParseTime("2026-01-09 15:30") == D'2026.01.09 15:30', "ParseTime: dashes");
   Check(CNewsFilter::ParseTime("2026.01.09 15:30") == D'2026.01.09 15:30', "ParseTime: dots");
   Check(CNewsFilter::ParseTime("2026-1-9 15:30") == 0, "ParseTime: rejects short date");

   //--- SaveCsv -> LoadCsv round trip
   Check(f.SaveCsv("BBMA_test_news_roundtrip.csv", "USD"), "SaveCsv writes");
   CNewsFilter r;
   Check(r.LoadCsv("BBMA_test_news_roundtrip.csv", "USD") && r.Count() == 2 && r.FirstEvent() == f.FirstEvent(),
         "SaveCsv -> LoadCsv round trip");

   TestSummary("TestNewsFilter");
  }
//+------------------------------------------------------------------+
