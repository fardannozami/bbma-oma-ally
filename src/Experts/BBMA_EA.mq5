//+------------------------------------------------------------------+
//| BBMA_EA.mq5 — BBMA Oma Ally EA v1 (Reentry M15 -> M5)            |
//| Spec: specs/00-constitution.md, specs/02-patterns/reentry.md     |
//+------------------------------------------------------------------+
#property copyright "BBMA Oma Ally EA"
#property version   "1.00"

#include <BBMA_v1/Constants.mqh>
#include <BBMA_v1/Types.mqh>
#include <BBMA_v1/Logger.mqh>
#include <BBMA_v1/BarMerge.mqh>
#include <BBMA_v1/NewsFilter.mqh>

int OnInit()
  {
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
  }

void OnTick()
  {
  }
//+------------------------------------------------------------------+
