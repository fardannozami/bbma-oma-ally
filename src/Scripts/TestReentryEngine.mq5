//+------------------------------------------------------------------+
//| TestReentryEngine.mq5 — tasks T3.2 + T3.3                         |
//| spec: 02-patterns/reentry.md v0.3.0 §7 (AC-01…AC-23), RE-ORD-1    |
//| Every AC is written once with direction placeholders and run for  |
//| BUY and SELL (AC-23 = the mirrors):                               |
//|   CSAK_D / CSM_D / TOUCH_D  -> in the context direction             |
//|   CSAK_O / CSM_O / TOUCH_O  -> in the opposite direction            |
//+------------------------------------------------------------------+
#property version   "1.00"

#include <BBMA_v1/BarMerge.mqh>
#include <BBMA_v1/TestUtil.mqh>

ENUM_BBMA_DIR g_dir;                        // direction of the run in progress
const datetime T0 = D'2026.01.05 10:00';    // first M15 bar of every scenario

datetime M15(const int k) { return(T0 + k * 900); }        // k-th M15 bar open time
datetime M5At(const int k15, const int k5) { return(M15(k15) + k5 * 300); }

ENUM_BBMA_DIR Opp(const ENUM_BBMA_DIR d) { return(d == BBMA_DIR_BUY ? BBMA_DIR_SELL : BBMA_DIR_BUY); }

//--- "CSAK_D|TOUCH_O" -> BarClass for the current run direction
BarClass Mk(const datetime t, const string spec)
  {
   BarClass bc;
   BarClassReset(bc, t);
   string parts[];
   int n = StringSplit(spec, '|', parts);
   for(int i = 0; i < n; i++)
     {
      string p = parts[i];
      if(p == "") continue;
      ENUM_BBMA_DIR d = (StringSubstr(p, StringLen(p) - 1) == "D" ? g_dir : Opp(g_dir));
      string kind = StringSubstr(p, 0, StringLen(p) - 2);
      bool buy = (d == BBMA_DIR_BUY);
      if(kind == "CSAK") { if(buy) bc.csakBuy = true; else bc.csakSell = true; }
      if(kind == "CSM")  { if(buy) bc.csmBuy  = true; else bc.csmSell  = true; }
      if(kind == "TOUCH"){ if(buy) bc.touchLow  = true; else bc.touchHigh  = true; }
     }
   return(bc);
  }

bool Has(const EngineEventList &ev, const ENUM_BBMA_EVENT type)
  {
   for(int i = 0; i < ev.Count(); i++)
      if(ev.items[i].type == type) return(true);
   return(false);
  }

string Name(const string ac, const string text)
  { return(StringFormat("%s %s: %s", ac, BBMADirToString(g_dir), text)); }

//--- small driver around the engine for the scenarios below
CReentryEngine   E;
EngineEventList  EV;
EntryIntent      IN;

void Reset(const int maxReentry) { E.Init(maxReentry); EV.Clear(); }
void Bar15(const int k, const string spec) { EV.Clear(); E.OnM15Bar(Mk(M15(k), spec), EV); }
bool Bar5(const datetime t, const string spec) { EV.Clear(); ZeroMemory(IN); return(E.OnM5Bar(Mk(t, spec), EV, IN)); }
void Opened(const datetime t) { EV.Clear(); E.OnEntryOpened(t, EV); }

//--- context at bar 0, Reentry at bar 1, confirmation on the first M5 bar after it, opened
void OneTrade(const int k15)
  {
   Bar15(k15, "TOUCH_D");
   Bar5(M5At(k15 + 1, 0), "CSAK_D");
   Opened(M5At(k15 + 1, 1));
  }

