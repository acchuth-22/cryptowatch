"""Rebuilds the coin x day panel (same rules as Part 2). Options drive the sensitivity tests."""
import re
from pathlib import Path
import numpy as np
import pandas as pd

DATA = Path("data")
COLS = ["open", "high", "low", "close"]
SYMBOLS = pd.read_csv(DATA / "coins.csv").symbol.tolist()
SLANG = {"🚀": 2, "moon": 2, "mooning": 2, "lfg": 2, "wagmi": 2, "pumping": 2, "ath": 2, "hodling": 1,
         "ngmi": -2, "liquidated": -2, "fud": -2, "dumping": -2, "bagholder": -2,
         "rekt": -3, "rugged": -3, "capitulation": -3}
TOKEN_RE = re.compile(r"[a-z]+(?:'[a-z]+)?|[\U0001F300-\U0001FAFF\u2600-\u27BF]")


def load_prices():
    p = pd.read_csv(DATA / "prices_daily.csv")
    p["symbol"] = p.symbol.str.strip().str.upper().str.replace("-USD", "", regex=False)
    p["date"] = pd.to_datetime(p.date, format="mixed")
    p = p.drop_duplicates(["symbol", "date"], keep="last").sort_values(["symbol", "date"]).reset_index(drop=True)
    ratio = p.close / p.groupby("symbol").close.transform("median")
    bad = (ratio > 20) | (ratio < 1 / 20)
    factor = pd.Series(np.nan, index=p.index)
    for f in (100, 1000, 0.01, 0.001):
        factor = factor.mask(bad & factor.isna() & (ratio / f).between(0.3, 3), f)
    p.loc[factor.notna(), COLS] = p.loc[factor.notna(), COLS].div(factor.dropna(), axis=0)
    p = p[~(bad & factor.isna())]
    swap = p.high < p.low
    p.loc[swap, ["high", "low"]] = p.loc[swap, ["low", "high"]].to_numpy()
    stale = (p.close == p.groupby("symbol").close.shift()) | (p.volume_usd == 0)
    return p[~stale].reset_index(drop=True)


def score_text(text, lex, mods):
    tokens, total = TOKEN_RE.findall(text.lower()), 0.0
    for i, tok in enumerate(tokens):
        if tok not in lex:
            continue
        value = lex[tok]
        if i and mods.get(tokens[i - 1], ("",))[0] in ("intensifier", "dampener"):
            value *= mods[tokens[i - 1]][1]
        if any(mods.get(t, ("",))[0] == "negator" for t in tokens[max(0, i - 2):i]):
            value = -value
        total += value
    return total


def parse_mentions(text):
    parts = (x.strip().lstrip("$").upper() for x in re.split(r"[,;]", text))
    return list(dict.fromkeys(x for x in parts if x in SYMBOLS))


def load_posts():
    """English posts after the exact- and near-duplicate rules, with the bot flag."""
    posts = pd.read_csv(DATA / "posts.csv", dtype=str, keep_default_na=False)
    posts["language"] = posts.language.str.strip().str.lower()
    posts["ts"] = pd.to_datetime(posts.timestamp_utc.replace("", None), format="mixed", utc=True).dt.tz_localize(None)
    posts["coins"] = posts.coin_mentions.map(parse_mentions)
    posts = posts.drop_duplicates("post_id", keep="first").dropna(subset=["ts"]).sort_values("ts", kind="stable")
    posts["norm"] = posts.text.str.lower().str.split().str.join(" ")
    posts["coin_key"] = posts.coins.map(lambda c: ",".join(sorted(c)))
    near = posts.groupby(["norm", "coin_key"]).ts.diff() <= pd.Timedelta("15min")
    posts = posts[~near].copy()
    posts["is_bot"] = (posts.account_age_days.astype(int) < 60) & (posts.followers.astype(int) < 150)
    return posts[posts.language == "en"].copy()


def build(posts=None, starter=False, keep_bots=False, min_posts=3):
    posts = (load_posts() if posts is None else posts).copy()
    lex = pd.read_csv(DATA / "sentiment_lexicon.csv").set_index("word").score.astype(float).to_dict()
    if not starter:
        lex.update(SLANG)
    mods = {r.word: (r.type, r.factor) for r in pd.read_csv(DATA / "modifiers.csv").itertuples()}
    raw = posts.text.map(lambda t: score_text(t, lex, mods))
    posts["compound"] = raw / (raw.abs() + 3)
    if not keep_bots:
        posts = posts[~posts.is_bot]
    long = posts.explode("coins").rename(columns={"coins": "symbol"}).dropna(subset=["symbol"])
    long["date"] = long.ts.dt.normalize()
    long["half"] = np.where(long.ts.dt.hour < 12, "early", "late")
    daily = long.groupby(["symbol", "date"]).compound.agg(n_posts="size", avg_score="mean").reset_index()
    half = long.groupby(["symbol", "date", "half"]).compound.mean().unstack().reset_index()
    half = half.rename(columns={"early": "sent_early", "late": "sent_late"})

    calendar = pd.date_range("2025-01-01", "2026-06-30")
    panel = pd.MultiIndex.from_product([SYMBOLS, calendar], names=["symbol", "date"]).to_frame(index=False)
    for table in (load_prices(), daily, half):
        panel = panel.merge(table, on=["symbol", "date"], how="left", validate="one_to_one")
    g = panel.groupby("symbol")
    panel["ret"] = np.log(panel.close / g.close.shift(1))
    panel["ret_next"] = panel.groupby("symbol").ret.shift(-1)
    panel["sent"] = panel.avg_score.where(panel.n_posts >= min_posts)
    panel["vol30"] = panel.groupby("symbol").ret.transform(lambda s: s.rolling(30, min_periods=20).std())
    return panel
