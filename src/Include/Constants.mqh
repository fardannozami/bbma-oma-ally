//+------------------------------------------------------------------+
//| Constants.mqh — fixed values of BBMA Oma Ally EA v1              |
//| spec: 05-inputs.md §2, 01-glossary.md §1–2                        |
//| Everything tunable is an input in the EA instead (Constitution P6)|
//+------------------------------------------------------------------+
#ifndef BBMA_V1_CONSTANTS_MQH
#define BBMA_V1_CONSTANTS_MQH

//--- timeframes (spec: 00-constitution.md §2)
#define BBMA_HTF              PERIOD_M15
#define BBMA_LTF              PERIOD_M5

//--- Bollinger Bands (spec: 01-glossary.md §2)
#define BBMA_BB_PERIOD        20
#define BBMA_BB_SHIFT         0
#define BBMA_BB_DEVIATION     2.0
#define BBMA_BB_PRICE         PRICE_CLOSE

//--- MA5/MA10 on High and Low (spec: 01-glossary.md §2)
#define BBMA_MA_FAST          5
#define BBMA_MA_SLOW          10
#define BBMA_MA_SHIFT         0
#define BBMA_MA_METHOD        MODE_LWMA

//--- EMA50 (spec: 01-glossary.md §2, G6 — logged only in v1)
#define BBMA_EMA_PERIOD       50
#define BBMA_EMA_PRICE        PRICE_CLOSE

//--- pip size for XAUUSD, never derived from broker digits (spec: 01-glossary.md §1, R2a)
#define BBMA_PIP_SIZE         0.10

//--- news filter (spec: 03-news-filter.md)
#define BBMA_NEWS_CURRENCY    "USD"
#define BBMA_NEWS_FILE        "BBMA_news.csv"

//--- logging (spec: Constitution P7)
#define BBMA_LOG_FILE         "BBMA_signals.csv"

//--- order comment prefix: "BBMA|<ctx_start>|<reentry_time>" (plan §5)
#define BBMA_COMMENT_PREFIX   "BBMA"

//--- state recovery depth in M15 bars, about 4 weeks (plan §5)
#define BBMA_REPLAY_M15_BARS  2000

#endif
//+------------------------------------------------------------------+
