# Part 4: SQL
## Install and run
```
pip install -r requirements.txt
jupyter notebook part4_sql.ipynb
```
Then choose *Restart and run all*, with this folder as the working directory. In Google Colab, upload this folder's files (keeping the same sub-folders) before running.

## Tools and run order
SQLite through Python's `sqlite3`, used here instead of MySQL Workbench. Order: `01_schema.sql`, load `data/` (the notebook does this), then `03_queries.sql`. `LN()` needs SQLite built with math functions (standard in current releases and Colab). `02_load_mysql.sql` is an optional MySQL loader that has **not been tested**.

## Data preparation and schema
The four CSV files are the Part 2 exports. Price columns are renamed to `open_price` and similar. `coins` is the parent table; the other three have foreign keys to it. Primary keys are (symbol, day_no), or (post_id, symbol) because one post can mention several coins. The `daily_returns` view holds the consecutive-day rule in one place.

Cross-check: SQL and Pandas both give 0.240141 (today) and 0.046789 (next day) on 3,237 rows.

## Summary for management
**Lead or lag?** Mood mostly **lags** price. People sound more positive after and during rises, and more negative after and during falls.

**How big?** The link between today's mood and today's price move is modest (correlation 0.24). The link with tomorrow's move is very weak (0.05): knowing today's mood removes almost none of the uncertainty about tomorrow. Grouping days by mood gives no steady pattern in next-day returns.

**Biggest data caveat.** Bot-like accounts make some coins, especially Dogecoin, Cardano and Solana, look far more positive than human posts do. We removed them with a simple age-and-follower rule that will sometimes be wrong.

**Limits.** The data is synthetic, so this says nothing about real markets. Many coins have few posts per day, and we made many choices (word list, thresholds, time lags) that affect the numbers. A link is not proof of cause, and no trading costs were tested.

**Recommendation.** Use mood as a description of how the market is reacting, not as a buy or sell signal. If the desk wants to test it as an early warning, fix the method first and then evaluate it once on new data.

## Queries and output
### Q01 Row counts
```sql
SELECT 'coins' AS table_name, COUNT(*) AS n_rows FROM coins
UNION ALL SELECT 'prices_daily', COUNT(*) FROM prices_daily
UNION ALL SELECT 'daily_sentiment', COUNT(*) FROM daily_sentiment
UNION ALL SELECT 'posts_scored', COUNT(*) FROM posts_scored;
```
```
     table_name  n_rows
          coins       8
   prices_daily    4300
daily_sentiment    4245
   posts_scored   28081
```

### Q02 WHERE, ORDER BY, LIMIT, aliases: highest BTC closes
```sql
SELECT trade_date AS day_utc, close_price AS close_usd FROM prices_daily
WHERE symbol = 'BTC' ORDER BY close_price DESC LIMIT 5;
```
```
   day_utc    close_usd
2025-01-17 60904.182989
2025-01-15 60744.038464
2025-01-01 60499.939816
2025-01-18 60406.658414
2025-01-19 60392.903733
```

### Q03 DISTINCT: sources in the scored posts
```sql
SELECT DISTINCT source FROM posts_scored ORDER BY source;
```
```
  source
    news
  reddit
telegram
 twitter
```

### Q04 GROUP BY: posts, bot share and mood by source
```sql
SELECT source, COUNT(*) AS n_posts, ROUND(AVG(is_bot), 4) AS bot_share,
       ROUND(AVG(compound), 4) AS mean_mood
FROM posts_scored GROUP BY source ORDER BY n_posts DESC;
```
```
  source  n_posts  bot_share  mean_mood
 twitter    12917     0.1371     0.0751
  reddit     6156     0.0117    -0.0265
telegram     5326     0.3057     0.1996
    news     3682     0.0111    -0.0185
```

### Q05 GROUP BY with HAVING: coins with at least 400 trusted days
```sql
SELECT symbol, COUNT(*) AS trusted_days, ROUND(AVG(avg_score), 4) AS mean_mood
FROM daily_sentiment WHERE n_posts >= 3
GROUP BY symbol HAVING COUNT(*) >= 400 ORDER BY trusted_days DESC;
```
```
symbol  trusted_days  mean_mood
   BTC           545    -0.0036
   ETH           536    -0.0415
   SOL           473    -0.0212
  DOGE           465    -0.0282
   XRP           458    -0.0295
```

