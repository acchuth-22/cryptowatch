# Part 1: Python foundations
## Install and run
```
pip install -r requirements.txt
jupyter notebook part1_foundations.ipynb
```
Then choose *Restart and run all*, with this folder as the working directory. In Google Colab, upload this folder's files (keeping the same sub-folders) before running.

## Rules and thresholds
Prices: normalise symbols; parse two date formats; blank volume stays unknown; duplicate (symbol, date) keeps the last row; a close over 20x from the median is rescaled by 100 or 1,000 if it lands in 0.3x to 3x; swap high/low; drop rows with an unchanged close or zero volume.

Posts: repeated `post_id` keeps the first; blank timestamps are removed (no day can be assigned); a near-duplicate has the same normalised text and coin set as the previous occurrence within 15 minutes; bot-like means age under 60 days and under 150 followers; only `en` posts are scored.

Scorer: intensifier or dampener immediately before; negator within two tokens; label thresholds are +1 and -1. Sixteen slang and emoji entries were added.

## Counts
| Item | Count |
|---|---:|
| Raw price rows | 4,341 |
| Duplicates removed | 30 |
| Unit errors fixed / dropped | 7 / 0 |
| High/low swapped | 8 |
| Stale rows dropped | 11 |
| Clean price rows | 4,300 |
| Raw posts | 33,904 |
| Repeated post_id removed | 501 |
| Blank timestamp removed | 12 |
| Near-duplicates removed | 977 |
| Clean posts | 32,414 |
| Bot-like posts | 3,747 |
| English posts | 27,556 |

Lexicon coverage of English posts rose from 53.9% to 70.7%. Labels: 10,656 positive, 8,789 neutral, 8,111 negative.

## Written interpretations
They are in the notebook's Markdown cells.

## Data note
All data is synthetic, made by the program team's seeded generator. No result is a finding about the real crypto market, and nothing here is investment advice.
