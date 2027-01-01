-- Q01 Row counts
SELECT 'coins' AS table_name, COUNT(*) AS n_rows FROM coins
UNION ALL SELECT 'prices_daily', COUNT(*) FROM prices_daily
UNION ALL SELECT 'daily_sentiment', COUNT(*) FROM daily_sentiment
UNION ALL SELECT 'posts_scored', COUNT(*) FROM posts_scored;

-- Q02 WHERE, ORDER BY, LIMIT, aliases: highest BTC closes
SELECT trade_date AS day_utc, close_price AS close_usd FROM prices_daily
WHERE symbol = 'BTC' ORDER BY close_price DESC LIMIT 5;

-- Q03 DISTINCT: sources in the scored posts
SELECT DISTINCT source FROM posts_scored ORDER BY source;

-- Q04 GROUP BY: posts, bot share and mood by source
SELECT source, COUNT(*) AS n_posts, ROUND(AVG(is_bot), 4) AS bot_share,
       ROUND(AVG(compound), 4) AS mean_mood
FROM posts_scored GROUP BY source ORDER BY n_posts DESC;

-- Q05 GROUP BY with HAVING: coins with at least 400 trusted days
SELECT symbol, COUNT(*) AS trusted_days, ROUND(AVG(avg_score), 4) AS mean_mood
FROM daily_sentiment WHERE n_posts >= 3
GROUP BY symbol HAVING COUNT(*) >= 400 ORDER BY trusted_days DESC;

-- Q06 INNER JOIN: price days that have trusted sentiment, per coin
SELECT c.name, COUNT(*) AS days_with_price_and_mood
FROM prices_daily p
INNER JOIN daily_sentiment s ON s.symbol = p.symbol AND s.day_no = p.day_no AND s.n_posts >= 3
INNER JOIN coins c ON c.symbol = p.symbol
GROUP BY c.name ORDER BY days_with_price_and_mood DESC;

-- Q07 LEFT JOIN: every price day, including those without trusted sentiment
SELECT p.symbol, COUNT(*) AS price_days, COUNT(s.day_no) AS with_mood,
       COUNT(*) - COUNT(s.day_no) AS without_mood
FROM prices_daily p
LEFT JOIN daily_sentiment s ON s.symbol = p.symbol AND s.day_no = p.day_no AND s.n_posts >= 3
GROUP BY p.symbol ORDER BY p.symbol;

-- Q08 CTE + LAG: ten worst one-day falls (consecutive days only)
WITH stepped AS (
    SELECT symbol, trade_date, day_no, close_price,
           LAG(close_price) OVER (PARTITION BY symbol ORDER BY day_no) AS prev_close,
           LAG(day_no) OVER (PARTITION BY symbol ORDER BY day_no) AS prev_day
    FROM prices_daily
)
SELECT symbol, trade_date, ROUND(100 * (close_price / prev_close - 1), 2) AS pct_change
FROM stepped WHERE prev_day = day_no - 1 ORDER BY pct_change LIMIT 10;

-- Q09 CTE + moving AVG: BTC mood around the late-October 2025 sell-off
WITH smooth AS (
    SELECT trade_date, avg_score,
           AVG(avg_score) OVER (ORDER BY day_no ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS mood_ma7
    FROM daily_sentiment WHERE symbol = 'BTC'
)
SELECT trade_date, ROUND(avg_score, 3) AS mood, ROUND(mood_ma7, 3) AS mood_7row_avg
FROM smooth WHERE trade_date BETWEEN '2025-10-24' AND '2025-11-10' ORDER BY trade_date;

-- Q10 CTE + ROW_NUMBER: two most positive trusted days per coin
WITH ordered AS (
    SELECT symbol, trade_date, n_posts, avg_score,
           ROW_NUMBER() OVER (PARTITION BY symbol ORDER BY avg_score DESC, n_posts DESC, trade_date) AS row_no
    FROM daily_sentiment WHERE n_posts >= 3
)
SELECT symbol, trade_date, n_posts, ROUND(avg_score, 3) AS mood
FROM ordered WHERE row_no <= 2 ORDER BY symbol, row_no;

-- Q11 Central query: next-day return by sentiment quintile (NTILE)
WITH coin_day AS (
    SELECT s.symbol, s.day_no, s.avg_score, r.ret_next
    FROM daily_sentiment s
    INNER JOIN daily_returns r ON r.symbol = s.symbol AND r.day_no = s.day_no
    WHERE s.n_posts >= 3 AND r.ret_next IS NOT NULL
), cut AS (
    SELECT avg_score, ret_next, NTILE(5) OVER (ORDER BY avg_score, symbol, day_no) AS quintile
    FROM coin_day
)
SELECT quintile, COUNT(*) AS n_days, ROUND(AVG(avg_score), 4) AS mean_mood,
       ROUND(10000 * AVG(ret_next), 2) AS next_day_bps,
       ROUND(AVG(CASE WHEN ret_next > 0 THEN 1.0 ELSE 0.0 END), 4) AS up_share
FROM cut GROUP BY quintile ORDER BY quintile;

-- Q12 Correlation ingredients (same rows for both correlations)
SELECT COUNT(*) AS n, AVG(s.avg_score) AS mx, AVG(r.ret) AS my_today, AVG(r.ret_next) AS my_next,
       AVG(s.avg_score * s.avg_score) AS mxx, AVG(r.ret * r.ret) AS myy_today,
       AVG(r.ret_next * r.ret_next) AS myy_next,
       AVG(s.avg_score * r.ret) AS mxy_today, AVG(s.avg_score * r.ret_next) AS mxy_next
FROM daily_sentiment s
INNER JOIN daily_returns r ON r.symbol = s.symbol AND r.day_no = s.day_no
WHERE s.n_posts >= 3 AND r.ret IS NOT NULL AND r.ret_next IS NOT NULL;

-- Q13 Bot impact per coin
SELECT symbol,
       ROUND(AVG(CASE WHEN is_bot = 0 THEN compound END), 4) AS human_mood,
       ROUND(AVG(compound), 4) AS all_mood,
       ROUND(AVG(compound) - AVG(CASE WHEN is_bot = 0 THEN compound END), 4) AS bot_lift
FROM posts_scored GROUP BY symbol ORDER BY bot_lift DESC;

-- Q14 Early vs late human mood on up-days and down-days
WITH halves AS (
    SELECT symbol, post_date,
           CASE WHEN post_hour < 12 THEN 'early' ELSE 'late' END AS half_day,
           AVG(compound) AS mood
    FROM posts_scored WHERE is_bot = 0
    GROUP BY symbol, post_date, CASE WHEN post_hour < 12 THEN 'early' ELSE 'late' END
)
SELECT h.half_day, CASE WHEN r.ret > 0 THEN 'up' ELSE 'down' END AS day_type,
       COUNT(*) AS n_days, ROUND(AVG(h.mood), 4) AS mean_mood
FROM halves h
INNER JOIN daily_returns r ON r.symbol = h.symbol AND r.trade_date = h.post_date
WHERE r.ret IS NOT NULL
GROUP BY h.half_day, CASE WHEN r.ret > 0 THEN 'up' ELSE 'down' END
ORDER BY h.half_day, day_type;