### Q06 INNER JOIN: price days that have trusted sentiment, per coin
```sql
SELECT c.name, COUNT(*) AS days_with_price_and_mood
FROM prices_daily p
INNER JOIN daily_sentiment s ON s.symbol = p.symbol AND s.day_no = p.day_no AND s.n_posts >= 3
INNER JOIN coins c ON c.symbol = p.symbol
GROUP BY c.name ORDER BY days_with_price_and_mood DESC;
```
```
     name  days_with_price_and_mood
  Bitcoin                       537
 Ethereum                       528
   Solana                       463
 Dogecoin                       460
      XRP                       454
      BNB                       338
  Cardano                       306
Chainlink                       251
```
INNER JOIN: only days with both a price and trusted mood are wanted, so unmatched days must drop out.

### Q07 LEFT JOIN: every price day, including those without trusted sentiment
```sql
SELECT p.symbol, COUNT(*) AS price_days, COUNT(s.day_no) AS with_mood,
       COUNT(*) - COUNT(s.day_no) AS without_mood
FROM prices_daily p
LEFT JOIN daily_sentiment s ON s.symbol = p.symbol AND s.day_no = p.day_no AND s.n_posts >= 3
GROUP BY p.symbol ORDER BY p.symbol;
```
```
symbol  price_days  with_mood  without_mood
   ADA         535        306           229
   BNB         537        338           199
   BTC         538        537             1
  DOGE         538        460            78
   ETH         538        528            10
  LINK         537        251           286
   SOL         535        463            72
   XRP         542        454            88
```
LEFT JOIN: the aim is to count days without mood, which an INNER JOIN would hide.

### Q08 CTE + LAG: ten worst one-day falls (consecutive days only)
```sql
WITH stepped AS (
    SELECT symbol, trade_date, day_no, close_price,
           LAG(close_price) OVER (PARTITION BY symbol ORDER BY day_no) AS prev_close,
           LAG(day_no) OVER (PARTITION BY symbol ORDER BY day_no) AS prev_day
    FROM prices_daily
)
SELECT symbol, trade_date, ROUND(100 * (close_price / prev_close - 1), 2) AS pct_change
FROM stepped WHERE prev_day = day_no - 1 ORDER BY pct_change LIMIT 10;
```
```
symbol trade_date  pct_change
  DOGE 2025-11-16      -18.70
  DOGE 2025-11-02      -18.40
   XRP 2025-11-02      -15.15
  DOGE 2025-10-29      -14.65
  LINK 2026-05-20      -14.49
   XRP 2025-10-31      -13.33
   XRP 2025-11-03      -13.18
   ADA 2025-11-01      -13.03
  DOGE 2026-04-09      -12.97
  DOGE 2026-06-26      -12.47
```
Several of the worst falls are in late October and early November 2025.

### Q09 CTE + moving AVG: BTC mood around the late-October 2025 sell-off
```sql
WITH smooth AS (
    SELECT trade_date, avg_score,
           AVG(avg_score) OVER (ORDER BY day_no ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS mood_ma7
    FROM daily_sentiment WHERE symbol = 'BTC'
)
SELECT trade_date, ROUND(avg_score, 3) AS mood, ROUND(mood_ma7, 3) AS mood_7row_avg
FROM smooth WHERE trade_date BETWEEN '2025-10-24' AND '2025-11-10' ORDER BY trade_date;
```
```
trade_date   mood  mood_7row_avg
2025-10-24 -0.161         -0.012
2025-10-25 -0.242         -0.032
2025-10-26 -0.239         -0.085
2025-10-27  0.021         -0.118
2025-10-28 -0.166         -0.158
2025-10-29 -0.126         -0.170
2025-10-30 -0.036         -0.136
2025-10-31 -0.327         -0.159
2025-11-01 -0.300         -0.168
2025-11-02 -0.348         -0.183
2025-11-03 -0.169         -0.210
2025-11-04 -0.112         -0.203
2025-11-05  0.144         -0.164
2025-11-06  0.068         -0.149
2025-11-07  0.103         -0.088
2025-11-08 -0.030         -0.049
2025-11-09  0.163          0.024
2025-11-10  0.183          0.074
```
The average counts the last 7 available rows. BTC mood weakens to its low around 3 November and recovers afterwards.

