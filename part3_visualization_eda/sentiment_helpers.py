"""Self-contained Part 2 helper module (copied from Part 1 so Part 2 is standalone)."""
import re

TOKEN_RE = re.compile(r"[a-zA-Z0-9']+|[^\w\s]")

SLANG_EXTENSIONS: dict[str, float] = {
    "wagmi": 2.0,
    "ngmi": -2.0,
    "rekt": -2.5,
    "hodl": 1.5,
    "fud": -1.5,
    "fomo": 1.0,
    "moon": 2.0,
    "mooning": 2.5,
    "ath": 2.0,
    "rugged": -3.0,
    "🚀": 2.0,
    "💎": 1.5,
    "📉": -2.0,
    "📈": 2.0,
}


def tokenize(text: str) -> list[str]:
    if not isinstance(text, str) or not text:
        return []
    return [t.lower() for t in TOKEN_RE.findall(text)]


def score_text(
    text: str,
    lex: dict[str, float],
    mods: dict[str, tuple[str, float]],
) -> tuple[float, int]:
    tokens = tokenize(text)
    total = 0.0
    hits = 0
    for i, tok in enumerate(tokens):
        if tok in lex:
            score = lex[tok]
            hits += 1
            if i >= 1 and tokens[i - 1] in mods:
                mtype, factor = mods[tokens[i - 1]]
                if mtype in ("intensifier", "dampener"):
                    score *= factor
            if any(
                tokens[j] in mods and mods[tokens[j]][0] == "negator"
                for j in range(max(0, i - 2), i)
            ):
                score *= -1.0
            total += score
    return total, hits


def label_from_total(total: float) -> str:
    if total >= 1.0:
        return "positive"
    if total <= -1.0:
        return "negative"
    return "neutral"


def compound_score(total: float) -> float:
    return total / (abs(total) + 3.0)


def parse_mentions(raw: str, valid_coins: set[str]) -> list[str]:
    if not isinstance(raw, str) or not raw.strip():
        return []
    tokens = re.split(r"[,;\s]+", raw.strip())
    out: list[str] = []
    seen: set[str] = set()
    for tok in tokens:
        t = tok.strip().lstrip("$").upper()
        if t.endswith("-USD"):
            t = t[:-4]
        if t in valid_coins and t not in seen:
            out.append(t)
            seen.add(t)
    return out
