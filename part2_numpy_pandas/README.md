# Part 2: NumPy and Pandas
## Install and run
```
pip install -r requirements.txt
jupyter notebook part2_wrangling.ipynb
```
Then choose *Restart and run all*, with this folder as the working directory. In Google Colab, upload this folder's files (keeping the same sub-folders) before running.

## Decisions
- Cleaning follows the project conventions; price and post counts are asserted against the Part 1 values (4,300 price rows, 32,414 posts).
- Blank timestamps are dropped. Near-duplicates are compared with the previous occurrence in time order.
- Returns are computed on a full 8 x 546 grid, so a gap never creates a multi-day return. Rolling volatility uses `min_periods` 5 and 20.
- Merges are left joins from the price grid with `validate` and a row-count assertion.
- Trusted sentiment needs at least 3 human English posts. A higher minimum is less noisy but loses coin-days: the trusted share ranges from 47% (LINK) to almost 100% (BTC).
- Two assertions check look-ahead: each shift is exactly one day, and `sent_lag1` equals the previous day's value.
- Volatility regimes use the full sample and are descriptive only.

## Exports
`exports/`: coins (8), prices_daily (4,300), daily_sentiment (4,245), posts_scored (28,081).

## Written interpretations
They are in the notebook's Markdown cells.

## Data note
All data is synthetic, made by the program team's seeded generator. No result is a finding about the real crypto market, and nothing here is investment advice.
