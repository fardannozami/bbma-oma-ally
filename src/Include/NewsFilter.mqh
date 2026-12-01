//+------------------------------------------------------------------+
//| NewsFilter.mqh — high-impact news windows                        |
//| spec: 03-news-filter.md (NEWS-EVT-*, NEWS-WIN-1, NEWS-SRC-*,      |
//|       NEWS-CSV-*)                                                 |
//| Events are kept as a sorted list of server times. IsBlocked() is  |
//| a binary search, so it is cheap enough to call on every check.    |
//+------------------------------------------------------------------+
#ifndef BBMA_V1_NEWSFILTER_MQH
#define BBMA_V1_NEWSFILTER_MQH

#include "Constants.mqh"

#define BBMA_NEWS_CSV_HEADER "time_server,currency,importance,event"

class CNewsFilter
  {
private:
   datetime          m_time[];      // sorted ascending
   string            m_name[];
   bool              m_loaded;
   string            m_error;

   void              Clear(void) { ArrayResize(m_time, 0); ArrayResize(m_name, 0); m_loaded = false; }

   void              Add(const datetime t, const string name)
     {
      int n = ArraySize(m_time);
      ArrayResize(m_time, n + 1);
      ArrayResize(m_name, n + 1);
      m_time[n] = t;
      m_name[n] = name;
     }

   //--- insertion sort keeps names next to their times; lists are a few hundred rows
   void              Sort(void)
     {
      int n = ArraySize(m_time);
      for(int i = 1; i < n; i++)
        {
         datetime t = m_time[i];
         string   s = m_name[i];
         int j = i - 1;
         while(j >= 0 && m_time[j] > t)
           {
            m_time[j + 1] = m_time[j];
            m_name[j + 1] = m_name[j];
            j--;
           }
         m_time[j + 1] = t;
         m_name[j + 1] = s;
        }
     }

   bool              Fail(const string why) { Clear(); m_error = why; return(false); }

public:
                     CNewsFilter(void) : m_loaded(false), m_error("") {}

   bool              IsLoaded(void) const { return(m_loaded); }
   string            Error(void) const    { return(m_error); }
   int               Count(void) const    { return(ArraySize(m_time)); }
   datetime          FirstEvent(void) const { return(Count() > 0 ? m_time[0] : 0); }
   datetime          LastEvent(void) const  { return(Count() > 0 ? m_time[Count() - 1] : 0); }

   //--- "2026-01-09 15:30" or "2026.01.09 15:30" -> datetime, 0 if invalid
   static datetime   ParseTime(const string text)
     {
      string t = text;
      StringTrimLeft(t); StringTrimRight(t);
      StringReplace(t, "-", ".");
      if(StringLen(t) != 16 || StringGetCharacter(t, 4) != '.' || StringGetCharacter(t, 7) != '.' ||
         StringGetCharacter(t, 10) != ' ' || StringGetCharacter(t, 13) != ':')
         return(0);
      return(StringToTime(t));
     }

   //--- spec: NEWS-CSV-1..2; strict: one bad row fails the whole load (NEWS-SRC-2)
   bool              LoadCsv(const string fileName, const string currency, const bool common = true)
     {
      Clear();
      int h = FileOpen(fileName, FILE_READ | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | (common ? FILE_COMMON : 0));
      if(h == INVALID_HANDLE)
         return(Fail(StringFormat("cannot open %s (error %d)", fileName, GetLastError())));
      int line = 0;
      while(!FileIsEnding(h))
        {
         string row = FileReadString(h);
         line++;
         StringTrimRight(row);
         if(line == 1)
           {
            if(row != BBMA_NEWS_CSV_HEADER)
              { FileClose(h); return(Fail(StringFormat("%s line 1: unexpected header", fileName))); }
            continue;
           }
         if(row == "")
            continue;
         string col[];
         if(StringSplit(row, ',', col) < 4)
           { FileClose(h); return(Fail(StringFormat("%s line %d: fewer than 4 columns", fileName, line))); }
         datetime t = ParseTime(col[0]);
         if(t == 0)
           { FileClose(h); return(Fail(StringFormat("%s line %d: bad time '%s'", fileName, line, col[0]))); }
         if(col[1] != currency || col[2] != "HIGH")    // spec: NEWS-EVT-1, only HIGH rows of the currency
            continue;
         Add(t, col[3]);
        }
      FileClose(h);
      Sort();
      m_loaded = true;
      m_error  = "";
      return(true);
     }

   //--- spec: NEWS-SRC-1 live source; NEWS-EVT-1/2 HIGH, currency, exact time only
   bool              LoadCalendar(const datetime from, const datetime to, const string currency)
     {
      Clear();
      MqlCalendarValue values[];
      ResetLastError();
      if(CalendarValueHistory(values, from, to, NULL, currency) < 0)
         return(Fail(StringFormat("calendar error %d", GetLastError())));
      for(int i = 0; i < ArraySize(values); i++)
        {
         MqlCalendarEvent ev;
         if(!CalendarEventById(values[i].event_id, ev))
            continue;
         if(ev.importance != CALENDAR_IMPORTANCE_HIGH || ev.time_mode != CALENDAR_TIMEMODE_DATETIME)
            continue;
         Add(values[i].time, ev.name);
        }
      Sort();
      m_loaded = true;
      m_error  = "";
      return(true);
     }

   //--- spec: NEWS-WIN-1 blocked when an event lies in [t - minutes, t + minutes], inclusive
   bool              IsBlocked(const datetime t, const int minutes, string &eventName) const
     {
      eventName = "";
      int n = ArraySize(m_time);
      if(n == 0)
         return(false);
      datetime lo = t - minutes * 60, hi = t + minutes * 60;
      int a = 0, b = n;                               // first event >= lo
      while(a < b)
        {
         int mid = (a + b) / 2;
         if(m_time[mid] < lo) a = mid + 1; else b = mid;
        }
      if(a < n && m_time[a] <= hi)
        {
         eventName = m_name[a];
         return(true);
        }
      return(false);
     }

   //--- for the export script: write the loaded events in the CSV format of NEWS-CSV-2
   bool              SaveCsv(const string fileName, const string currency, const bool common = true) const
     {
      int h = FileOpen(fileName, FILE_WRITE | FILE_TXT | FILE_ANSI | (common ? FILE_COMMON : 0));
      if(h == INVALID_HANDLE)
         return(false);
      FileWriteString(h, BBMA_NEWS_CSV_HEADER + "\r\n");
      for(int i = 0; i < ArraySize(m_time); i++)
        {
         string name = m_name[i];
         StringReplace(name, ",", ";");
         string t = TimeToString(m_time[i], TIME_DATE | TIME_MINUTES);
         StringReplace(t, ".", "-");
         FileWriteString(h, StringFormat("%s,%s,HIGH,%s\r\n", t, currency, name));
        }
      FileClose(h);
      return(true);
     }
  };

#endif
//+------------------------------------------------------------------+
