-- CryptoWatch Part 4: Portable ANSI-Style Schema (runs on SQLite & MySQL)
DROP TABLE IF EXISTS posts_scored;
DROP TABLE IF EXISTS daily_sentiment;
DROP TABLE IF EXISTS prices_daily;
DROP TABLE IF EXISTS coins;

CREATE TABLE coins (
    symbol   VARCHAR(16)  NOT NULL PRIMARY KEY,
    name     VARCHAR(64)  NOT NULL,
    category VARCHAR(64)  NOT NULL
);

CREATE TABLE prices_daily (
    symbol     VARCHAR(16) NOT NULL,
    trade_date VARCHAR(10) NOT NULL,
    day_no     INTEGER     NOT NULL,
    open_price DOUBLE      NULL,
    high_price DOUBLE      NULL,
    low_price  DOUBLE      NULL,
    close_price DOUBLE     NOT NULL,
    volume_usd DOUBLE      NULL,
    PRIMARY KEY (symbol, day_no),
    FOREIGN KEY (symbol) REFERENCES coins(symbol)
);

CREATE TABLE daily_sentiment (
    symbol        VARCHAR(16) NOT NULL,
    trade_date    VARCHAR(10) NOT NULL,
    day_no        INTEGER     NOT NULL,
    n_posts       INTEGER     NOT NULL,
    avg_score     DOUBLE      NOT NULL,
    pos_share     DOUBLE      NOT NULL,
    neg_share     DOUBLE      NOT NULL,
    n_posts_all   INTEGER     NULL,
    avg_score_all DOUBLE      NULL,
    PRIMARY KEY (symbol, day_no),
    FOREIGN KEY (symbol) REFERENCES coins(symbol)
);

CREATE TABLE posts_scored (
    post_id   VARCHAR(64) NOT NULL,
    symbol    VARCHAR(16) NOT NULL,
    post_date VARCHAR(10) NOT NULL,
    post_hour INTEGER     NOT NULL,
    source    VARCHAR(64) NOT NULL,
    is_bot    INTEGER     NOT NULL,
    raw_score DOUBLE      NOT NULL,
    compound  DOUBLE      NOT NULL,
    label     VARCHAR(16) NOT NULL,
    PRIMARY KEY (post_id, symbol),
    FOREIGN KEY (symbol) REFERENCES coins(symbol)
);
