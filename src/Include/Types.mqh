//+------------------------------------------------------------------+
//| Types.mqh — shared enums and structs of BBMA Oma Ally EA v1      |
//| spec: plan/architecture.md §2, 02-patterns/reentry.md §2          |
//+------------------------------------------------------------------+
#ifndef BBMA_V1_TYPES_MQH
#define BBMA_V1_TYPES_MQH

//--- trade direction; the numeric value is the sign used in price maths
enum ENUM_BBMA_DIR
  {
   BBMA_DIR_NONE =  0,
   BBMA_DIR_BUY  =  1,
   BBMA_DIR_SELL = -1
  };

string BBMADirToString(const ENUM_BBMA_DIR dir)
  {
   switch(dir)
     {
      case BBMA_DIR_BUY:  return("BUY");
      case BBMA_DIR_SELL: return("SELL");
      default:            return("NONE");
     }
  }

//--- one CLOSED bar plus its indicator values (spec: 01-glossary.md §1–2)
struct BarData
  {
   datetime          time;          // bar open time
   double            o, h, l, c;
   double            bbTop, bbMid, bbLow;
   double            ma5h, ma10h, ma5l, ma10l;
   double            ema50;
  };

//--- classification of one bar (spec: 01-glossary.md §3)
struct BarClass
  {
   datetime          time;          // bar open time
   bool              csakBuy, csakSell;
   bool              csmBuy, csmSell;
   bool              touchLow, touchHigh;
  };

void BarClassReset(BarClass &bc, const datetime time)
  {
   bc.time    = time;
   bc.csakBuy = false; bc.csakSell = false;
   bc.csmBuy  = false; bc.csmSell  = false;
   bc.touchLow  = false; bc.touchHigh  = false;
  }

//--- events reported by the Reentry engine (spec: 02-patterns/reentry.md §3–5)
enum ENUM_BBMA_EVENT
  {
   BBMA_EV_CONTEXT_START,           // RE-CTX-1/2
   BBMA_EV_CONTEXT_END,             // RE-CTX-3
   BBMA_EV_REENTRY,                 // RE-SIG-1/2
   BBMA_EV_REENTRY_IGNORED_MAX,     // RE-SIG-1.5
   BBMA_EV_REENTRY_IGNORED_POSITION,// RE-SIG-1.6
   BBMA_EV_PENDING_REPLACED,        // RE-SIG-3
   BBMA_EV_PENDING_CANCELLED,       // RE-CONF-2
   BBMA_EV_CONFIRMED,               // RE-CONF-1
   BBMA_EV_ENTRY_OPENED             // RE-ENT-2
  };

string BBMAEventToString(const ENUM_BBMA_EVENT ev)
  {
   switch(ev)
     {
      case BBMA_EV_CONTEXT_START:            return("CONTEXT_START");
      case BBMA_EV_CONTEXT_END:              return("CONTEXT_END");
      case BBMA_EV_REENTRY:                  return("REENTRY");
      case BBMA_EV_REENTRY_IGNORED_MAX:      return("REENTRY_IGNORED_MAX");
      case BBMA_EV_REENTRY_IGNORED_POSITION: return("REENTRY_IGNORED_POSITION");
      case BBMA_EV_PENDING_REPLACED:         return("PENDING_REPLACED");
      case BBMA_EV_PENDING_CANCELLED:        return("PENDING_CANCELLED");
      case BBMA_EV_CONFIRMED:                return("CONFIRMED");
      case BBMA_EV_ENTRY_OPENED:             return("ENTRY_OPENED");
      default:                               return("UNKNOWN");
     }
  }

struct EngineEvent
  {
   ENUM_BBMA_EVENT   type;
   ENUM_BBMA_DIR     dir;
   datetime          time;          // open time of the bar that caused the event
   string            reason;        // short free text for the log
  };

//--- growable list of engine events for one processed bar
struct EngineEventList
  {
   EngineEvent       items[];

   int               Count(void) const { return(ArraySize(items)); }
   void              Clear(void)       { ArrayResize(items, 0); }
   void              Add(const ENUM_BBMA_EVENT type, const ENUM_BBMA_DIR dir,
                         const datetime time, const string reason = "")
     {
      int n = ArraySize(items);
      ArrayResize(items, n + 1);
      items[n].type   = type;
      items[n].dir    = dir;
      items[n].time   = time;
      items[n].reason = reason;
     }
  };

//--- produced when a pending Reentry is confirmed on M5 (spec: RE-CONF-1, RE-ENT-1)
struct EntryIntent
  {
   ENUM_BBMA_DIR     dir;
   datetime          ctxStart;      // M15 context bar open time
   datetime          reentryTime;   // M15 Reentry bar open time (the trade's identity)
   datetime          confirmTime;   // M5 confirming bar open time
  };

//--- Reentry engine state (spec: 02-patterns/reentry.md §2)
struct EngineState
  {
   ENUM_BBMA_DIR     ctxDir;
   datetime          ctxStart;      // open time of the M15 bar that started the context
   int               entryCount;    // positions successfully opened in this context
   bool              hasPending;
   datetime          reentryTime;   // open time of the pending M15 Reentry bar
   datetime          pendingTime;   // close time of that bar = reentryTime + 15 min
   bool              positionOpen;  // RE-SIG-1.6
  };

void EngineStateReset(EngineState &s)
  {
   s.ctxDir       = BBMA_DIR_NONE;
   s.ctxStart     = 0;
   s.entryCount   = 0;
   s.hasPending   = false;
   s.reentryTime  = 0;
   s.pendingTime  = 0;
   s.positionOpen = false;
  }

#endif
//+------------------------------------------------------------------+
