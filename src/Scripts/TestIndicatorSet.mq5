//+------------------------------------------------------------------+
//| TestIndicatorSet.mq5 — task T2.3: IndicatorSet values vs. values |
//| recalculated from raw prices (instead of the Data Window).        |
//| spec: 01-glossary.md §2                                           |
//+------------------------------------------------------------------+
#property script_show_inputs
#property version   "1.00"

#include <BBMA_v1/IndicatorSet.mqh>
#include <BBMA_v1/TestUtil.mqh>

input ENUM_TIMEFRAMES InpTimeframe = PERIOD_CURRENT; // Timeframe (current = chart)
input int             InpBars      = 50;         // Closed bars to check

#define EMA_SEED_BARS 1000   // EMA history used for the recalculation; old start values fade out

//--- rates[] oldest first; value for index i
double Sma(const MqlRates &r[], const int i, const int n)
  { double s = 0; for(int k = 0; k < n; k++) s += r[i - k].close; return(s / n); }

double StdDev(const MqlRates &r[], const int i, const int n, const double mean)
  { double s = 0; for(int k = 0; k < n; k++) s += MathPow(r[i - k].close - mean, 2); return(MathSqrt(s / n)); }

double Lwma(const MqlRates &r[], const int i, const int n, const bool high)
  {
   double s = 0, w = 0;
   for(int k = 0; k < n; k++)
     {
      double weight = n - k;                          // newest bar has the largest weight
      s += weight * (high ? r[i - k].high : r[i - k].low);
      w += weight;
     }
   return(s / w);
  }

bool Near(const double a, const double b, const double tol) { return(MathAbs(a - b) <= tol); }

void OnStart()
  {
   ENUM_TIMEFRAMES tf = (InpTimeframe == PERIOD_CURRENT ? (ENUM_TIMEFRAMES)_Period : InpTimeframe);
   CIndicatorSet ind;
   if(!ind.Init(_Symbol, tf) || !ind.WaitReady(EMA_SEED_BARS + InpBars + 10, 15000))
     { Print("TestIndicatorSet: indicator data not ready"); return; }

   BarData bars[];
   Check(ind.GetBars(1, InpBars, bars), "GetBars returns the requested closed bars");
   MqlRates r[];
   int total = EMA_SEED_BARS + InpBars;
   Check(CopyRates(_Symbol, tf, 1, total, r) == total, "raw rates available");
   if(g_testFail > 0) { TestSummary("TestIndicatorSet"); return; }

   //--- EMA recalculated over the whole window, seeded with the first close
   double alpha = 2.0 / (BBMA_EMA_PERIOD + 1.0);
   double ema[];
   ArrayResize(ema, total);
   ema[0] = r[0].close;
   for(int i = 1; i < total; i++)
      ema[i] = alpha * r[i].close + (1.0 - alpha) * ema[i - 1];

   double tol = 0.01;                                 // one cent on XAUUSD
   int bad = 0;
   for(int j = 0; j < InpBars; j++)
     {
      int i = EMA_SEED_BARS + j;                      // same bar in r[] and bars[]
      const BarData b = bars[j];
      double mid = Sma(r, i, BBMA_BB_PERIOD);
      double dev = StdDev(r, i, BBMA_BB_PERIOD, mid) * BBMA_BB_DEVIATION;
      bool ok = b.time == r[i].time &&
                Near(b.o, r[i].open, tol) && Near(b.h, r[i].high, tol) &&
                Near(b.l, r[i].low, tol)  && Near(b.c, r[i].close, tol) &&
                Near(b.bbMid, mid, tol) && Near(b.bbTop, mid + dev, tol) && Near(b.bbLow, mid - dev, tol) &&
                Near(b.ma5h,  Lwma(r, i, BBMA_MA_FAST, true),  tol) &&
                Near(b.ma10h, Lwma(r, i, BBMA_MA_SLOW, true),  tol) &&
                Near(b.ma5l,  Lwma(r, i, BBMA_MA_FAST, false), tol) &&
                Near(b.ma10l, Lwma(r, i, BBMA_MA_SLOW, false), tol) &&
                Near(b.ema50, ema[i], tol);
      if(!ok)
        {
         bad++;
         PrintFormat("mismatch %s: bb %.2f/%.2f/%.2f vs %.2f/%.2f/%.2f  ma %.2f %.2f %.2f %.2f vs %.2f %.2f %.2f %.2f  ema %.2f vs %.2f",
                     TimeToString(b.time), b.bbTop, b.bbMid, b.bbLow, mid + dev, mid, mid - dev,
                     b.ma5h, b.ma10h, b.ma5l, b.ma10l,
                     Lwma(r, i, 5, true), Lwma(r, i, 10, true), Lwma(r, i, 5, false), Lwma(r, i, 10, false),
                     b.ema50, ema[i]);
        }
     }
   Check(bad == 0, StringFormat("%s: %d bars match BB(20,2), LWMA 5/10 High/Low, EMA50 within %.2f (%d mismatches)",
                                EnumToString(tf), InpBars, tol, bad));
   Check(bars[InpBars - 1].time == iTime(_Symbol, tf, 1), "last bar returned is the last CLOSED bar (P3)");
   TestSummary("TestIndicatorSet");
  }
//+------------------------------------------------------------------+
