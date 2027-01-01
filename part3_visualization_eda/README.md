# Part 3: Visualisation, EDA and business thinking
## Install and run
```
pip install -r requirements.txt
jupyter notebook part3_eda.ipynb
```
Then choose *Restart and run all*, with this folder as the working directory. In Google Colab, upload this folder's files (keeping the same sub-folders) before running.

`panel.py` rebuilds the panel. Charts are saved in `charts/`. Every chart interpretation and the limitations are in the notebook's Markdown cells. The sensitivity table and memo are also below.

## Sensitivity
```
variant                                                      
baseline (extended, no bots, min 3)  3237      0.2401  0.0468
starter lexicon                      3237      0.2203  0.0491
bots kept                            3303      0.1915  0.0335
min 1 post                           4055      0.2061  0.0429
min 5 posts                          2153      0.2841  0.0723
min 10 posts                          627      0.3869  0.1273
```
The post threshold matters most, then bot removal; the lexicon matters little. The same-day link stays several times the lead in every variant.

## Business memo

**To:** Head of Research  
**Question:** Does social mood lead price in our coins?

**What we can conclude.** In this data, mood mainly follows price. Sentiment correlates 0.28 with the previous day's return and 0.24 with the same day's, but only 0.05 with the next day's (95% interval 0.01 to 0.09). That lead explains about 0.2% of next-day variation.

**What we cannot conclude.** We cannot say mood causes price moves or that this can be traded. No costs were tested, per-coin samples are small (only BTC's interval excludes zero), many lags and settings were examined, results vary by post threshold and period, and the data is synthetic.

**Next step.** Fix the rules now, then test them once on new data, using only posts available before a stated cut-off time.

**Look-ahead.** Sentiment for day t uses only posts dated day t (UTC), and is compared with the return from that day's close to the next. Returns require consecutive days. Full-sample volatility regimes are used only for description. The lexicon additions and thresholds were chosen while viewing the whole sample, so this is not an out-of-sample test.

## Data note
All data is synthetic, made by the program team's seeded generator. No result is a finding about the real crypto market, and nothing here is investment advice.
