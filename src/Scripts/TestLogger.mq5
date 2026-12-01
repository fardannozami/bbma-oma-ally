//+------------------------------------------------------------------+
//| TestLogger.mq5 — task T1.2: write 3 rows, read the file back     |
//| Output file: Common\Files\BBMA_test_log.csv (deleted first)       |
//+------------------------------------------------------------------+
#property script_show_inputs
#property version   "1.00"

#include <BBMA_v1/Logger.mqh>

#define TEST_FILE "BBMA_test_log.csv"

int g_pass = 0, g_fail = 0;

void Check(const bool ok, const string name)
  {
   if(ok) g_pass++; else g_fail++;
   PrintFormat("%s  %s", ok ? "PASS" : "FAIL", name);
  }

void OnStart()
  {
   FileDelete(TEST_FILE, FILE_COMMON);

   CBBMALogger log;
   Check(log.Open(TEST_FILE, 2), "open new file");

   LogRow r;
   //--- row 1: a classified M15 bar with indicator values
   LogRowReset(r);
   r.time = D'2026.01.09 10:00'; r.tf = "M15"; r.event = "CSAK"; r.dir = BBMA_DIR_BUY;
   r.hasBar = true;
   r.bar.o = 2650.10; r.bar.h = 2662.40; r.bar.l = 2648.90; r.bar.c = 2661.75;
   r.bar.bbTop = 2668.00; r.bar.bbMid = 2655.20; r.bar.bbLow = 2642.40;
   r.bar.ma5h = 2658.30; r.bar.ma10h = 2659.10; r.bar.ma5l = 2649.80; r.bar.ma10l = 2650.60;
   r.bar.ema50 = 2653.00;
   Check(log.Write(r), "write bar row");

   //--- row 2: an engine event without bar data
   LogRowReset(r);
   r.time = D'2026.01.09 11:30'; r.tf = "M15"; r.event = "REENTRY"; r.dir = BBMA_DIR_BUY;
   r.reentryTime = D'2026.01.09 11:30'; r.ctxStart = D'2026.01.09 10:00'; r.entryCount = 0;
   Check(log.Write(r), "write event row");

   //--- row 3: a blocked entry; the comma in the reason must not split the column
   LogRowReset(r);
   r.time = D'2026.01.09 12:05'; r.tf = "M5"; r.event = "ENTRY"; r.dir = BBMA_DIR_BUY;
   r.decision = "BLOCKED"; r.reason = "spread 12.0 pips, max 10.0";
   Check(log.Write(r), "write decision row");
   log.Close();

   //--- read back
   int h = FileOpen(TEST_FILE, FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON);
   Check(h != INVALID_HANDLE, "reopen for reading");
   if(h == INVALID_HANDLE) { Summary(); return; }
   string lines[];
   while(!FileIsEnding(h))
     {
      int n = ArraySize(lines);
      ArrayResize(lines, n + 1);
      lines[n] = FileReadString(h);
     }
   FileClose(h);

   Check(ArraySize(lines) == 4, StringFormat("4 lines (header + 3), got %d", ArraySize(lines)));
   if(ArraySize(lines) == 4)
     {
      string expectHeader = BBMA_LOG_HEADER;
      Check(lines[0] == expectHeader, "header matches");
      string cols[];
      int nHeader = StringSplit(lines[0], ',', cols);
      for(int i = 1; i < 4; i++)
         Check(StringSplit(lines[i], ',', cols) == nHeader,
               StringFormat("row %d has %d columns", i, nHeader));
      Check(StringFind(lines[1], "2661.75") > 0, "row 1 contains close price");
      Check(StringFind(lines[3], "spread 12.0 pips; max 10.0") > 0, "row 3 comma escaped");
     }

   //--- appending to an existing file must not repeat the header
   Check(log.Open(TEST_FILE, 2), "reopen for append");
   LogRowReset(r); r.time = D'2026.01.09 12:10'; r.event = "APPEND";
   log.Write(r);
   log.Close();
   h = FileOpen(TEST_FILE, FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON);
   int count = 0, headers = 0;
   while(!FileIsEnding(h))
     {
      string s = FileReadString(h);
      count++;
      if(StringFind(s, "time,tf,event") == 0) headers++;
     }
   FileClose(h);
   Check(count == 5 && headers == 1, StringFormat("append: 5 lines, 1 header (got %d, %d)", count, headers));

   Summary();
  }

void Summary()
  {
   PrintFormat("TestLogger: %d passed, %d failed -> %s", g_pass, g_fail, g_fail == 0 ? "OK" : "FAILED");
  }
//+------------------------------------------------------------------+