void RunAll()
  {
   EngineState s;

   //--- AC-01 / AC-02
   Reset(0); Bar15(0, "CSAK_D"); s = E.GetState();
   Check(s.ctxDir == g_dir && s.entryCount == 0 && Has(EV, BBMA_EV_CONTEXT_START), Name("AC-01", "CSAK starts the context"));
   Reset(0); Bar15(0, "CSM_D"); s = E.GetState();
   Check(s.ctxDir == g_dir && s.ctxStart == M15(0), Name("AC-02", "CSM starts the context"));

   //--- AC-03 / AC-04 / AC-05
   Reset(0); Bar15(0, "CSAK_D"); Bar15(1, "TOUCH_D"); s = E.GetState();
   Check(Has(EV, BBMA_EV_REENTRY) && s.hasPending && s.reentryTime == M15(1) && s.pendingTime == M15(2),
         Name("AC-03", "touch on the context side = Reentry, pending set"));
   Reset(0); Bar15(0, "CSAK_D"); Bar15(1, "TOUCH_O"); s = E.GetState();
   Check(!Has(EV, BBMA_EV_REENTRY) && !s.hasPending, Name("AC-04", "touch on the opposite side is no Reentry"));
   Reset(0); Bar15(0, "TOUCH_D"); s = E.GetState();
   Check(EV.Count() == 0 && !s.hasPending, Name("AC-05", "no context, no Reentry"));

   //--- RE-SIG-1.4: the context bar itself is never a Reentry
   Reset(0); Bar15(0, "CSAK_D|TOUCH_D"); s = E.GetState();
   Check(!s.hasPending && !Has(EV, BBMA_EV_REENTRY), Name("RE-SIG-1.4", "context bar that also touches is not a Reentry"));

   //--- AC-06: InpMaxReentry = 2, two positions opened (and closed) -> third Reentry ignored
   Reset(2); Bar15(0, "CSAK_D");
   OneTrade(1); E.SetPositionOpen(false);
   OneTrade(3); E.SetPositionOpen(false);
   Bar15(5, "TOUCH_D"); s = E.GetState();
   Check(Has(EV, BBMA_EV_REENTRY_IGNORED_MAX) && !s.hasPending && s.entryCount == 2,
         Name("AC-06", "max 2 entries reached -> Reentry ignored"));

   //--- AC-07: unlimited
   Reset(0); Bar15(0, "CSAK_D");
   for(int k = 0; k < 5; k++) { OneTrade(1 + 2 * k); E.SetPositionOpen(false); }
   Bar15(11, "TOUCH_D"); s = E.GetState();
   Check(Has(EV, BBMA_EV_REENTRY) && s.entryCount == 5, Name("AC-07", "InpMaxReentry 0 = unlimited (6th Reentry after 5 entries)"));

   //--- AC-08: confirmation by M5 CSAK, entry counted only after the open
   Reset(0); Bar15(0, "CSAK_D"); Bar15(1, "TOUCH_D");
   bool ok = Bar5(M5At(2, 1), "CSAK_D");
   Check(ok && Has(EV, BBMA_EV_CONFIRMED) && IN.dir == g_dir && IN.ctxStart == M15(0) &&
         IN.reentryTime == M15(1) && IN.confirmTime == M5At(2, 1) && E.GetState().entryCount == 0,
         Name("AC-08", "M5 CSAK confirms; intent carries context and Reentry"));
   Opened(M5At(2, 2)); s = E.GetState();
   Check(s.entryCount == 1 && !s.hasPending && s.positionOpen, Name("AC-08", "opened -> entry_count 1, pending cleared"));

   //--- AC-09 / AC-10
   Reset(0); Bar15(0, "CSAK_D"); Bar15(1, "TOUCH_D");
   Check(!Bar5(M5At(2, 0), "CSM_D") && E.GetState().hasPending, Name("AC-09", "M5 CSM does not confirm"));
   Reset(0); Bar15(0, "CSAK_D"); Bar15(1, "TOUCH_D");
   Check(!Bar5(M5At(1, 2), "CSAK_D"), Name("AC-10", "M5 CSAK that opened before pending_time does not confirm"));
   Check(Bar5(M5At(2, 0), "CSAK_D"), Name("AC-10", "M5 CSAK opening exactly at pending_time confirms"));

   //--- AC-11 / AC-12: opposite CSAK / CSM on M15 flips the context
   string flip[] = {"CSAK_O", "CSM_O"};
   for(int f = 0; f < 2; f++)
     {
      string ac = (f == 0 ? "AC-11" : "AC-12");
      Reset(0); Bar15(0, "CSAK_D"); Bar15(1, "TOUCH_D"); Bar15(2, flip[f]); s = E.GetState();
      Check(Has(EV, BBMA_EV_PENDING_CANCELLED) && Has(EV, BBMA_EV_CONTEXT_END) &&
            s.ctxDir == Opp(g_dir) && !s.hasPending && s.ctxStart == M15(2),
            Name(ac, "M15 " + flip[f] + " cancels pending + context, opposite context starts"));
      Check(!Bar5(M5At(3, 0), "CSAK_D"), Name(ac, "old direction cannot be confirmed afterwards"));
     }

   //--- AC-13 / AC-14: M5 CSM in the opposite direction never cancels
   Reset(0); Bar15(0, "CSAK_D"); Bar15(1, "TOUCH_D");
   Bar5(M5At(2, 0), "CSM_O"); Bar5(M5At(2, 1), "CSM_O"); Bar5(M5At(2, 2), "CSM_O");
   Check(E.GetState().hasPending, Name("AC-13", "3 opposite M5 CSM: pending stays"));
   Check(Bar5(M5At(3, 0), "CSAK_D"), Name("AC-14", "then M5 CSAK still confirms"));

   //--- AC-15: touch while a position is open is ignored
   Reset(0); Bar15(0, "CSAK_D"); E.SetPositionOpen(true); Bar15(1, "TOUCH_D"); s = E.GetState();
   Check(Has(EV, BBMA_EV_REENTRY_IGNORED_POSITION) && !s.hasPending, Name("AC-15", "Reentry ignored while a position is open"));

   //--- AC-16 / AC-20: blocked or broker-rejected entry: nothing counted, pending stays
   Reset(0); Bar15(0, "CSAK_D"); Bar15(1, "TOUCH_D");
   Bar5(M5At(2, 0), "CSAK_D");                      // confirmed, but caller does not open
   s = E.GetState();
   Check(s.hasPending && s.entryCount == 0, Name("AC-16/20", "blocked entry: pending stays, entry_count 0"));
   Check(Bar5(M5At(2, 1), "CSAK_D"), Name("AC-16/20", "next M5 CSAK confirms the same Reentry again"));

   //--- AC-17: one position per Reentry
   Reset(0); Bar15(0, "CSAK_D"); OneTrade(1);
   Check(!Bar5(M5At(2, 2), "CSAK_D"), Name("AC-17", "no second confirmation from the same Reentry"));

   //--- AC-18: after SL/TP a new touch gives trade #2 in the same context
   Reset(2); Bar15(0, "CSAK_D"); OneTrade(1); E.SetPositionOpen(false);
   Bar15(3, "TOUCH_D");
   ok = Bar5(M5At(4, 0), "CSAK_D");
   Opened(M5At(4, 1)); s = E.GetState();
   Check(ok && s.entryCount == 2 && s.ctxStart == M15(0), Name("AC-18", "trade #2 in the same context"));

   //--- AC-19: signals are not counted
   Reset(2); Bar15(0, "CSAK_D");
   Bar15(1, "TOUCH_D"); Bar15(2, "TOUCH_D"); Bar15(3, "TOUCH_D");   // 3 signals, no entries
   OneTrade(4); E.SetPositionOpen(false);                     // 4 signals, 1 entry
   Bar15(6, "TOUCH_D");
   Check(Has(EV, BBMA_EV_REENTRY) && E.GetState().entryCount == 1, Name("AC-19", "only opened positions count toward the limit"));

   //--- RE-SIG-3: a newer Reentry replaces the pending one
   Reset(0); Bar15(0, "CSAK_D"); Bar15(1, "TOUCH_D"); Bar15(2, "TOUCH_D"); s = E.GetState();
   Check(Has(EV, BBMA_EV_PENDING_REPLACED) && s.reentryTime == M15(2) && s.pendingTime == M15(3),
         Name("RE-SIG-3", "newer Reentry replaces the pending one"));

   //--- AC-21: same-direction CSAK restarts the context and resets the count
   Reset(2); Bar15(0, "CSAK_D");
   OneTrade(1); E.SetPositionOpen(false);
   OneTrade(3); E.SetPositionOpen(false);
   Bar15(5, "CSAK_D"); s = E.GetState();
   Check(s.entryCount == 0 && s.ctxStart == M15(5) && Has(EV, BBMA_EV_CONTEXT_START), Name("AC-21", "new CSAK resets entry_count"));
   Bar15(6, "TOUCH_D");
   Check(Has(EV, BBMA_EV_REENTRY), Name("AC-21", "Reentry allowed again after the reset"));

   //--- AC-22: context flip does not touch the open position
   Reset(0); Bar15(0, "CSAK_D"); OneTrade(1);
   Bar15(3, "CSAK_O"); s = E.GetState();
   Check(s.ctxDir == Opp(g_dir) && s.positionOpen, Name("AC-22", "context flips, position stays open"));
  }

