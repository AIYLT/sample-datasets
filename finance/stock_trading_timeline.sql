-- ============================================================================
-- Stock Trading Timeline
-- ============================================================================
-- A guided, time-ordered tour of the nine NASDAQ stocks in this dataset
-- (TSLA, NVDA, AMD, AVGO, AMZN, META, GOOGL, AAPL, MSFT), built entirely on
-- the tables that already ship with the `finance` dataset. No new data needed.
--
-- The story is told at two zoom levels that meet at the same instant in time:
--
--   * INTRADAY  - one hour of tick-by-tick trades starting 2023-09-05T16:00Z
--                 (table: nasdaq_trades)
--   * DAILY     - six years of daily Open/High/Low/Close bars, running from
--                 2017-09-05 to 2023-09-05 (table: nasdaq_open_close)
--
-- `btc_trades` makes a cameo in Part 1 to add cross-asset context, since it
-- covers the very same hour.
--
-- Run these top-to-bottom for the full narrative, or cherry-pick. Everything
-- is standard QuestDB SQL and leans on each table's designated timestamp, so
-- time ordering is implicit and the queries stay short.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- PART 1 - THE INTRADAY TIMELINE   (nasdaq_trades, one hour of ticks)
-- ----------------------------------------------------------------------------

-- 1.1  The heartbeat of the hour: how many trades hit the tape each minute,
--      across all nine names. This is the overall shape of the session.

SELECT timestamp, count() AS trades
FROM nasdaq_trades
SAMPLE BY 1m ALIGN TO CALENDAR;


-- 1.2  Per-minute candles per stock: the classic OHLC bar built from raw ticks.
--      first()=open, max()=high, min()=low, last()=close for each 1-minute slot.

SELECT
    timestamp,
    id,
    first(price) AS open,
    max(price)   AS high,
    min(price)   AS low,
    last(price)  AS close,
    count()      AS ticks
FROM nasdaq_trades
SAMPLE BY 1m ALIGN TO CALENDAR;


-- 1.3  Opening vs. closing print of the whole session for each stock, side by
--      side. first(price) is the first trade of the hour, last(price) the final
--      one, and pct_change_hour is the return across this single hour.

SELECT
    id,
    first(price)                                     AS first_trade,
    last(price)                                      AS last_trade,
    round((last(price) / first(price) - 1) * 100, 3) AS pct_change_hour
FROM nasdaq_trades
ORDER BY pct_change_hour DESC;


-- 1.4  Cumulative intraday return path per stock. For every tick, compare its
--      price to that stock's FIRST trade of the hour using a window function,
--      so you can plot each name drifting away from its open, tick by tick.

SELECT
    timestamp,
    id,
    price,
    round(
        (price / first_value(price) OVER (
            PARTITION BY id ORDER BY timestamp
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) - 1) * 100
    , 4) AS pct_from_open
FROM nasdaq_trades;


-- 1.5  Cross-asset context: what was Bitcoin doing at the instant each stock
--      traded? ASOF JOIN attaches the most recent BTC price at or just before
--      every NASDAQ tick (both tables cover the same hour).

SELECT
    t.timestamp,
    t.id,
    t.price AS stock_price,
    b.price AS btc_price
FROM nasdaq_trades t
ASOF JOIN btc_trades b;


-- 1.6  The closing snapshot of the hour: the most recent record for each stock.
--      LATEST ON walks back from the end of the table per id.

SELECT *
FROM nasdaq_trades
LATEST ON timestamp PARTITION BY id;


-- ----------------------------------------------------------------------------
-- PART 2 - THE DAILY TIMELINE   (nasdaq_open_close, six years of bars)
-- ----------------------------------------------------------------------------

-- 2.1  The raw daily timeline for a single name (change the ticker to explore).
--      This is the backbone line every other daily query below builds on.

SELECT Timestamp, Ticker, Open, High, Low, Close, Volume
FROM nasdaq_open_close
WHERE Ticker = 'NVDA'
ORDER BY Timestamp;


