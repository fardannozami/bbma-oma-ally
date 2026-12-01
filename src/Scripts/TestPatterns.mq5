//+------------------------------------------------------------------+
//| TestPatterns.mq5 — task T2.2: hand-made bars -> expected flags   |
//| spec: 01-glossary.md §3, decisions G1–G10                         |
//| Fixed levels used by Bar() unless a test changes them:            |
//|   BB top 110 / mid 100 / low 90                                   |
//|   MA5H 103, MA10H 104 -> outer MA High = 104                      |
//|   MA5L  97, MA10L  96 -> outer MA Low  =  96                      |
//+------------------------------------------------------------------+
#property version   "1.00"

#include <BBMA_v1/Patterns.mqh>
#include <BBMA_v1/TestUtil.mqh>

BarData Bar(const double o, const double h, const double l, const double c)
  {
   BarData b;
   b.time  = D'2026.01.05 10:00';
   b.o = o; b.h = h; b.l = l; b.c = c;
   b.bbTop = 110.0; b.bbMid = 100.0; b.bbLow = 90.0;
   b.ma5h  = 103.0; b.ma10h = 104.0;
   b.ma5l  = 97.0;  b.ma10l = 96.0;
   b.ema50 = 100.0;
   return(b);
  }

//--- a quiet bar inside the MA band: no flag at all
BarData Neutral(void) { return(Bar(99.0, 101.0, 98.0, 100.0)); }

//--- compares every flag
void Expect(const BarData &cur, const BarData &prev, const string expected, const string name)
  {
   BarClass bc = Classify(cur, prev);
   CheckStr(BarClassToString(bc), expected, name);
  }

//--- compares CSAK / CSM flags only (a breakout candle always touches the MA zone it breaks)
void ExpectCs(const BarData &cur, const BarData &prev, const string expected, const string name)
  {
   BarClass bc = Classify(cur, prev);
   bc.touchLow  = false;
   bc.touchHigh = false;
   CheckStr(BarClassToString(bc), expected, name);
  }

