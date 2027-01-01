"""Load Part 4 CSV tables into SQLite, execute queries.sql, and cross-check against Pandas."""
import csv
import math
import sqlite3
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).parent
DATA_DIR = ROOT / "data"
DB_PATH = ROOT / "cryptowatch.db"


def load_csv_into_table(conn: sqlite3.Connection, csv_path: Path, table: str, columns: list[str]) -> int:
    with csv_path.open("r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        rows = []
        for r in reader:
            vals = [None if r[c] == "" else r[c] for c in columns]
            rows.append(tuple(vals))
    placeholders = ",".join("?" for _ in columns)
    sql = f"INSERT INTO {table} ({','.join(columns)}) VALUES ({placeholders})"
    conn.executemany(sql, rows)
    return len(rows)


def main() -> None:
    if DB_PATH.exists():
        DB_PATH.unlink()
    conn = sqlite3.connect(DB_PATH)
    conn.execute("PRAGMA foreign_keys = ON;")

    schema = (ROOT / "schema.sql").read_text(encoding="utf-8")
    conn.executescript(schema)

    mapping = [
        ("coins", "coins.csv", ["symbol", "name", "category"]),
        ("prices_daily", "prices_daily.csv", ["symbol", "trade_date", "day_no", "open", "high", "low", "close", "volume_usd"]),
        ("daily_sentiment", "daily_sentiment.csv", ["symbol", "trade_date", "day_no", "n_posts", "avg_score", "pos_share", "neg_share", "n_posts_all", "avg_score_all"]),
        ("posts_scored", "posts_scored.csv", ["post_id", "symbol", "post_date", "post_hour", "source", "is_bot", "raw_score", "compound", "label"]),
    ]
    print("=== LOADING TABLES ===")
    for table, fname, cols in mapping:
        fpath = DATA_DIR / fname
        if not fpath.exists():
            raise FileNotFoundError(f"Missing {fpath}. Export CSVs from Part 2 and copy into part4_sql/data/.")
        # Map open/high/low/close -> *_price for prices_daily
        db_cols = [c if table != "prices_daily" else {"open": "open_price", "high": "high_price", "low": "low_price", "close": "close_price"}.get(c, c) for c in cols]
        with fpath.open("r", encoding="utf-8") as f:
            reader = csv.DictReader(f)
            rows = [tuple(None if r[c] == "" else r[c] for c in cols) for r in reader]
        ph = ",".join("?" for _ in db_cols)
        conn.executemany(f"INSERT INTO {table} ({','.join(db_cols)}) VALUES ({ph})", rows)
        cnt = conn.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        print(f"  {table:<16}: {cnt:>6,} rows")

    fk_issues = conn.execute("PRAGMA foreign_key_check;").fetchall()
    print(f"Foreign key violations: {len(fk_issues)}")
    assert len(fk_issues) == 0

    # Execute all queries in queries.sql
    q_text = (ROOT / "queries.sql").read_text(encoding="utf-8")
    statements = [s.strip() for s in q_text.split(";") if s.strip() and not all(line.strip().startswith("--") or not line.strip() for line in s.splitlines())]

    print("\n=== QUERY OUTPUTS ===")
    q11_row = None
    for idx, stmt in enumerate(statements, start=1):
        cur = conn.execute(stmt)
        rows = cur.fetchall()
        cols = [d[0] for d in cur.description] if cur.description else []
        print(f"\n--- Query {idx} ({len(rows)} rows) ---")
        if cols:
            print(" | ".join(cols))
            for r in rows[:12]:
                print(" | ".join(str(v) for v in r))
        if cols == ["n", "mx", "mx2", "my_next", "my_next2", "mxy_next", "my_curr", "my_curr2", "mxy_curr"]:
            q11_row = rows[0]

    # SQL vs Pandas correlation cross-check
    if q11_row:
        n, mx, mx2, my_n, my_n2, mxy_n, my_c, my_c2, mxy_c = q11_row
        r_next_sql = (mxy_n - mx * my_n) / math.sqrt((mx2 - mx * mx) * (my_n2 - my_n * my_n))
        r_curr_sql = (mxy_c - mx * my_c) / math.sqrt((mx2 - mx * mx) * (my_c2 - my_c * my_c))

        p_df = pd.read_csv(DATA_DIR / "prices_daily.csv")
        d_df = pd.read_csv(DATA_DIR / "daily_sentiment.csv")
        m = d_df[d_df["n_posts"] >= 3].merge(p_df[["symbol", "day_no", "close"]], on=["symbol", "day_no"])
        p_next = p_df[["symbol", "day_no", "close"]].assign(day_no=lambda x: x["day_no"] - 1).rename(columns={"close": "close_next"})
        p_prev = p_df[["symbol", "day_no", "close"]].assign(day_no=lambda x: x["day_no"] + 1).rename(columns={"close": "close_prev"})
        m = m.merge(p_next, on=["symbol", "day_no"]).merge(p_prev, on=["symbol", "day_no"])
        m["y_next"] = m["close_next"] / m["close"] - 1.0
        m["y_curr"] = m["close"] / m["close_prev"] - 1.0
        r_next_pd = m["avg_score"].corr(m["y_next"])
        r_curr_pd = m["avg_score"].corr(m["y_curr"])

        print("\n=== SQL vs PANDAS CROSS-CHECK ===")
        print(f"Rows       : SQL={n} | Pandas={len(m)}")
        print(f"r(t, t+1)  : SQL={r_next_sql:.6f} | Pandas={r_next_pd:.6f}")
        print(f"r(t, t)    : SQL={r_curr_sql:.6f} | Pandas={r_curr_pd:.6f}")
        assert n == len(m)
        assert abs(r_next_sql - r_next_pd) < 1e-6
        assert abs(r_curr_sql - r_curr_pd) < 1e-6
        print("Cross-check PASSED!")

    conn.close()


if __name__ == "__main__":
    main()
