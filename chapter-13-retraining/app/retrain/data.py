"""Transactions for the weather station: the world the model learned, and the world today.

The fraud API (Chapter 09) scores seven features. This module makes labelled
transactions with those same seven columns, for two "worlds":

- ``baseline``: what the bank saw when the model was trained. Fraud is mostly
  big, unusual purchases late at night.
- ``shifted``: months later. Prices went up, shops got busier, and fraudsters
  changed tactics: they now test stolen cards with many tiny daytime purchases
  at busy merchants ("card testing"). The old model has never seen that.

Everything is seeded, so the same call always gives the same rows. In a real
bank these rows come from the transaction warehouse with labels from
chargebacks; ``load()`` also reads a CSV or Parquet export for that case.
"""

from __future__ import annotations

import hashlib
from pathlib import Path

import numpy as np
import pandas as pd

FEATURES = [
    "amount",
    "hour",
    "is_weekend",
    "amount_vs_avg",
    "is_large_txn",
    "is_late_night",
    "merch_txn_ct",
]
LABEL = "is_fraud"
WORLDS = ("baseline", "shifted")


def _legit(rng: np.random.Generator, rows: int, price_level: float, busy: float) -> pd.DataFrame:
    amount = rng.lognormal(mean=4.3, sigma=0.8, size=rows) * price_level
    hour = rng.choice(24, size=rows, p=_day_curve())
    return pd.DataFrame(
        {
            "amount": amount,
            "hour": hour,
            "is_weekend": (rng.random(rows) < 2 / 7).astype(int),
            "amount_vs_avg": rng.lognormal(mean=0.0, sigma=0.35, size=rows),
            "merch_txn_ct": rng.poisson(lam=busy, size=rows) + 1,
            LABEL: 0,
        }
    )


def _late_night_big(rng: np.random.Generator, rows: int, price_level: float) -> pd.DataFrame:
    """The fraud pattern the first model learned: big, unusual, 00:00-04:59."""
    return pd.DataFrame(
        {
            "amount": rng.uniform(400, 2500, rows) * price_level,
            "hour": rng.integers(0, 5, rows),
            "is_weekend": (rng.random(rows) < 0.5).astype(int),
            "amount_vs_avg": rng.uniform(2.2, 6.0, rows),
            "merch_txn_ct": rng.poisson(lam=8, size=rows) + 1,
            LABEL: 1,
        }
    )


def _card_testing(rng: np.random.Generator, rows: int) -> pd.DataFrame:
    """The new pattern: tiny daytime purchases at very busy merchants."""
    return pd.DataFrame(
        {
            "amount": rng.uniform(0.5, 12.0, rows),
            "hour": rng.integers(9, 19, rows),
            "is_weekend": (rng.random(rows) < 2 / 7).astype(int),
            "amount_vs_avg": rng.uniform(0.02, 0.3, rows),
            "merch_txn_ct": rng.integers(70, 160, rows),
            LABEL: 1,
        }
    )


def _day_curve() -> np.ndarray:
    """Most legitimate shopping happens in the day; a little at night."""
    weights = np.array([1, 1, 1, 1, 1, 2, 4, 6, 8, 9, 9, 9, 10, 10, 9, 9, 9, 10, 10, 9, 7, 5, 3, 2])
    return weights / weights.sum()


def make_transactions(world: str = "baseline", rows: int = 4000, seed: int = 7) -> pd.DataFrame:
    """Labelled transactions with the fraud API's seven features plus ``is_fraud``."""
    if world not in WORLDS:
        raise ValueError(f"world must be one of {WORLDS}, got {world!r}")
    rng = np.random.default_rng(seed)
    price, busy = (1.0, 20) if world == "baseline" else (1.45, 26)
    if world == "baseline":
        patterns = [_late_night_big(rng, int(rows * 0.04), price_level=price)]
    else:
        patterns = [
            _late_night_big(rng, int(rows * 0.01), price_level=price),
            _card_testing(rng, int(rows * 0.04)),
        ]
    # A few frauds look exactly like normal shopping. No model catches these,
    # which is why recall is never a perfect 1.0 on real data.
    hidden = _legit(rng, int(rows * 0.004), price_level=price, busy=busy).assign(**{LABEL: 1})
    fraud = pd.concat([*patterns, hidden], ignore_index=True)
    legit = _legit(rng, rows - len(fraud), price_level=price, busy=busy)
    df = pd.concat([legit, fraud], ignore_index=True)
    df["amount"] = df["amount"].round(2)
    df["amount_vs_avg"] = df["amount_vs_avg"].round(3)
    df["is_large_txn"] = (df["amount"] > 500).astype(int)
    df["is_late_night"] = (df["hour"] < 5).astype(int)
    # Shuffle so fraud rows aren't all at the end (matters for train/test splits).
    df = df.sample(frac=1.0, random_state=seed).reset_index(drop=True)
    return df[[*FEATURES, LABEL]]


def load(source: str, rows: int = 4000, seed: int = 7) -> pd.DataFrame:
    """``synthetic:<world>`` makes rows; anything else is a CSV or Parquet path."""
    if source.startswith("synthetic:"):
        return make_transactions(source.split(":", 1)[1], rows=rows, seed=seed)
    path = Path(source)
    df = pd.read_parquet(path) if path.suffix == ".parquet" else pd.read_csv(path)
    missing = [c for c in [*FEATURES, LABEL] if c not in df.columns]
    if missing:
        raise ValueError(f"{source} is missing columns: {missing}")
    return df[[*FEATURES, LABEL]]


def fingerprint(df: pd.DataFrame) -> str:
    """A short, stable ID for exactly these rows (lineage: which data made which model)."""
    digest = hashlib.sha256(pd.util.hash_pandas_object(df, index=False).values.tobytes())
    return digest.hexdigest()[:16]