void OnStart()
  {
   BarData prev, cur;

   //--- §3.1 CSAK buy -----------------------------------------------------
   ExpectCs(Bar(99, 106, 98, 105), Neutral(), "CSAK_BUY", "CSAK buy: closes above MA High + Mid from below");

   cur = Bar(103, 106, 102, 105); prev = Bar(100, 105, 100, 105);
   ExpectCs(cur, prev, "NONE", "CSAK buy: not repeated when previous bar was already above (G3)");

   // G3: breaks over two candles. Prev closes above the MAs but below Mid, cur closes above both.
   prev = Bar(103, 105.5, 102, 105); prev.bbMid = 106.0;
   cur  = Bar(105, 107.5, 104, 107);
   ExpectCs(cur, prev, "CSAK_BUY", "CSAK buy: MA break then Mid break in a later candle (G3)");

   ExpectCs(Bar(99, 105, 98, 104), Neutral(), "NONE", "CSAK buy: close == outer MA High is not a break (G1)");
   ExpectCs(Bar(99, 108, 98, 103.5), Neutral(), "NONE", "CSAK buy: close between MA5H and MA10H is no break (G2)");
   ExpectCs(Bar(99, 108, 98, 102), Neutral(), "NONE", "CSAK buy: wick above, close below MA High is no break (G1)");

   cur = Bar(99, 106, 98, 105); cur.bbMid = 105.5;
   ExpectCs(cur, Neutral(), "NONE", "CSAK buy: above MAs but below Mid BB (G2)");

   ExpectCs(Bar(99, 111, 98, 110), Neutral(), "CSAK_BUY", "CSAK buy: close == Top BB is still CSAK (<=)");
   ExpectCs(Bar(106, 107, 98, 105), Neutral(), "CSAK_BUY", "CSAK buy: bearish candle still counts (G8)");

   //--- §3.1 CSAK sell ----------------------------------------------------
   ExpectCs(Bar(101, 102, 94, 95), Neutral(), "CSAK_SELL", "CSAK sell: closes below MA Low + Mid from above");

   cur = Bar(97, 98, 93, 94); prev = Bar(100, 100, 95, 95);
   ExpectCs(cur, prev, "NONE", "CSAK sell: not repeated when previous bar was already below (G3)");

   prev = Bar(97, 98, 94.5, 95); prev.bbMid = 94.0;
   cur  = Bar(95, 96, 92.5, 93);
   ExpectCs(cur, prev, "CSAK_SELL", "CSAK sell: MA break then Mid break in a later candle (G3)");

   ExpectCs(Bar(101, 102, 95, 96), Neutral(), "NONE", "CSAK sell: close == outer MA Low is not a break (G1)");
   ExpectCs(Bar(101, 102, 89, 90), Neutral(), "CSAK_SELL", "CSAK sell: close == Low BB is still CSAK (>=)");

   //--- §3.2 CSM ----------------------------------------------------------
   ExpectCs(Bar(105, 112, 104, 111), Neutral(), "CSM_BUY", "CSM buy: close above Top BB, not also CSAK (G4)");
   ExpectCs(Bar(105, 113, 104, 112), Bar(108, 112, 107, 111), "CSM_BUY", "CSM buy: every bar outside BB counts (G9)");
   ExpectCs(Bar(113, 114, 110.5, 111), Neutral(), "CSM_BUY", "CSM buy: bearish candle still counts (G8)");
   ExpectCs(Bar(105, 112, 104, 110), Neutral(), "CSAK_BUY", "CSM buy: close == Top BB is not CSM");

   ExpectCs(Bar(95, 96, 88, 89), Neutral(), "CSM_SELL", "CSM sell: close below Low BB, not also CSAK (G4)");
   ExpectCs(Bar(92, 93, 87, 88), Bar(92, 93, 88, 89), "CSM_SELL", "CSM sell: every bar outside BB counts (G9)");

   //--- §3.3 Touch (G10): wick reaches the nearest line of the zone, any close
   //    MA Low zone 96..97 (inner line 97), MA High zone 103..104 (inner line 103)
   Expect(Bar(99, 100, 96.5, 98), Neutral(), "TOUCH_LOW", "Touch low: wick inside the MA Low zone");
   Expect(Bar(99, 100, 97, 98), Neutral(), "TOUCH_LOW", "Touch low: wick == inner MA Low (<=)");
   Expect(Bar(99, 100, 97.5, 98), Neutral(), "NONE", "Touch low: wick stays above the zone");
   Expect(Bar(99, 100, 95, 98), Neutral(), "TOUCH_LOW", "Touch low: wick through the whole zone, close back above");
   Expect(Bar(99, 100, 95, 96), Neutral(), "TOUCH_LOW", "Touch low: close on the outer line still touches (any close)");
   Expect(Bar(99, 100, 94, 95.5), Neutral(), "CSAK_SELL|TOUCH_LOW", "Touch low: close below the zone still touches; here also a CSAK sell");
   Expect(Bar(99.5, 100, 96.5, 98), Neutral(), "TOUCH_LOW", "Touch low: bearish candle counts (G8)");

   Expect(Bar(101, 103.5, 100, 102), Neutral(), "TOUCH_HIGH", "Touch high: wick inside the MA High zone");
   Expect(Bar(101, 103, 100, 102), Neutral(), "TOUCH_HIGH", "Touch high: wick == inner MA High (>=)");
   Expect(Bar(101, 102.9, 100, 102), Neutral(), "NONE", "Touch high: wick stays below the zone");
   Expect(Bar(101, 105, 100, 104), Neutral(), "TOUCH_HIGH", "Touch high: close on the outer line still touches (any close)");

   //--- combinations ------------------------------------------------------
   Expect(Bar(100, 106, 95, 100), Neutral(), "TOUCH_LOW|TOUCH_HIGH", "Wide bar touching both zones");
   Expect(Bar(99, 106, 95, 105), Neutral(), "CSAK_BUY|TOUCH_LOW|TOUCH_HIGH", "CSAK buy that also wicked into the MA Low zone");
   Expect(Neutral(), Neutral(), "NONE", "Quiet bar between the zones");

   TestSummary("TestPatterns");
  }
//+------------------------------------------------------------------+
