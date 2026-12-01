//+------------------------------------------------------------------+
//| InspectBars.mq5 — task T2.3: print the last closed bars with     |
//| their indicator values and classification.                        |
//| Compare the printed values with the MT5 Data Window (Ctrl+D).     |
//+------------------------------------------------------------------+
#property script_show_inputs
#property version   "1.00"

#include <BBMA_v1/IndicatorSet.mqh>
#include <BBMA_v1/Patterns.mqh>

input ENUM_TIMEFRAMES InpTimeframe = PERIOD_M15; // Timeframe
input int             InpCount     = 3;          // Closed bars to print

void OnStart()
  {
   CIndicatorSet ind;
   if(!ind.Init(_Symbol, InpTimeframe))
     { Print("InspectBars: cannot create indicator handles"); return; }
   if(!ind.WaitReady(InpCount + 100, 10000))
     { Print("InspectBars: indicator data not ready"); return; }

   BarData bars[];
   if(!ind.GetBars(1, InpCount + 1, bars))           // +1: the first bar is only `prev`
     { Print("InspectBars: cannot read bars"); return; }

   for(int i = 1; i < ArraySize(bars); i++)
     {
      const BarData b = bars[i];
      BarClass bc = Classify(b, bars[i - 1]);
      PrintFormat("%s %s  O %.2f H %.2f L %.2f C %.2f | BB %.2f / %.2f / %.2f | "
                  "MA5H %.2f MA10H %.2f MA5L %.2f MA10L %.2f | EMA50 %.2f | %s",
                  EnumToString(InpTimeframe), TimeToString(b.time),
                  b.o, b.h, b.l, b.c, b.bbTop, b.bbMid, b.bbLow,
                  b.ma5h, b.ma10h, b.ma5l, b.ma10l, b.ema50, BarClassToString(bc));
     }
  }
//+------------------------------------------------------------------+
