# CryptoWatch: market sentiment vs price

Does social and news mood lead price, or lag it? In this **synthetic** dataset it mostly **follows** price: correlation is 0.28 with the previous day's return, 0.24 same day and 0.05 next day.

- [Part 1: Python foundations](part1_python_foundations/)
- [Part 2: NumPy and Pandas](part2_numpy_pandas/)
- [Part 3: Visualisation and EDA](part3_visualization_eda/)
- [Part 4: SQL](part4_sql/)

## Data note
All data is synthetic, made by the program team's seeded generator. No result is a finding about the real crypto market, and nothing here is investment advice.

## Optional: from snapshot to real time (not implemented)
A public daily-candle endpoint (for example Coinbase Exchange `products/BTC-USD/candles`) could supply prices: time to `date`, product to `symbol`, and open, high, low, close and volume to our columns. Its volume is in coin units, so it would need converting to `volume_usd`. News RSS feeds could supply headlines: publication time to `timestamp_utc`, feed name to `source`, title to `text`. RSS has no followers or account age, so the bot rule would not apply.

New problems would include rate limits, outages, a still-open current day, mixed timestamp formats and repeated headlines. Duplicate, stale-price and unit rules need re-checking first. A live system must be re-validated before anyone acts on it, because the lexicon and the relationship were only examined on synthetic data. Check the provider's current documentation and terms.
