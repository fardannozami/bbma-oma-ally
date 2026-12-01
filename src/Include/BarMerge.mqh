//+------------------------------------------------------------------+
//| BarMerge.mqh — feeds M15 + M5 classifications to the engine in   |
//| close-time order. Shared by EA, indicator, and recovery replay.   |
//| spec: plan/architecture.md §3, RE-ORD-1, RE-ENT-4                 |
//+------------------------------------------------------------------+
#ifndef BBMA_V1_BARMERGE_MQH
#define BBMA_V1_BARMERGE_MQH

#include "Constants.mqh"
#include "Types.mqh"
#include "ReentryEngine.mqh"

//--- what the caller does with engine output; EA, indicator, replay and tests implement it
class CMergeSink
  {
public:
   //--- before each bar: update the engine's view of the position (SetPositionOpen)
   virtual void      BeforeBar(CReentryEngine &engine, const datetime closeTime) {}
   //--- a confirmed Reentry; return true only if a position was actually opened.
   //    isLatest = the confirming bar is the most recent closed M5 bar (RE-ENT-4)
   virtual bool      OnIntent(const EntryIntent &intent, const datetime closeTime,
                              const bool isLatest) { return(false); }
   virtual void      OnEvents(const EngineEventList &events, const ENUM_TIMEFRAMES tf) {}
  };

//--- process m15[] and m5[] (each sorted oldest first) in close-time order.
//    Same close time: M15 first (spec: RE-ORD-1).
void MergeRun(CReentryEngine &engine, const BarClass &m15[], const BarClass &m5[],
              CMergeSink &sink)
  {
   int n15 = ArraySize(m15), n5 = ArraySize(m5);
   int len15 = PeriodSeconds(BBMA_HTF), len5 = PeriodSeconds(BBMA_LTF);
   int i = 0, j = 0;
   EngineEventList events;
   while(i < n15 || j < n5)
     {
      datetime close15 = (i < n15 ? m15[i].time + len15 : 0);
      datetime close5  = (j < n5  ? m5[j].time + len5   : 0);
      bool takeM15 = (j >= n5) || (i < n15 && close15 <= close5);
      events.Clear();
      if(takeM15)
        {
         sink.BeforeBar(engine, close15);
         engine.OnM15Bar(m15[i], events);
         sink.OnEvents(events, BBMA_HTF);
         i++;
        }
      else
        {
         sink.BeforeBar(engine, close5);
         EntryIntent intent;
         ZeroMemory(intent);
         if(engine.OnM5Bar(m5[j], events, intent))
           {
            //--- the confirmation event is reported before the order result
            sink.OnEvents(events, BBMA_LTF);
            events.Clear();
            if(sink.OnIntent(intent, close5, j == n5 - 1))
               engine.OnEntryOpened(close5, events);
           }
         sink.OnEvents(events, BBMA_LTF);
         j++;
        }
     }
  }

#endif
//+------------------------------------------------------------------+
