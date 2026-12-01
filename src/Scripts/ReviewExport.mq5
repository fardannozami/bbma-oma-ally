//+------------------------------------------------------------------+
//| ReviewExport.mq5 — task T2.4 helper: candles + flags for review  |
//| For every closed candle in [InpFrom, InpTo) on the chart TF:      |
//|  - one CSV row in MQL5\Files\BBMA_v1_review.csv                    |
//|  - BB / MA5-10 High-Low / EMA50 lines and CSAK / CSM labels       |
//|  - one screenshot per day: MQL5\Files\BBMA_v1_review_<date>.png    |
//| The owner marks right/wrong; confirmed rows become golden cases.  |
//+------------------------------------------------------------------+
#property script_show_inputs
#property version   "1.00"

#include <BBMA_v1/IndicatorSet.mqh>
#include <BBMA_v1/Patterns.mqh>

input datetime InpFrom = D'2026.11.23 00:00'; // From (server time)
input datetime InpTo   = D'2026.11.28 00:00'; // To, exclusive

#define PFX "BBMA_v1_rev_"

void Seg(const string name, const datetime t1, const double p1, const datetime t2, const double p2,
         const color clr, const int width, const ENUM_LINE_STYLE style)
  {
   ObjectCreate(0, name, OBJ_TREND, 0, t1, p1, t2, p2);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
   ObjectSetInteger(0, name, OBJPROP_STYLE, style);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
  }

void Label(const string name, const datetime t, const double price, const string text,
           const color clr, const ENUM_ANCHOR_POINT anchor)
  {
   ObjectCreate(0, name, OBJ_TEXT, 0, t, price);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial Bold");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, 8);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
  }

void StyleChart(const long cid)
  {
   ChartSetInteger(cid, CHART_MODE, CHART_CANDLES);
   ChartSetInteger(cid, CHART_SHOW_GRID, false);
   ChartSetInteger(cid, CHART_COLOR_BACKGROUND, clrBlack);
   ChartSetInteger(cid, CHART_COLOR_FOREGROUND, clrWhite);
   ChartSetInteger(cid, CHART_COLOR_CHART_UP, clrWhite);
   ChartSetInteger(cid, CHART_COLOR_CHART_DOWN, clrWhite);
   ChartSetInteger(cid, CHART_COLOR_CANDLE_BULL, clrLime);
   ChartSetInteger(cid, CHART_COLOR_CANDLE_BEAR, clrRed);
   ChartSetInteger(cid, CHART_SCALE, 4);
   ChartSetInteger(cid, CHART_AUTOSCROLL, false);
   ChartSetInteger(cid, CHART_SHIFT, false);
   ChartSetInteger(cid, CHART_SHOW_PERIOD_SEP, true);
   ChartSetInteger(cid, CHART_SHOW_OBJECT_DESCR, true);
  }

//--- scroll so that the day's first candle is the left-most visible bar, then save a
//    screenshot aligned to the LEFT edge (ALIGN_RIGHT would render the newest bars instead)
bool ShootDay(const long cid, const datetime dayStart, const datetime lastTime, const string file)
  {
   int shiftFirst = iBarShift(_Symbol, _Period, dayStart, false);
   int shiftLast  = iBarShift(_Symbol, _Period, lastTime, false);
   int target     = shiftFirst + 2;                   // two candles of context before the day
   int bars       = target - shiftLast + 3;
   ChartSetInteger(cid, CHART_SCALE, 4);
   int first = -1;
   for(int k = 0; k < 10; k++)
     {
      int vis = (int)ChartGetInteger(cid, CHART_WIDTH_IN_BARS);
      ChartNavigate(cid, CHART_END, -(target - vis + 1));
      ChartRedraw(cid);
      Sleep(400);
      first = (int)ChartGetInteger(cid, CHART_FIRST_VISIBLE_BAR);
      if(MathAbs(first - target) <= 1)
         break;
     }
   Sleep(500);
   //--- about 16 px per candle at scale 4
   int width = MathMax(800, MathMin(2400, bars * 16 + 80));
   PrintFormat("ReviewExport: %s first visible %s (wanted %s), %d px",
               file, TimeToString(iTime(_Symbol, _Period, first)),
               TimeToString(iTime(_Symbol, _Period, target)), width);
   return(ChartScreenShot(cid, file, width, 900, ALIGN_LEFT));
  }

