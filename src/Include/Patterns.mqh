//+------------------------------------------------------------------+
//| Patterns.mqh — pure bar classification (CSAK, CSM, Touch)        |
//| spec: 01-glossary.md §3, decisions G1–G10                         |
//| Pure: data in, data out. No indicator, chart, or trade calls      |
//| (Constitution P5).                                                |
//+------------------------------------------------------------------+
#ifndef BBMA_V1_PATTERNS_MQH
#define BBMA_V1_PATTERNS_MQH

#include "Types.mqh"

//--- spec: 01-glossary.md §2 helper values
double MAHTop(const BarData &b) { return(MathMax(b.ma5h, b.ma10h)); }   // outer MA High line
double MALBot(const BarData &b) { return(MathMin(b.ma5l, b.ma10l)); }   // outer MA Low line
double MALTop(const BarData &b) { return(MathMax(b.ma5l, b.ma10l)); }   // inner MA Low line
double MAHBot(const BarData &b) { return(MathMin(b.ma5h, b.ma10h)); }   // inner MA High line

//--- spec: 01-glossary.md §3.1 helper state; "break" = close beyond the line (G1, G2)
bool IsAbove(const BarData &b) { return(b.c > MAHTop(b) && b.c > b.bbMid); }
bool IsBelow(const BarData &b) { return(b.c < MALBot(b) && b.c < b.bbMid); }

//--- spec: 01-glossary.md §3.2 CSM; every qualifying bar is a CSM (G9)
bool IsCsmBuy(const BarData &b)  { return(b.c > MAHTop(b) && b.c > b.bbTop); }
bool IsCsmSell(const BarData &b) { return(b.c < MALBot(b) && b.c < b.bbLow); }

//--- spec: 01-glossary.md §3.1 CSAK; first bar that completes all breaks (G3),
//    not closing outside the BB, so a CSM is never also a CSAK (G4)
bool IsCsakBuy(const BarData &cur, const BarData &prev)
  { return(IsAbove(cur) && !IsAbove(prev) && cur.c <= cur.bbTop); }
bool IsCsakSell(const BarData &cur, const BarData &prev)
  { return(IsBelow(cur) && !IsBelow(prev) && cur.c >= cur.bbLow); }

//--- spec: 01-glossary.md §3.3 Touch; wick reaches the nearest line of the zone, any close (G10)
bool IsTouchLow(const BarData &b)  { return(b.l <= MALTop(b)); }
bool IsTouchHigh(const BarData &b) { return(b.h >= MAHBot(b)); }

//--- classify one closed bar; prev is the closed bar right before it
//    (no candle-colour rule anywhere, G8)
BarClass Classify(const BarData &cur, const BarData &prev)
  {
   BarClass bc;
   BarClassReset(bc, cur.time);
   bc.csmBuy   = IsCsmBuy(cur);
   bc.csmSell  = IsCsmSell(cur);
   bc.csakBuy  = IsCsakBuy(cur, prev);
   bc.csakSell = IsCsakSell(cur, prev);
   bc.touchLow  = IsTouchLow(cur);
   bc.touchHigh = IsTouchHigh(cur);
   return(bc);
  }

//--- "CSAK_BUY|TOUCH_LOW" style text, "NONE" when no flag is set (log and golden cases)
string BarClassToString(const BarClass &bc)
  {
   string s = "";
   if(bc.csakBuy)  s += (s == "" ? "" : "|") + "CSAK_BUY";
   if(bc.csakSell) s += (s == "" ? "" : "|") + "CSAK_SELL";
   if(bc.csmBuy)   s += (s == "" ? "" : "|") + "CSM_BUY";
   if(bc.csmSell)  s += (s == "" ? "" : "|") + "CSM_SELL";
   if(bc.touchLow) s += (s == "" ? "" : "|") + "TOUCH_LOW";
   if(bc.touchHigh)s += (s == "" ? "" : "|") + "TOUCH_HIGH";
   return(s == "" ? "NONE" : s);
  }

bool BarClassAny(const BarClass &bc)
  { return(bc.csakBuy || bc.csakSell || bc.csmBuy || bc.csmSell || bc.touchLow || bc.touchHigh); }

#endif
//+------------------------------------------------------------------+
