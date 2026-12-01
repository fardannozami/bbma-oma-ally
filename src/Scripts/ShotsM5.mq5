//+------------------------------------------------------------------+
//| ShotsM5.mq5 — Checkpoint A helper (Constitution T1)              |
//| Run on an XAUUSD M5 chart. Attaches BBMA_v1\BBMA_Signals, waits   |
//| for its replay, then saves one screenshot per InpHours window:    |
//|   MQL5\Files\BBMA_v1_m5_<yyyy-mm-dd>_<hh>.png                      |
//+------------------------------------------------------------------+
#property script_show_inputs
#property version   "1.00"

input datetime InpFrom  = D'2026.11.23 00:00'; // From (server time)
input datetime InpTo    = D'2026.11.28 00:00'; // To, exclusive
input int      InpHours = 8;                   // Hours per screenshot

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
  }

//--- left-most visible bar = `target` shift; ALIGN_LEFT keeps that edge in the image
bool Shoot(const long cid, const int target, const int bars, const string file)
  {
   for(int k = 0; k < 10; k++)
     {
      int vis = (int)ChartGetInteger(cid, CHART_WIDTH_IN_BARS);
      ChartNavigate(cid, CHART_END, -(target - vis + 1));
      ChartRedraw(cid);
      Sleep(400);
      if(MathAbs((int)ChartGetInteger(cid, CHART_FIRST_VISIBLE_BAR) - target) <= 1)
         break;
     }
   Sleep(500);
   int width = MathMax(800, MathMin(2400, bars * 16 + 80));   // about 16 px per candle at scale 4
   return(ChartScreenShot(cid, file, width, 900, ALIGN_LEFT));
  }

void OnStart()
  {
   long cid = ChartID();
   StyleChart(cid);
   int h = iCustom(_Symbol, _Period, "BBMA_v1\\BBMA_Signals");
   if(h == INVALID_HANDLE || !ChartIndicatorAdd(cid, 0, h))
     { PrintFormat("ShotsM5: cannot attach BBMA_Signals (error %d)", GetLastError()); return; }

   //--- wait until the indicator has drawn its signal objects
   for(int w = 0; w < 60 && ObjectsTotal(cid, 0, -1) == 0 && !IsStopped(); w++)
      Sleep(500);
   Sleep(1500);
   PrintFormat("ShotsM5: %d chart objects drawn", ObjectsTotal(cid, 0, -1));

   for(datetime t = InpFrom; t < InpTo; t += InpHours * 3600)
     {
      datetime tEnd = t + InpHours * 3600 - 1;
      int sFirst = iBarShift(_Symbol, _Period, t, false);
      int sLast  = iBarShift(_Symbol, _Period, tEnd, false);
      if(iTime(_Symbol, _Period, sFirst) < t) sFirst--;       // first bar at or after t
      if(sFirst < sLast || iTime(_Symbol, _Period, sLast) < t)
         continue;                                             // no candles in this window
      MqlDateTime dt;
      TimeToStruct(t, dt);
      string file = StringFormat("BBMA_v1_m5_%04d-%02d-%02d_%02d.png", dt.year, dt.mon, dt.day, dt.hour);
      bool ok = Shoot(cid, sFirst + 1, sFirst - sLast + 3, file);
      PrintFormat("ShotsM5: %s %s", file, ok ? "saved" : "FAILED");
     }
  }
//+------------------------------------------------------------------+
