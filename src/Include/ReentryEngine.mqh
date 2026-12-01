//+------------------------------------------------------------------+
//| ReentryEngine.mqh — pure Reentry state machine                   |
//| spec: 02-patterns/reentry.md v0.3.0 §2–5                          |
//| Pure: bar classifications in, events / entry intents out. Knows   |
//| nothing about prices, news, orders, or positions except what the  |
//| caller reports (OnEntryOpened, SetPositionOpen). Constitution P5. |
//+------------------------------------------------------------------+
#ifndef BBMA_V1_REENTRYENGINE_MQH
#define BBMA_V1_REENTRYENGINE_MQH

#include "Constants.mqh"
#include "Types.mqh"

class CReentryEngine
  {
private:
   EngineState       m_s;
   int               m_maxReentry;  // InpMaxReentry, 0 = unlimited (RE-D7)

   void              StartContext(const ENUM_BBMA_DIR dir, const datetime barTime,
                                  EngineEventList &out)
     {
      if(m_s.hasPending)                              // spec: RE-CTX-1 cancels any pending Reentry
         out.Add(BBMA_EV_PENDING_CANCELLED, m_s.ctxDir, barTime, "context change");
      if(m_s.ctxDir != BBMA_DIR_NONE && m_s.ctxDir != dir)
         out.Add(BBMA_EV_CONTEXT_END, m_s.ctxDir, barTime, "opposite CSAK/CSM");   // spec: RE-CTX-3
      string reason = (m_s.ctxDir == dir ? "restart, entry count reset" : "new");   // spec: RE-CTX-2
      m_s.ctxDir      = dir;
      m_s.ctxStart    = barTime;
      m_s.entryCount  = 0;
      m_s.hasPending  = false;
      m_s.reentryTime = 0;
      m_s.pendingTime = 0;
      out.Add(BBMA_EV_CONTEXT_START, dir, barTime, reason);
     }

public:
                     CReentryEngine(void) { Init(0); }

   void              Init(const int maxReentry)
     {
      EngineStateReset(m_s);
      m_maxReentry = maxReentry;
     }

   EngineState       GetState(void) const { return(m_s); }

   //--- one CLOSED M15 bar (spec: RE-CTX-*, RE-SIG-*)
   void              OnM15Bar(const BarClass &bc, EngineEventList &out)
     {
      //--- spec: RE-CTX-1..3 a CSAK or CSM sets / restarts / flips the context
      bool buySig  = bc.csakBuy || bc.csmBuy;
      bool sellSig = bc.csakSell || bc.csmSell;
      if(buySig)  { StartContext(BBMA_DIR_BUY, bc.time, out);  return; }   // spec: RE-SIG-1.4
      if(sellSig) { StartContext(BBMA_DIR_SELL, bc.time, out); return; }

      //--- spec: RE-SIG-1 Reentry = touch of the MA5/10 zone on the context side, after the context bar
      if(m_s.ctxDir == BBMA_DIR_NONE || bc.time <= m_s.ctxStart)
         return;
      bool touch = (m_s.ctxDir == BBMA_DIR_BUY ? bc.touchLow : bc.touchHigh);
      if(!touch)
         return;
      if(m_maxReentry > 0 && m_s.entryCount >= m_maxReentry)                  // spec: RE-SIG-1.5
        {
         out.Add(BBMA_EV_REENTRY_IGNORED_MAX, m_s.ctxDir, bc.time,
                 StringFormat("%d of %d entries used", m_s.entryCount, m_maxReentry));
         return;
        }
      if(m_s.positionOpen)                                                     // spec: RE-SIG-1.6
        {
         out.Add(BBMA_EV_REENTRY_IGNORED_POSITION, m_s.ctxDir, bc.time, "position open");
         return;
        }
      if(m_s.hasPending)                                                       // spec: RE-SIG-3
         out.Add(BBMA_EV_PENDING_REPLACED, m_s.ctxDir, bc.time, "newer Reentry");
      m_s.hasPending  = true;                                                  // spec: RE-SIG-2
      m_s.reentryTime = bc.time;
      m_s.pendingTime = bc.time + PeriodSeconds(BBMA_HTF);
      out.Add(BBMA_EV_REENTRY, m_s.ctxDir, bc.time, "");
     }

   //--- one CLOSED M5 bar; true + intent when the pending Reentry is confirmed (spec: RE-CONF-1)
   //    The pending Reentry stays until OnEntryOpened (spec: RE-ENT-2, RE-ENT-3).
   bool              OnM5Bar(const BarClass &bc, EngineEventList &out, EntryIntent &intent)
     {
      if(!m_s.hasPending || bc.time < m_s.pendingTime)                         // spec: §5 opens at/after pending_time
         return(false);
      bool confirm = (m_s.ctxDir == BBMA_DIR_BUY ? bc.csakBuy : bc.csakSell);  // CSM does not confirm
      if(!confirm)
         return(false);                                                        // spec: RE-CONF-2 no M5 cancellation
      intent.dir         = m_s.ctxDir;
      intent.ctxStart    = m_s.ctxStart;
      intent.reentryTime = m_s.reentryTime;
      intent.confirmTime = bc.time;
      out.Add(BBMA_EV_CONFIRMED, m_s.ctxDir, bc.time, "");
      return(true);
     }

   //--- the caller opened a position for the current pending Reentry (spec: RE-ENT-2, RE-D7)
   void              OnEntryOpened(const datetime time, EngineEventList &out)
     {
      m_s.entryCount++;
      m_s.hasPending   = false;
      m_s.positionOpen = true;
      out.Add(BBMA_EV_ENTRY_OPENED, m_s.ctxDir, time,
              StringFormat("entry %d in context", m_s.entryCount));
     }

   //--- the caller reports whether this EA has an open position (spec: RE-SIG-1.6, RE-TM-4)
   void              SetPositionOpen(const bool open) { m_s.positionOpen = open; }
  };

#endif
//+------------------------------------------------------------------+
