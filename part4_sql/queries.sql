-- CryptoWatch Part 4: Portable ANSI SQL Queries
-- Uses only INNER/LEFT joins, integer day_no arithmetic, no CORR(), no SQRT(), no dialect date functions.

-- Q1 (Basic: SELECT, WHERE, ORDER BY, LIMIT, aliases)
SELECT symbol AS coin, trade_date AS dt, close_price AS close_usd, volume_usd
FROM prices_daily
WHERE symbol = 'BTC' AND close_price > 0
ORDER BY close_price DESC
LIMIT 10;

-- Q2 (Basic: DISTINCT)
SELECT DISTINCT source AS news_or_social_source
FROM posts_scored
ORDER BY source;

-- Q3 (GROUP BY & HAVING: posts, bot share, average mood by source)
SELECT
    source,
    COUNT(*) AS total_post_coin_rows,
    AVG(is_bot) AS bot_share,
    AVG(compound) AS avg_compound
FROM posts_scored
GROUP BY source
HAVING COUNT(*) >= 50
ORDER BY total_post_coin_rows DESC;

-- Q4 (GROUP BY & HAVING: coins with minimum trusted sentiment days)
SELECT
    symbol,
    COUNT(*) AS trusted_days,
    AVG(avg_score) AS mean_trusted_sentiment
FROM daily_sentiment
WHERE n_posts >= 3
GROUP BY symbol
HAVING COUNT(*) >= 10
ORDER BY trusted_days DESC;

-- Q5 (INNER JOIN: only coin-days that have BOTH a valid price and sentiment)
-- Why INNER JOIN: we want matched price+mood observations only.
SELECT
    p.symbol,
    p.trade_date,
    p.close_price,
    d.n_posts,
    d.avg_score
FROM prices_daily p
INNER JOIN daily_sentiment d
    ON p.symbol = d.symbol AND p.day_no = d.day_no
WHERE d.n_posts >= 3
ORDER BY p.symbol, p.day_no
LIMIT 15;

-- Q6 (LEFT JOIN: all valid price days, flagging those without sentiment)
-- Why LEFT JOIN: preserves every price day so coverage gaps stay visible as NULL.
SELECT
    p.symbol,
    COUNT(*) AS total_price_days,
    COUNT(d.avg_score) AS days_with_any_sentiment,
    COUNT(*) - COUNT(d.avg_score) AS days_without_sentiment
FROM prices_daily p
LEFT JOIN daily_sentiment d
    ON p.symbol = d.symbol AND p.day_no = d.day_no
GROUP BY p.symbol
ORDER BY p.symbol;

-- Q7 (CTE + LAG: ten worst one-day simple/ratio falls with consecutive-day guard)
WITH daily_ret AS (
    SELECT
        symbol,
        trade_date,
        day_no,
        close_price,
        LAG(day_no) OVER (PARTITION BY symbol ORDER BY day_no) AS prev_day_no,
        LAG(close_price) OVER (PARTITION BY symbol ORDER BY day_no) AS prev_close
    FROM prices_daily
)
SELECT
    symbol,
    trade_date,
    (close_price / prev_close - 1.0) * 100.0 AS pct_change
FROM daily_ret
WHERE prev_day_no = day_no - 1 AND prev_close > 0
ORDER BY pct_change ASC
LIMIT 10;

