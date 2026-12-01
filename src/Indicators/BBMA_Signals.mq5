//+------------------------------------------------------------------+
//| BBMA_Signals.mq5 — visual check of the v1 Reentry logic          |
//| spec: Constitution T1, plan/architecture.md §9                    |
//| Attach to an XAUUSD M5 chart. Draws the M5 BB / MA5-10 / EMA50    |
//| lines and replays the last InpDays through the SAME Patterns,     |
//| ReentryEngine and MergeRun code as the EA:                         |
//|   CTX   M15 context start (CSAK / CSM), at the M15 close           |
//|   RE    M15 Reentry touch                                          |
//|   x     pending Reentry / context cancelled                        |
//|   arrow entry on the M5 bar after the M5 CSAK, with SL / TP lines  |
//| Positions are SIMULATED from M5 candles (entry = next bar open,    |
//| SL first if SL and TP are hit in the same bar, spread ignored),    |
//| so R3 / RE-SIG-1.6 / InpMaxReentry behave as in the EA.            |
//+------------------------------------------------------------------+
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 8
#property indicator_plots   8

#property indicator_label1 "BB Top"
#property indicator_type1  DRAW_LINE
#property indicator_color1 clrLimeGreen
#property indicator_label2 "BB Mid"
#property indicator_type2  DRAW_LINE
#property indicator_color2 clrLimeGreen
#property indicator_style2 STYLE_DOT
#property indicator_label3 "BB Low"
#property indicator_type3  DRAW_LINE
#property indicator_color3 clrLimeGreen
#property indicator_label4 "MA5 High"
#property indicator_type4  DRAW_LINE
#property indicator_color4 clrRed
#property indicator_label5 "MA10 High"
#property indicator_type5  DRAW_LINE
#property indicator_color5 clrOrangeRed
#property indicator_width5 2
#property indicator_label6 "MA5 Low"
#property indicator_type6  DRAW_LINE
#property indicator_color6 clrDodgerBlue
#property indicator_label7 "MA10 Low"
#property indicator_type7  DRAW_LINE
#property indicator_color7 clrRoyalBlue
#property indicator_width7 2
#property indicator_label8 "EMA 50"
#property indicator_type8  DRAW_LINE
#property indicator_color8 clrAqua
#property indicator_width8 2

#include <BBMA_v1/IndicatorSet.mqh>
#include <BBMA_v1/Patterns.mqh>
#include <BBMA_v1/BarMerge.mqh>

input int    InpDays       = 14;   // Days to replay
input int    InpMaxReentry = 0;    // Max opened positions per M15 context, 0 = unlimited (EA input)
input int    InpSLPips     = 100;  // Simulated SL in pips (EA input)
input int    InpTPPips     = 200;  // Simulated TP in pips (EA input)

#define PFX "BBMA_v1_sig_"

double BufBBT[], BufBBM[], BufBBL[], BufM5H[], BufM10H[], BufM5L[], BufM10L[], BufEMA[];

CIndicatorSet g_ind15, g_ind5;
datetime      g_lastBar = 0;
bool          g_dirty   = true;

//+------------------------------------------------------------------+
//| chart objects                                                    |
//+------------------------------------------------------------------+
void Text(const string name, const datetime t, const double price, const string text,
          const color clr, const ENUM_ANCHOR_POINT anchor, const int size = 8)
  {
   ObjectCreate(0, name, OBJ_TEXT, 0, t, price);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, "Arial Bold");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
  }

void Level(const string name, const datetime t1, const datetime t2, const double price, const color clr)
  {
   ObjectCreate(0, name, OBJ_TREND, 0, t1, price, t2, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_DASH);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
  }

void Arrow(const string name, const datetime t, const double price, const bool buy)
  {
   ObjectCreate(0, name, buy ? OBJ_ARROW_BUY : OBJ_ARROW_SELL, 0, t, price);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, 2);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
  }

