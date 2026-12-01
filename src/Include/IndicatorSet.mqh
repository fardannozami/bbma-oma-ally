//+------------------------------------------------------------------+
//| IndicatorSet.mqh — BB / MA / EMA handles for one timeframe       |
//| spec: 01-glossary.md §2, Constitution P3 and §5                   |
//| Handles are created once (Init) and released once (Release).      |
//| Only closed bars (shift >= 1) are ever returned.                  |
//+------------------------------------------------------------------+
#ifndef BBMA_V1_INDICATORSET_MQH
#define BBMA_V1_INDICATORSET_MQH

#include "Constants.mqh"
#include "Types.mqh"

class CIndicatorSet
  {
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_tf;
   int               m_bb, m_ma5h, m_ma10h, m_ma5l, m_ma10l, m_ema50;

   bool              Copy1(const int handle, const int buffer, const int shift,
                           const int count, double &dst[]) const
     { return(CopyBuffer(handle, buffer, shift, count, dst) == count); }

public:
                     CIndicatorSet(void) : m_symbol(""), m_tf(PERIOD_CURRENT),
                     m_bb(INVALID_HANDLE), m_ma5h(INVALID_HANDLE), m_ma10h(INVALID_HANDLE),
                     m_ma5l(INVALID_HANDLE), m_ma10l(INVALID_HANDLE), m_ema50(INVALID_HANDLE) {}
                    ~CIndicatorSet(void) { Release(); }

   bool              Init(const string symbol, const ENUM_TIMEFRAMES tf)
     {
      Release();
      m_symbol = symbol;
      m_tf     = tf;
      m_bb    = iBands(symbol, tf, BBMA_BB_PERIOD, BBMA_BB_SHIFT, BBMA_BB_DEVIATION, BBMA_BB_PRICE);
      m_ma5h  = iMA(symbol, tf, BBMA_MA_FAST, BBMA_MA_SHIFT, BBMA_MA_METHOD, PRICE_HIGH);
      m_ma10h = iMA(symbol, tf, BBMA_MA_SLOW, BBMA_MA_SHIFT, BBMA_MA_METHOD, PRICE_HIGH);
      m_ma5l  = iMA(symbol, tf, BBMA_MA_FAST, BBMA_MA_SHIFT, BBMA_MA_METHOD, PRICE_LOW);
      m_ma10l = iMA(symbol, tf, BBMA_MA_SLOW, BBMA_MA_SHIFT, BBMA_MA_METHOD, PRICE_LOW);
      m_ema50 = iMA(symbol, tf, BBMA_EMA_PERIOD, 0, MODE_EMA, BBMA_EMA_PRICE);
      return(m_bb != INVALID_HANDLE && m_ma5h != INVALID_HANDLE && m_ma10h != INVALID_HANDLE &&
             m_ma5l != INVALID_HANDLE && m_ma10l != INVALID_HANDLE && m_ema50 != INVALID_HANDLE);
     }

   void              Release(void)
     {
      if(m_bb    != INVALID_HANDLE) { IndicatorRelease(m_bb);    m_bb    = INVALID_HANDLE; }
      if(m_ma5h  != INVALID_HANDLE) { IndicatorRelease(m_ma5h);  m_ma5h  = INVALID_HANDLE; }
      if(m_ma10h != INVALID_HANDLE) { IndicatorRelease(m_ma10h); m_ma10h = INVALID_HANDLE; }
      if(m_ma5l  != INVALID_HANDLE) { IndicatorRelease(m_ma5l);  m_ma5l  = INVALID_HANDLE; }
      if(m_ma10l != INVALID_HANDLE) { IndicatorRelease(m_ma10l); m_ma10l = INVALID_HANDLE; }
      if(m_ema50 != INVALID_HANDLE) { IndicatorRelease(m_ema50); m_ema50 = INVALID_HANDLE; }
     }

   ENUM_TIMEFRAMES   Timeframe(void) const { return(m_tf); }

   //--- raw handles for plotting: 0 BB, 1 MA5H, 2 MA10H, 3 MA5L, 4 MA10L, 5 EMA50
   int               Handle(const int idx) const
     {
      switch(idx)
        {
         case 0:  return(m_bb);
         case 1:  return(m_ma5h);
         case 2:  return(m_ma10h);
         case 3:  return(m_ma5l);
         case 4:  return(m_ma10l);
         case 5:  return(m_ema50);
         default: return(INVALID_HANDLE);
        }
     }

   //--- true when every indicator has values for at least `bars` bars
   bool              IsReady(const int bars) const
     {
      return(BarsCalculated(m_bb) >= bars && BarsCalculated(m_ma5h) >= bars &&
             BarsCalculated(m_ma10h) >= bars && BarsCalculated(m_ma5l) >= bars &&
             BarsCalculated(m_ma10l) >= bars && BarsCalculated(m_ema50) >= bars);
     }

   //--- for scripts: wait until ready (an EA waits for the next tick instead)
   bool              WaitReady(const int bars, const int timeoutMs)
     {
      uint start = GetTickCount();
      while(!IsReady(bars))
        {
         if(IsStopped() || (int)(GetTickCount() - start) > timeoutMs)
            return(false);
         Sleep(50);
        }
      return(true);
     }

   //--- `count` closed bars ending at `shift` (shift >= 1), returned OLDEST first:
   //    out[0] = bar at shift+count-1, out[count-1] = bar at shift
   bool              GetBars(const int shift, const int count, BarData &out[]) const
     {
      if(shift < 1 || count < 1)                      // spec: P3, never the forming bar
         return(false);
      MqlRates r[];
      double top[], mid[], low[], a5h[], a10h[], a5l[], a10l[], ema[];
      if(CopyRates(m_symbol, m_tf, shift, count, r) != count)  return(false);
      if(!Copy1(m_bb,    1, shift, count, top))  return(false);  // iBands: 1 = upper
      if(!Copy1(m_bb,    0, shift, count, mid))  return(false);  //         0 = base (mid)
      if(!Copy1(m_bb,    2, shift, count, low))  return(false);  //         2 = lower
      if(!Copy1(m_ma5h,  0, shift, count, a5h))  return(false);
      if(!Copy1(m_ma10h, 0, shift, count, a10h)) return(false);
      if(!Copy1(m_ma5l,  0, shift, count, a5l))  return(false);
      if(!Copy1(m_ma10l, 0, shift, count, a10l)) return(false);
      if(!Copy1(m_ema50, 0, shift, count, ema))  return(false);

      ArrayResize(out, count);
      for(int i = 0; i < count; i++)                  // Copy* arrays are oldest first
        {
         out[i].time  = r[i].time;
         out[i].o     = r[i].open;  out[i].h = r[i].high;
         out[i].l     = r[i].low;   out[i].c = r[i].close;
         out[i].bbTop = top[i];     out[i].bbMid = mid[i];  out[i].bbLow = low[i];
         out[i].ma5h  = a5h[i];     out[i].ma10h = a10h[i];
         out[i].ma5l  = a5l[i];     out[i].ma10l = a10l[i];
         out[i].ema50 = ema[i];
        }
      return(true);
     }

   //--- the closed bar that opened exactly at `time` and the bar before it
   bool              GetBarAt(const datetime time, BarData &cur, BarData &prev) const
     {
      int shift = iBarShift(m_symbol, m_tf, time, true);
      if(shift < 1)
         return(false);
      BarData two[];
      if(!GetBars(shift, 2, two))
         return(false);
      prev = two[0];
      cur  = two[1];
      return(cur.time == time);
     }
  };

#endif
//+------------------------------------------------------------------+
