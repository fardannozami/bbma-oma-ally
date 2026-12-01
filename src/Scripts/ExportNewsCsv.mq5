//+------------------------------------------------------------------+
//| ExportNewsCsv.mq5 — task T5.1                                    |
//| spec: 03-news-filter.md NEWS-CSV-3/4                              |
//| Reads USD HIGH-importance events with an exact time from the      |
//| MQL5 Economic Calendar (server time) and writes                   |
//| Common\Files\BBMA_news.csv for the Strategy Tester.                |
//| Run on a LIVE terminal of the broker used for backtesting.        |
//+------------------------------------------------------------------+
#property script_show_inputs
#property version   "1.00"

#include <BBMA_v1/NewsFilter.mqh>

input datetime InpFrom = D'2026.01.01 00:00'; // From (server time)
input datetime InpTo   = D'2027.01.01 00:00'; // To (server time)

void OnStart()
  {
   CNewsFilter news;
   //--- the calendar database may still be syncing right after start-up
   for(int attempt = 0; attempt < 30 && !IsStopped(); attempt++)
     {
      if(news.LoadCalendar(InpFrom, InpTo, BBMA_NEWS_CURRENCY) && news.Count() > 0)
         break;
      Sleep(1000);
     }
   if(news.Count() == 0)
     { PrintFormat("ExportNewsCsv: no events loaded (%s)", news.Error()); return; }
   if(!news.SaveCsv(BBMA_NEWS_FILE, BBMA_NEWS_CURRENCY))
     { PrintFormat("ExportNewsCsv: cannot write %s (error %d)", BBMA_NEWS_FILE, GetLastError()); return; }
   PrintFormat("ExportNewsCsv: %d %s HIGH events, %s .. %s -> Common\\Files\\%s",
               news.Count(), BBMA_NEWS_CURRENCY, TimeToString(news.FirstEvent()),
               TimeToString(news.LastEvent()), BBMA_NEWS_FILE);

   //--- read the file back through the same loader the EA uses
   CNewsFilter check;
   bool ok = check.LoadCsv(BBMA_NEWS_FILE, BBMA_NEWS_CURRENCY);   // load before formatting the message
   PrintFormat("ExportNewsCsv: reload %s, %d events", ok ? "OK" : "FAILED: " + check.Error(), check.Count());
  }
//+------------------------------------------------------------------+
