//+------------------------------------------------------------------+
//| RunGoldenTests.mq5 — task T2.5: real bars -> expected flags      |
//| spec: Constitution T2/T3, specs/acceptance/golden-cases.csv       |
//| The CSV is read from MQL5\Files\BBMA_v1\ (linked to               |
//| specs/acceptance by `./build.sh link`).                           |
//|                                                                   |
//| CSV columns: symbol,tf,bar_time,expected,note                     |
//|   tf        M5, M15, M30, H1, H4, D1                              |
//|   bar_time  bar OPEN time in server time, YYYY-MM-DD HH:MM        |
//|   expected  NONE, or flags joined by '|' in any order:            |
//|             CSAK_BUY CSAK_SELL CSM_BUY CSM_SELL                    |
//|             TOUCH_LOW TOUCH_HIGH TOUCH_NONE                        |
//|   CSAK / CSM flags are always compared. Touch flags are compared   |
//|   only when the row names one (TOUCH_NONE = expect no touch).      |
//+------------------------------------------------------------------+
#property script_show_inputs
#property version   "1.00"

#include <BBMA_v1/IndicatorSet.mqh>
#include <BBMA_v1/Patterns.mqh>
#include <BBMA_v1/TestUtil.mqh>

input string InpFile   = "BBMA_v1\\golden-cases.csv"; // Golden case file (MQL5\Files)
input string InpSymbol = "";                           // Symbol override (broker suffix), empty = use CSV

bool ParseTf(const string s, ENUM_TIMEFRAMES &tf)
  {
   if(s == "M5")  { tf = PERIOD_M5;  return(true); }
   if(s == "M15") { tf = PERIOD_M15; return(true); }
   if(s == "M30") { tf = PERIOD_M30; return(true); }
   if(s == "H1")  { tf = PERIOD_H1;  return(true); }
   if(s == "H4")  { tf = PERIOD_H4;  return(true); }
   if(s == "D1")  { tf = PERIOD_D1;  return(true); }
   return(false);
  }

//--- flags in a fixed order, so "TOUCH_LOW|CSAK_BUY" equals "CSAK_BUY|TOUCH_LOW";
//    unknown tokens (TOUCH_NONE) drop out
string Canonical(const string flags)
  {
   string order[] = {"CSAK_BUY", "CSAK_SELL", "CSM_BUY", "CSM_SELL", "TOUCH_LOW", "TOUCH_HIGH"};
   string parts[];
   int n = StringSplit(flags, '|', parts);
   string out = "";
   for(int k = 0; k < ArraySize(order); k++)
      for(int i = 0; i < n; i++)
        {
         string p = parts[i];
         StringTrimLeft(p); StringTrimRight(p);
         if(p == order[k]) { out += (out == "" ? "" : "|") + p; break; }
        }
   return(out == "" ? "NONE" : out);
  }

void RunCase(const int line, const string symbol, const string tfText,
             const string timeText, const string expected, const string note)
  {
   string name = StringFormat("line %d %s %s %s (%s)", line, symbol, tfText, timeText, note);
   ENUM_TIMEFRAMES tf;
   if(!ParseTf(tfText, tf)) { Check(false, name + ": unknown tf"); return; }
   string t = timeText;
   StringReplace(t, "-", ".");
   datetime barTime = StringToTime(t);
   if(barTime == 0) { Check(false, name + ": bad bar_time"); return; }

   CIndicatorSet ind;
   if(!ind.Init(symbol, tf)) { Check(false, name + ": no indicator handles"); return; }

   //--- history for old dates may still be downloading: retry for a few seconds
   BarData cur, prev;
   ZeroMemory(cur);
   ZeroMemory(prev);
   bool got = false;
   for(int attempt = 0; attempt < 50 && !got && !IsStopped(); attempt++)
     {
      int shift = iBarShift(symbol, tf, barTime, true);
      if(shift >= 1 && ind.IsReady(shift + 2))
         got = ind.GetBarAt(barTime, cur, prev);
      if(!got) Sleep(100);
     }
   if(!got) { Check(false, name + ": bar not found or data not ready"); return; }

   BarClass bc = Classify(cur, prev);
   if(StringFind(expected, "TOUCH") < 0)
     {
      bc.touchLow  = false;                       // row only covers CSAK / CSM
      bc.touchHigh = false;
     }
   CheckStr(BarClassToString(bc), Canonical(expected), name);
  }

void OnStart()
  {
   int h = FileOpen(InpFile, FILE_READ | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE)
     { PrintFormat("RunGoldenTests: cannot open MQL5\\Files\\%s (error %d)", InpFile, GetLastError()); return; }

   int line = 0, cases = 0;
   while(!FileIsEnding(h) && !IsStopped())
     {
      string row = FileReadString(h);
      line++;
      StringTrimRight(row);
      if(line == 1 || row == "" || StringGetCharacter(row, 0) == '#')
         continue;                                    // header, blank, comment
      string col[];
      if(StringSplit(row, ',', col) < 4)
        { Check(false, StringFormat("line %d: fewer than 4 columns", line)); continue; }
      string symbol = (InpSymbol != "" ? InpSymbol : col[0]);
      string note   = (ArraySize(col) > 4 ? col[4] : "");
      RunCase(line, symbol, col[1], col[2], col[3], note);
      cases++;
     }
   FileClose(h);

   if(cases == 0)
      Print("RunGoldenTests: no cases in the file yet (task T2.4)");
   TestSummary("RunGoldenTests");
  }
//+------------------------------------------------------------------+
