//+------------------------------------------------------------------+
//| Logger.mqh — CSV signal/decision log of BBMA Oma Ally EA v1      |
//| spec: Constitution P7, plan/architecture.md §8                    |
//| One row per event. The file lives in Common\Files so live runs    |
//| and Strategy Tester agents write to a known place.                |
//+------------------------------------------------------------------+
#ifndef BBMA_V1_LOGGER_MQH
#define BBMA_V1_LOGGER_MQH

#include "Types.mqh"

#define BBMA_LOG_HEADER "time,tf,event,dir,reentry_time,ctx_start,entry_count," \
                        "o,h,l,c,bb_top,bb_mid,bb_low,ma5h,ma10h,ma5l,ma10l,ema50," \
                        "decision,reason,ticket,lot,sl,tp"

//--- one log row; fields left at their Reset() value are written empty
struct LogRow
  {
   datetime          time;          // time the event refers to (bar open time or tick time)
   string            tf;            // "M15", "M5" or "" for non-bar events
   string            event;
   ENUM_BBMA_DIR     dir;
   datetime          reentryTime;
   datetime          ctxStart;
   int               entryCount;    // -1 = not set
   bool              hasBar;        // write the BarData columns
   BarData           bar;
   string            decision;
   string            reason;
   ulong             ticket;
   double            lot, sl, tp;   // 0 = not set
  };

void LogRowReset(LogRow &r)
  {
   r.time        = 0;
   r.tf          = "";
   r.event       = "";
   r.dir         = BBMA_DIR_NONE;
   r.reentryTime = 0;
   r.ctxStart    = 0;
   r.entryCount  = -1;
   r.hasBar      = false;
   ZeroMemory(r.bar);
   r.decision    = "";
   r.reason      = "";
   r.ticket      = 0;
   r.lot         = 0.0;
   r.sl          = 0.0;
   r.tp          = 0.0;
  }

class CBBMALogger
  {
private:
   int               m_handle;
   int               m_digits;      // price digits for the price columns

   string            Time(const datetime t) const
     { return(t == 0 ? "" : TimeToString(t, TIME_DATE | TIME_SECONDS)); }
   string            Price(const double v) const
     { return(v == 0.0 ? "" : DoubleToString(v, m_digits)); }
   //--- commas or line breaks in free text would break the CSV columns
   string            Text(const string s) const
     {
      string t = s;
      StringReplace(t, ",", ";");
      StringReplace(t, "\r", " ");
      StringReplace(t, "\n", " ");
      return(t);
     }

public:
                     CBBMALogger(void) : m_handle(INVALID_HANDLE), m_digits(2) {}
                    ~CBBMALogger(void) { Close(); }

   //--- opens (or creates) the file and appends; writes the header to an empty file
   bool              Open(const string fileName, const int digits)
     {
      Close();
      m_digits = digits;
      m_handle = FileOpen(fileName, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI |
                          FILE_SHARE_READ | FILE_COMMON);
      if(m_handle == INVALID_HANDLE)
        {
         PrintFormat("BBMA logger: cannot open %s (error %d)", fileName, GetLastError());
         return(false);
        }
      if(FileSize(m_handle) == 0)
         FileWriteString(m_handle, BBMA_LOG_HEADER + "\r\n");
      FileSeek(m_handle, 0, SEEK_END);
      return(true);
     }

   void              Close(void)
     {
      if(m_handle != INVALID_HANDLE)
        {
         FileClose(m_handle);
         m_handle = INVALID_HANDLE;
        }
     }

   bool              IsOpen(void) const { return(m_handle != INVALID_HANDLE); }

   bool              Write(const LogRow &r)
     {
      if(m_handle == INVALID_HANDLE)
         return(false);
      string line = Time(r.time) + "," + r.tf + "," + Text(r.event) + "," +
                    (r.dir == BBMA_DIR_NONE ? "" : BBMADirToString(r.dir)) + "," +
                    Time(r.reentryTime) + "," + Time(r.ctxStart) + "," +
                    (r.entryCount < 0 ? "" : IntegerToString(r.entryCount)) + ",";
      if(r.hasBar)
         line += Price(r.bar.o) + "," + Price(r.bar.h) + "," + Price(r.bar.l) + "," +
                 Price(r.bar.c) + "," + Price(r.bar.bbTop) + "," + Price(r.bar.bbMid) + "," +
                 Price(r.bar.bbLow) + "," + Price(r.bar.ma5h) + "," + Price(r.bar.ma10h) + "," +
                 Price(r.bar.ma5l) + "," + Price(r.bar.ma10l) + "," + Price(r.bar.ema50) + ",";
      else
         line += ",,,,,,,,,,,,";
      line += Text(r.decision) + "," + Text(r.reason) + "," +
              (r.ticket == 0 ? "" : IntegerToString((long)r.ticket)) + "," +
              (r.lot == 0.0 ? "" : DoubleToString(r.lot, 2)) + "," +
              Price(r.sl) + "," + Price(r.tp);
      FileWriteString(m_handle, line + "\r\n");
      FileFlush(m_handle);
      return(true);
     }
  };

#endif
//+------------------------------------------------------------------+