### Q10 CTE + ROW_NUMBER: two most positive trusted days per coin
```sql
WITH ordered AS (
    SELECT symbol, trade_date, n_posts, avg_score,
           ROW_NUMBER() OVER (PARTITION BY symbol ORDER BY avg_score DESC, n_posts DESC, trade_date) AS row_no
    FROM daily_sentiment WHERE n_posts >= 3
)
SELECT symbol, trade_date, n_posts, ROUND(avg_score, 3) AS mood
FROM ordered WHERE row_no <= 2 ORDER BY symbol, row_no;
```
```
symbol trade_date  n_posts  mood
   ADA 2025-09-10        4 0.554
   ADA 2026-03-26        5 0.538
   BNB 2026-06-18        3 0.550
   BNB 2025-05-24        3 0.532
   BTC 2026-01-04       12 0.473
   BTC 2026-03-27        6 0.461
  DOGE 2026-06-02        4 0.609
  DOGE 2025-07-02        4 0.555
   ETH 2025-09-15        7 0.555
   ETH 2026-06-02       10 0.476
  LINK 2025-01-24        3 0.628
  LINK 2025-11-14        3 0.589
   SOL 2025-12-29        3 0.607
   SOL 2026-05-10        3 0.542
   XRP 2025-11-11        3 0.557
   XRP 2025-01-15        3 0.548
```

### Q11 Central query: next-day return by sentiment quintile (NTILE)
```sql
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
```
```
 quintile  n_days  mean_mood  next_day_bps  up_share
        1     658    -0.3475        -11.34    0.4909
        2     657    -0.1539        -38.45    0.4353
        3     657    -0.0238        -10.59    0.4916
        4     657     0.1038         41.57    0.5601
        5     657     0.2955         20.92    0.5297
```
Quintile 4 is highest and quintile 2 lowest, so next-day return does not rise steadily with mood.

### Q12 Correlation ingredients (same rows for both correlations)
```sql
SELECT COUNT(*) AS n, AVG(s.avg_score) AS mx, AVG(r.ret) AS my_today, AVG(r.ret_next) AS my_next,
       AVG(s.avg_score * s.avg_score) AS mxx, AVG(r.ret * r.ret) AS myy_today,
       AVG(r.ret_next * r.ret_next) AS myy_next,
       AVG(s.avg_score * r.ret) AS mxy_today, AVG(s.avg_score * r.ret_next) AS mxy_next
FROM daily_sentiment s
INNER JOIN daily_returns r ON r.symbol = s.symbol AND r.day_no = s.day_no
WHERE s.n_posts >= 3 AND r.ret IS NOT NULL AND r.ret_next IS NOT NULL;
```
```
   n        mx  my_today  my_next      mxx  myy_today  myy_next  mxy_today  mxy_next
3237 -0.024701 -0.000239 0.000147 0.052941    0.00129  0.001141   0.001979  0.000358
```
From these ingredients: correlation with today's return is 0.240 and with tomorrow's 0.047. Mood is tied much more to what has already happened.

### Q13 Bot impact per coin
```sql
SELECT symbol,
       ROUND(AVG(CASE WHEN is_bot = 0 THEN compound END), 4) AS human_mood,
       ROUND(AVG(compound), 4) AS all_mood,
       ROUND(AVG(compound) - AVG(CASE WHEN is_bot = 0 THEN compound END), 4) AS bot_lift
FROM posts_scored GROUP BY symbol ORDER BY bot_lift DESC;
```
```
symbol  human_mood  all_mood  bot_lift
  DOGE     -0.0315    0.2592    0.2907
   ADA     -0.0442    0.2059    0.2500
   SOL     -0.0222    0.1157    0.1379
  LINK     -0.0203   -0.0194    0.0010
   BNB     -0.0254   -0.0249    0.0005
   BTC     -0.0089   -0.0093   -0.0004
   XRP     -0.0294   -0.0302   -0.0008
   ETH     -0.0367   -0.0375   -0.0008
```
Bot-like posts lift DOGE, ADA and SOL mood strongly and barely affect the others.

### Q14 Early vs late human mood on up-days and down-days
```sql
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
```
```
half_day day_type  n_days  mean_mood
   early     down    1704    -0.0261
   early       up    1768    -0.0155
    late     down    1908    -0.0979
    late       up    1950     0.0395
```
Late mood differs clearly between up and down days; early mood hardly does. Late posts react to the day's move.

## Data note
All data is synthetic, made by the program team's seeded generator. No result is a finding about the real crypto market, and nothing here is investment advice.