//+------------------------------------------------------------------+
//| sink: draws engine events and simulates positions                |
//+------------------------------------------------------------------+
class CDrawSink : public CMergeSink
  {
public:
   BarData           m15[];         // closed M15 bars (same order as the classifications)
   BarData           m5[];          // closed M5 bars
   datetime          openUntil;     // close time of the bar where the simulated position exits
   int               trades, tps, sls, stillOpen;
   int               seq;

                     CDrawSink(void) : openUntil(0), trades(0), tps(0), sls(0), stillOpen(0), seq(0) {}

   int               FindM5(const datetime t) const
     {
      int lo = 0, hi = ArraySize(m5) - 1;
      while(lo <= hi)
        {
         int mid = (lo + hi) / 2;
         if(m5[mid].time == t) return(mid);
         if(m5[mid].time < t) lo = mid + 1; else hi = mid - 1;
        }
      return(-1);
     }

   int               FindM15(const datetime t) const
     {
      for(int i = ArraySize(m15) - 1; i >= 0; i--)
         if(m15[i].time == t) return(i);
      return(-1);
     }

   virtual void      BeforeBar(CReentryEngine &engine, const datetime closeTime)
     { engine.SetPositionOpen(closeTime < openUntil); }

   virtual bool      OnIntent(const EntryIntent &intent, const datetime closeTime, const bool isLatest)
     {
      if(closeTime < openUntil)
         return(false);                                // R3: one position at a time
      bool buy = (intent.dir == BBMA_DIR_BUY);
      int j = FindM5(closeTime);                       // the bar that opens at the confirming bar's close
      double entry = (j >= 0 ? m5[j].o : iOpen(_Symbol, BBMA_LTF, 0));
      double slDist = InpSLPips * BBMA_PIP_SIZE, tpDist = InpTPPips * BBMA_PIP_SIZE;
      double sl = buy ? entry - slDist : entry + slDist;
      double tp = buy ? entry + tpDist : entry - tpDist;
      trades++;
      string id = PFX + "t" + IntegerToString(++seq);
      Arrow(id + "a", closeTime, entry, buy);

      //--- walk forward until SL or TP; SL first when both are inside one bar
      datetime exitClose = D'3000.01.01';
      string result = "open";
      for(int k = MathMax(j, 0); j >= 0 && k < ArraySize(m5); k++)
        {
         bool hitSL = buy ? (m5[k].l <= sl) : (m5[k].h >= sl);
         bool hitTP = buy ? (m5[k].h >= tp) : (m5[k].l <= tp);
         if(hitSL || hitTP)
           {
            exitClose = m5[k].time + PeriodSeconds(BBMA_LTF);
            result = hitSL ? "SL" : "TP";
            break;
           }
        }
      datetime lineEnd = (result == "open" ? TimeCurrent() : exitClose);
      Level(id + "sl", closeTime, lineEnd, sl, clrRed);
      Level(id + "tp", closeTime, lineEnd, tp, clrLime);
      if(result != "open")
         Text(id + "r", exitClose, result == "SL" ? sl : tp, result,
              result == "SL" ? clrRed : clrLime, ANCHOR_LEFT, 9);
      if(result == "TP") tps++; else if(result == "SL") sls++; else stillOpen++;
      openUntil = exitClose;
      return(true);
     }

   virtual void      OnEvents(const EngineEventList &events, const ENUM_TIMEFRAMES tf)
     {
      for(int i = 0; i < events.Count(); i++)
        {
         EngineEvent ev = events.items[i];
         bool buy = (ev.dir == BBMA_DIR_BUY);
         color clr = buy ? clrAqua : clrYellow;
         string id = PFX + "e" + IntegerToString(++seq);
         //--- M15 events are drawn on the last M5 bar of that M15 bar (when they become known)
         datetime at = (tf == BBMA_HTF ? ev.time + PeriodSeconds(BBMA_HTF) - PeriodSeconds(BBMA_LTF) : ev.time);
         int k15 = (tf == BBMA_HTF ? FindM15(ev.time) : -1);
         double hi = (k15 >= 0 ? m15[k15].h : 0), lo = (k15 >= 0 ? m15[k15].l : 0);
         switch(ev.type)
           {
            case BBMA_EV_CONTEXT_START:
               if(k15 >= 0)
                  Text(id, at, buy ? lo : hi, (buy ? "CTX BUY" : "CTX SELL"), clr,
                       buy ? ANCHOR_UPPER : ANCHOR_LOWER, 9);
               break;
            case BBMA_EV_REENTRY:
               if(k15 >= 0)
                  Text(id, at, buy ? lo : hi, "RE", clr, buy ? ANCHOR_UPPER : ANCHOR_LOWER);
               break;
            case BBMA_EV_PENDING_CANCELLED:
            case BBMA_EV_CONTEXT_END:
               if(k15 >= 0)
                  Text(id, at, buy ? hi : lo, "x", clrSilver, buy ? ANCHOR_LOWER : ANCHOR_UPPER);
               break;
            case BBMA_EV_REENTRY_IGNORED_MAX:
            case BBMA_EV_REENTRY_IGNORED_POSITION:
               if(k15 >= 0)
                  Text(id, at, buy ? lo : hi, ev.type == BBMA_EV_REENTRY_IGNORED_MAX ? "max" : "pos",
                       clrGray, buy ? ANCHOR_UPPER : ANCHOR_LOWER, 7);
               break;
            default:
               break;
           }
        }
     }
  };

//+------------------------------------------------------------------+
//| replay the window and redraw all signal objects                  |
//+------------------------------------------------------------------+
bool ClassifyAll(const BarData &bars[], BarClass &out[])
  {
   int n = ArraySize(bars);
   if(n < 2) return(false);
   ArrayResize(out, n - 1);
   for(int i = 1; i < n; i++)                         // bars[0] only serves as `prev`
      out[i - 1] = Classify(bars[i], bars[i - 1]);
   return(true);
  }