-- Q8 (CTE + moving AVG window: 7-day moving average sentiment in late Oct 2025)
WITH sent_ma AS (
    SELECT
        symbol,
        trade_date,
        day_no,
        avg_score,
        AVG(avg_score) OVER (
            PARTITION BY symbol
            ORDER BY day_no
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS ma7_sent
    FROM daily_sentiment
)
SELECT symbol, trade_date, avg_score, ma7_sent
FROM sent_ma
WHERE trade_date >= '2025-10-15' AND trade_date <= '2025-11-10'
ORDER BY symbol, day_no;

-- Q9 (CTE + ROW_NUMBER: two most positive trusted-sentiment days per coin)
WITH ranked AS (
    SELECT
        symbol,
        trade_date,
        n_posts,
        avg_score,
        ROW_NUMBER() OVER (PARTITION BY symbol ORDER BY avg_score DESC, n_posts DESC) AS rn
    FROM daily_sentiment
    WHERE n_posts >= 3
)
SELECT symbol, trade_date, n_posts, avg_score
FROM ranked
WHERE rn <= 2
ORDER BY symbol, rn;

-- Q10 (CENTRAL QUERY: trusted sentiment today vs next-day return by NTILE(5) quintile)
WITH model_rows AS (
    SELECT
        d.symbol,
        d.day_no,
        d.avg_score,
        (p_next.close_price / p_curr.close_price - 1.0) AS ret_next_simple
    FROM daily_sentiment d
    INNER JOIN prices_daily p_curr
        ON d.symbol = p_curr.symbol AND d.day_no = p_curr.day_no
    INNER JOIN prices_daily p_next
        ON d.symbol = p_next.symbol AND d.day_no + 1 = p_next.day_no
    WHERE d.n_posts >= 3
      AND p_curr.close_price > 0
),
quintiled AS (
    SELECT
        symbol,
        day_no,
        avg_score,
        ret_next_simple,
        NTILE(5) OVER (ORDER BY avg_score) AS sent_quintile
    FROM model_rows
)
SELECT
    sent_quintile,
    COUNT(*) AS n_days,
    AVG(avg_score) AS mean_sentiment,
    AVG(ret_next_simple) * 10000.0 AS avg_next_ret_bps,
    AVG(CASE WHEN ret_next_simple > 0 THEN 1.0 ELSE 0.0 END) AS up_day_share
FROM quintiled
GROUP BY sent_quintile
ORDER BY sent_quintile;

-- Q11 (CORRELATION INGREDIENTS for Python: exact averages of products & squares)
WITH paired AS (
    SELECT
        d.avg_score AS x,
        (p_next.close_price / p_curr.close_price - 1.0) AS y_next,
        (p_curr.close_price / p_prev.close_price - 1.0) AS y_curr
    FROM daily_sentiment d
    INNER JOIN prices_daily p_curr
        ON d.symbol = p_curr.symbol AND d.day_no = p_curr.day_no
    INNER JOIN prices_daily p_next
        ON d.symbol = p_next.symbol AND d.day_no + 1 = p_next.day_no
    INNER JOIN prices_daily p_prev
        ON d.symbol = p_prev.symbol AND d.day_no - 1 = p_prev.day_no
    WHERE d.n_posts >= 3
      AND p_curr.close_price > 0
      AND p_prev.close_price > 0
)
SELECT
    COUNT(*) AS n,
    AVG(x) AS mx,
    AVG(x * x) AS mx2,
    AVG(y_next) AS my_next,
    AVG(y_next * y_next) AS my_next2,
    AVG(x * y_next) AS mxy_next,
    AVG(y_curr) AS my_curr,
    AVG(y_curr * y_curr) AS my_curr2,
    AVG(x * y_curr) AS mxy_curr
FROM paired;

-- Q12 (Extra 1: Bot impact per coin — human-only vs all-posts sentiment)
SELECT
    symbol,
    COUNT(*) AS days_n,
    AVG(avg_score) AS human_mean_sent,
    AVG(avg_score_all) AS all_posts_mean_sent,
    AVG(avg_score_all) - AVG(avg_score) AS bot_shift
FROM daily_sentiment
WHERE n_posts >= 3
GROUP BY symbol
ORDER BY bot_shift DESC;

-- Q13 (Extra 2: Early vs late UTC posts mean sentiment on up-days vs down-days)
WITH day_ret AS (
    SELECT
        p_curr.symbol,
        p_curr.trade_date,
        CASE WHEN p_curr.close_price > p_prev.close_price THEN 'up' ELSE 'down' END AS day_dir
    FROM prices_daily p_curr
    INNER JOIN prices_daily p_prev
        ON p_curr.symbol = p_prev.symbol AND p_curr.day_no - 1 = p_prev.day_no
)
SELECT
    CASE WHEN ps.post_hour < 12 THEN 'early_00_11' ELSE 'late_12_23' END AS day_half,
    dr.day_dir,
    COUNT(*) AS n_rows,
    AVG(ps.compound) AS mean_compound
FROM posts_scored ps
INNER JOIN day_ret dr
    ON ps.symbol = dr.symbol AND ps.post_date = dr.trade_date
WHERE ps.is_bot = 0
GROUP BY day_half, dr.day_dir
ORDER BY day_half, dr.day_dir;
