"""The fraud model from Chapters 03-06, unchanged in behaviour.

It trains a small decision tree on synthetic data when the app starts. The
seed makes training deterministic, so tests always see the same model.
"""

from __future__ import annotations

import numpy as np
import pandas as pd
from sklearn.model_selection import train_test_split
from sklearn.tree import DecisionTreeClassifier

MODEL_VERSION = "v1.0.0"
FEATURES = [
    "amount",
    "hour",
    "is_weekend",
    "amount_vs_avg",
    "is_large_txn",
    "is_late_night",
    "merch_txn_ct",
]


def train_model(seed: int = 42, rows: int = 2000) -> DecisionTreeClassifier:
    rng = np.random.default_rng(seed)
    df = pd.DataFrame(
        {
            "amount": rng.exponential(200, rows),
            "hour": rng.integers(0, 24, rows),
            "is_weekend": rng.integers(0, 2, rows),
            "amount_vs_avg": rng.uniform(0.5, 3, rows),
            "is_large_txn": (rng.random(rows) > 0.9).astype(int),
            "is_late_night": (rng.random(rows) > 0.85).astype(int),
            "merch_txn_ct": rng.integers(1, 100, rows),
            "is_fraud": (rng.random(rows) < 0.05).astype(int),
        }
    )
    x_train, _, y_train, _ = train_test_split(
        df[FEATURES], df["is_fraud"], test_size=0.2, random_state=seed
    )
    model = DecisionTreeClassifier(max_depth=6, random_state=seed)
    model.fit(x_train, y_train)
    return model


def predict_one(model: DecisionTreeClassifier, data: dict) -> dict:
    row = pd.DataFrame([[data[f] for f in FEATURES]], columns=FEATURES)
    prediction = int(model.predict(row)[0])
    confidence = float(max(model.predict_proba(row)[0]))
    return {
        "prediction": prediction,
        "label": "FRAUD" if prediction == 1 else "LEGIT",
        "confidence": round(confidence, 4),
        "model_version": MODEL_VERSION,
    }