bool Recompute(void)
  {
   datetime from = TimeCurrent() - InpDays * 86400;
   int n15 = iBarShift(_Symbol, BBMA_HTF, from, false);
   int n5  = iBarShift(_Symbol, BBMA_LTF, from, false);
   if(n15 < 2 || n5 < 2 || !g_ind15.IsReady(n15 + 60) || !g_ind5.IsReady(n5 + 60))
      return(false);

   CDrawSink sink;
   BarData raw15[], raw5[];
   if(!g_ind15.GetBars(1, n15 + 1, raw15) || !g_ind5.GetBars(1, n5 + 1, raw5))
      return(false);
   BarClass c15[], c5[];
   if(!ClassifyAll(raw15, c15) || !ClassifyAll(raw5, c5))
      return(false);
   ArrayCopy(sink.m15, raw15, 0, 1);                  // same indices as c15 / c5
   ArrayCopy(sink.m5,  raw5,  0, 1);

   ObjectsDeleteAll(0, PFX);
   CReentryEngine engine;
   engine.Init(InpMaxReentry);
   MergeRun(engine, c15, c5, sink);
   ChartRedraw();
   PrintFormat("BBMA_Signals: %d days, %d trades (TP %d, SL %d, open %d)",
               InpDays, sink.trades, sink.tps, sink.sls, sink.stillOpen);
   return(true);
  }

//+------------------------------------------------------------------+
int OnInit()
  {
   if(_Period != BBMA_LTF)
      Print("BBMA_Signals: built for an M5 chart; current chart is ", EnumToString(_Period));
   SetIndexBuffer(0, BufBBT,  INDICATOR_DATA);
   SetIndexBuffer(1, BufBBM,  INDICATOR_DATA);
   SetIndexBuffer(2, BufBBL,  INDICATOR_DATA);
   SetIndexBuffer(3, BufM5H,  INDICATOR_DATA);
   SetIndexBuffer(4, BufM10H, INDICATOR_DATA);
   SetIndexBuffer(5, BufM5L,  INDICATOR_DATA);
   SetIndexBuffer(6, BufM10L, INDICATOR_DATA);
   SetIndexBuffer(7, BufEMA,  INDICATOR_DATA);
   if(!g_ind15.Init(_Symbol, BBMA_HTF) || !g_ind5.Init(_Symbol, BBMA_LTF))
     { Print("BBMA_Signals: cannot create indicator handles"); return(INIT_FAILED); }
   IndicatorSetString(INDICATOR_SHORTNAME, "BBMA v1 Signals");
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   ObjectsDeleteAll(0, PFX);
  }

int OnCalculate(const int rates_total, const int prev_calculated, const datetime &time[],
                const double &open[], const double &high[], const double &low[], const double &close[],
                const long &tick_volume[], const long &volume[], const int &spread[])
  {
   //--- lines: the chart's own timeframe values (M5 on an M5 chart)
   if(_Period == BBMA_LTF)
     {
      int h0 = g_ind5.Handle(0);
      if(BarsCalculated(h0) < rates_total) return(prev_calculated);
      if(CopyBuffer(h0, 1, 0, rates_total, BufBBT) <= 0) return(prev_calculated);   // iBands 1 = upper
      if(CopyBuffer(h0, 0, 0, rates_total, BufBBM) <= 0) return(prev_calculated);   //         0 = mid
      if(CopyBuffer(h0, 2, 0, rates_total, BufBBL) <= 0) return(prev_calculated);   //         2 = lower
      if(CopyBuffer(g_ind5.Handle(1), 0, 0, rates_total, BufM5H)  <= 0) return(prev_calculated);
      if(CopyBuffer(g_ind5.Handle(2), 0, 0, rates_total, BufM10H) <= 0) return(prev_calculated);
      if(CopyBuffer(g_ind5.Handle(3), 0, 0, rates_total, BufM5L)  <= 0) return(prev_calculated);
      if(CopyBuffer(g_ind5.Handle(4), 0, 0, rates_total, BufM10L) <= 0) return(prev_calculated);
      if(CopyBuffer(g_ind5.Handle(5), 0, 0, rates_total, BufEMA)  <= 0) return(prev_calculated);
     }

   //--- signals: full replay once per new bar (cheap: a few thousand bars)
   ArraySetAsSeries(time, false);
   datetime last = time[rates_total - 1];
   if(last != g_lastBar) { g_lastBar = last; g_dirty = true; }
   if(g_dirty && Recompute())
      g_dirty = false;
   return(rates_total);
  }
//+------------------------------------------------------------------+