void OnStart()
  {
   long cid = ChartID();
   ObjectsDeleteAll(0, PFX);
   StyleChart(cid);

   CIndicatorSet ind;
   if(!ind.Init(_Symbol, _Period) || !ind.WaitReady(1000, 15000))
     { Print("ReviewExport: indicator data not ready"); return; }

   int shiftFrom = iBarShift(_Symbol, _Period, InpFrom, false);
   int shiftTo   = iBarShift(_Symbol, _Period, InpTo - 1, false);
   if(shiftTo < 1) shiftTo = 1;                       // closed bars only (P3)
   int count = shiftFrom - shiftTo + 2;               // +1 bar before InpFrom as `prev`
   BarData bars[];
   if(shiftFrom < shiftTo || !ind.GetBars(shiftTo, count, bars))
     { Print("ReviewExport: cannot read bars"); return; }

   int fh = FileOpen("BBMA_v1_review.csv", FILE_WRITE | FILE_TXT | FILE_ANSI);
   FileWriteString(fh, "time,o,h,l,c,bb_top,bb_mid,bb_low,ma5h,ma10h,ma5l,ma10l,ema50,flags,review\r\n");

   int flagged = 0, n = 0;
   for(int i = 1; i < ArraySize(bars); i++)
     {
      const BarData b = bars[i];
      if(b.time < InpFrom || b.time >= InpTo)
         continue;
      n++;
      BarClass bc = Classify(b, bars[i - 1]);
      bc.touchLow = false;                            // M15 review covers CSAK / CSM only
      bc.touchHigh = false;
      string flags = BarClassToString(bc);
      FileWriteString(fh, StringFormat("%s,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%s,\r\n",
                      TimeToString(b.time, TIME_DATE | TIME_MINUTES), b.o, b.h, b.l, b.c,
                      b.bbTop, b.bbMid, b.bbLow, b.ma5h, b.ma10h, b.ma5l, b.ma10l, b.ema50, flags));

      //--- lines from the previous bar to this one
      const BarData p = bars[i - 1];
      string id = IntegerToString((long)b.time);
      Seg(PFX + "bbt" + id, p.time, p.bbTop, b.time, b.bbTop, clrLimeGreen, 1, STYLE_SOLID);
      Seg(PFX + "bbm" + id, p.time, p.bbMid, b.time, b.bbMid, clrLimeGreen, 1, STYLE_DOT);
      Seg(PFX + "bbl" + id, p.time, p.bbLow, b.time, b.bbLow, clrLimeGreen, 1, STYLE_SOLID);
      Seg(PFX + "m5h" + id, p.time, p.ma5h, b.time, b.ma5h, clrRed, 1, STYLE_SOLID);
      Seg(PFX + "m10h" + id, p.time, p.ma10h, b.time, b.ma10h, clrOrangeRed, 2, STYLE_SOLID);
      Seg(PFX + "m5l" + id, p.time, p.ma5l, b.time, b.ma5l, clrDodgerBlue, 1, STYLE_SOLID);
      Seg(PFX + "m10l" + id, p.time, p.ma10l, b.time, b.ma10l, clrRoyalBlue, 2, STYLE_SOLID);
      Seg(PFX + "ema" + id, p.time, p.ema50, b.time, b.ema50, clrAqua, 2, STYLE_SOLID);

      //--- labels: buy-side flags under the candle, sell-side flags above
      if(!BarClassAny(bc))
         continue;
      flagged++;
      string below = "", above = "";
      if(bc.csakBuy)  below += "CSAK ";
      if(bc.csmBuy)   below += "CSM ";
      if(bc.csakSell) above += "CSAK ";
      if(bc.csmSell)  above += "CSM ";
      double off = (b.bbTop - b.bbLow) * 0.03;
      if(below != "") Label(PFX + "lb" + id, b.time, b.l - off, below, clrAqua, ANCHOR_UPPER);
      if(above != "") Label(PFX + "la" + id, b.time, b.h + off, above, clrYellow, ANCHOR_LOWER);
     }
   FileClose(fh);
   ChartRedraw(cid);
   PrintFormat("ReviewExport: %d candles, %d with flags -> MQL5\\Files\\BBMA_v1_review.csv", n, flagged);

   //--- one screenshot per calendar day that has candles
   for(datetime day = InpFrom; day < InpTo; day += 86400)
     {
      int sLast = iBarShift(_Symbol, _Period, day + 86400 - 1, false);
      if(sLast < 1) sLast = 1;
      datetime lastTime = iTime(_Symbol, _Period, sLast);
      if(lastTime < day)
         continue;                                    // no candles that day
      MqlDateTime dt;
      TimeToStruct(day, dt);
      string file = StringFormat("BBMA_v1_review_%04d-%02d-%02d.png", dt.year, dt.mon, dt.day);
      bool ok = ShootDay(cid, day, lastTime, file);
      PrintFormat("ReviewExport: %s %s", file, ok ? "saved" : "FAILED");
     }
  }
//+------------------------------------------------------------------+
