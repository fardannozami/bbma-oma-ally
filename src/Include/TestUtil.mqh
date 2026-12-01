//+------------------------------------------------------------------+
//| TestUtil.mqh — tiny PASS/FAIL helper for the test scripts        |
//| spec: plan/architecture.md §10                                    |
//+------------------------------------------------------------------+
#ifndef BBMA_V1_TESTUTIL_MQH
#define BBMA_V1_TESTUTIL_MQH

int g_testPass = 0;
int g_testFail = 0;

void Check(const bool ok, const string name)
  {
   if(ok) g_testPass++; else g_testFail++;
   PrintFormat("%s  %s", ok ? "PASS" : "FAIL", name);
  }

void CheckStr(const string got, const string expected, const string name)
  {
   Check(got == expected, got == expected ? name :
         StringFormat("%s (expected %s, got %s)", name, expected, got));
  }

//--- last line of every test script; the summary is what to look for
void TestSummary(const string suite)
  {
   PrintFormat("%s: %d passed, %d failed -> %s", suite, g_testPass, g_testFail,
               g_testFail == 0 ? "OK" : "FAILED");
  }

#endif
//+------------------------------------------------------------------+
