-- MySQL only (optional). Run after 01_schema.sql from the part4_sql folder, with local_infile enabled.
LOAD DATA LOCAL INFILE 'data/coins.csv' INTO TABLE coins
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n' IGNORE 1 LINES;
LOAD DATA LOCAL INFILE 'data/prices_daily.csv' INTO TABLE prices_daily
FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES
(symbol, trade_date, day_no, open_price, high_price, low_price, close_price, @volume)
SET volume_usd = NULLIF(@volume, '');
LOAD DATA LOCAL INFILE 'data/daily_sentiment.csv' INTO TABLE daily_sentiment
FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;
LOAD DATA LOCAL INFILE 'data/posts_scored.csv' INTO TABLE posts_scored
FIELDS TERMINATED BY ',' LINES TERMINATED BY '\n' IGNORE 1 LINES;