//--- T3.3: merge loop, same-close-time ordering (RE-ORD-1) and the latest-bar flag (RE-ENT-4)
class CTestSink : public CMergeSink
  {
public:
   int               intents;
   bool              lastWasLatest;
   bool              openOnIntent;
                     CTestSink(void) : intents(0), lastWasLatest(false), openOnIntent(true) {}
   virtual bool      OnIntent(const EntryIntent &intent, const datetime closeTime, const bool isLatest)
     { intents++; lastWasLatest = isLatest; return(openOnIntent && isLatest); }
  };

void RunMerge()
  {
   //--- M15: context bar 0, Reentry bar 1 (closes 10:30), opposite CSAK on bar 3 (closes 11:00)
   //--- M5 confirming bar 10:55 also closes at 11:00 -> M15 must win, no intent
   BarClass m15[], m5[];
   ArrayResize(m15, 4);
   m15[0] = Mk(M15(0), "CSAK_D"); m15[1] = Mk(M15(1), "TOUCH_D");
   m15[2] = Mk(M15(2), "");       m15[3] = Mk(M15(3), "CSAK_O");
   ArrayResize(m5, 1);
   m5[0] = Mk(M5At(3, 2), "CSAK_D");                // opens 10:55, closes 11:00 with bar 3
   CReentryEngine eng; eng.Init(0);
   CTestSink sink;
   MergeRun(eng, m15, m5, sink);
   Check(sink.intents == 0 && eng.GetState().ctxDir == Opp(g_dir),
         Name("RE-ORD-1", "same close time: M15 flip is processed before the M5 confirmation"));

   //--- a new M15 Reentry closing at T ignores the M5 bar that also closes at T
   ArrayResize(m15, 2);
   m15[0] = Mk(M15(0), "CSAK_D"); m15[1] = Mk(M15(1), "TOUCH_D");      // Reentry closes 10:30
   ArrayResize(m5, 2);
   m5[0] = Mk(M5At(1, 2), "CSAK_D");                                   // closes 10:30 too
   m5[1] = Mk(M5At(2, 0), "CSAK_D");                                   // opens 10:30
   eng.Init(0);
   CTestSink sink2;
   MergeRun(eng, m15, m5, sink2);
   Check(sink2.intents == 1 && sink2.lastWasLatest && eng.GetState().entryCount == 1,
         Name("RE-ORD-1", "only the M5 bar opening at the Reentry close confirms; isLatest = true"));

   //--- RE-ENT-4: a confirmation on an older bar is not latest -> no entry, pending stays
   ArrayResize(m5, 2);
   m5[0] = Mk(M5At(2, 0), "CSAK_D");                                   // confirmation, not latest
   m5[1] = Mk(M5At(2, 1), "");
   eng.Init(0);
   CTestSink sink3;
   MergeRun(eng, m15, m5, sink3);
   Check(sink3.intents == 1 && !sink3.lastWasLatest && eng.GetState().hasPending && eng.GetState().entryCount == 0,
         Name("RE-ENT-4", "stale confirmation: no entry, pending stays"));
  }

void OnStart()
  {
   ENUM_BBMA_DIR dirs[] = {BBMA_DIR_BUY, BBMA_DIR_SELL};
   for(int d = 0; d < 2; d++)
     {
      g_dir = dirs[d];
      RunAll();
      RunMerge();
     }
   TestSummary("TestReentryEngine");
  }
//+------------------------------------------------------------------+