-- 2.2  Day-over-day move per ticker: today's close vs. the previous trading
--      day's close. LT JOIN ON Ticker pairs each row with the prior row of the
--      same ticker - the same idiom this dataset already uses for volume deltas.

SELECT
    n1.Timestamp,
    n1.Ticker,
    n1.Close                                  AS close_today,
    n2.Close                                  AS close_prev,
    round(n1.Close - n2.Close, 4)             AS abs_change,
    round((n1.Close / n2.Close - 1) * 100, 4) AS pct_change
FROM nasdaq_open_close n1
LT JOIN nasdaq_open_close n2 ON Ticker;


-- 2.3  Cumulative return since day one, per ticker. Rather than compounding,
--      we normalize each close against that ticker's FIRST close on record and
--      express it as an index starting at 100 - ideal for a rebased chart that
--      compares all nine names on one axis.

SELECT
    Timestamp,
    Ticker,
    Close,
    round(
        Close / first_value(Close) OVER (
            PARTITION BY Ticker ORDER BY Timestamp
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) * 100
    , 2) AS indexed_to_100
FROM nasdaq_open_close;


-- 2.4  Monthly candles: downsample six years of daily bars into month bars.
--      first(Open)=month open, max(High), min(Low), last(Close)=month close.

SELECT
    Timestamp,
    Ticker,
    first(Open) AS month_open,
    max(High)   AS month_high,
    min(Low)    AS month_low,
    last(Close) AS month_close,
    sum(Volume) AS month_volume
FROM nasdaq_open_close
SAMPLE BY 1M ALIGN TO CALENDAR;


-- 2.5  All-time-high timeline: a running maximum of the close per ticker, plus
--      a flag marking the days that SET a new all-time high (the record days).

WITH running AS (
    SELECT
        Timestamp,
        Ticker,
        Close,
        max(Close) OVER (
            PARTITION BY Ticker ORDER BY Timestamp
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS ath_so_far
    FROM nasdaq_open_close
)
SELECT
    Timestamp,
    Ticker,
    Close,
    ath_so_far,
    Close >= ath_so_far AS is_new_ath
FROM running;


-- 2.6  Trend lines: 20-day and 50-day simple moving averages of the close per
--      ticker. Where the fast SMA crosses the slow one is a classic momentum
--      signal, and now you can spot it straight from the timeline.

SELECT
    Timestamp,
    Ticker,
    Close,
    round(avg(Close) OVER (
        PARTITION BY Ticker ORDER BY Timestamp
        ROWS BETWEEN 19 PRECEDING AND CURRENT ROW
    ), 4) AS sma_20,
    round(avg(Close) OVER (
        PARTITION BY Ticker ORDER BY Timestamp
        ROWS BETWEEN 49 PRECEDING AND CURRENT ROW
    ), 4) AS sma_50
FROM nasdaq_open_close;


-- 2.7  Yearly report card: one row per ticker per calendar year, with the
--      year's open, high, low, close and the full-year percentage return.

SELECT
    Timestamp,
    Ticker,
    first(Open)                                    AS year_open,
    max(High)                                      AS year_high,
    min(Low)                                       AS year_low,
    last(Close)                                    AS year_close,
    round((last(Close) / first(Open) - 1) * 100, 2) AS year_pct
FROM nasdaq_open_close
SAMPLE BY 1y ALIGN TO CALENDAR;


-- ----------------------------------------------------------------------------
-- PART 3 - BRIDGING THE TWO TIMELINES
-- ----------------------------------------------------------------------------

-- 3.1  Stitch the six-year daily history to the final trading hour. ASOF JOIN
--      ON the ticker walks back from each 2023-09-05 intraday tick to that same
--      ticker's most recent row in nasdaq_open_close, so every trade carries the
--      daily Open/High/Low/Close bar it belongs to. This one query is where the
--      two timelines meet.

SELECT
    t.timestamp,
    t.id,
    t.price     AS tick_price,
    o.Timestamp AS daily_bar,
    o.Open,
    o.High,
    o.Low,
    o.Close
FROM nasdaq_trades t
ASOF JOIN nasdaq_open_close o ON t.id = o.Ticker;
