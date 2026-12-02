"""Train a challenger and score any model on the same held-out rows."""

from __future__ import annotations

import pandas as pd
from sklearn.metrics import f1_score, precision_score, recall_score
from sklearn.model_selection import train_test_split
from sklearn.tree import DecisionTreeClassifier

from .data import FEATURES, LABEL

# Same family and depth as the Chapter 03-09 model, so the API can serve either.
# class_weight="balanced": fraud is ~5% of rows; without it the tree learns to
# say "LEGIT" to almost everything and still looks 95% accurate.
PARAMS = {"max_depth": 6, "class_weight": "balanced", "random_state": 42}


def split(df: pd.DataFrame, seed: int = 42) -> tuple[pd.DataFrame, pd.DataFrame]:
    """80/20 split that keeps the fraud share the same on both sides."""
    train, test = train_test_split(df, test_size=0.2, random_state=seed, stratify=df[LABEL])
    return train, test


def fit(train: pd.DataFrame) -> DecisionTreeClassifier:
    model = DecisionTreeClassifier(**PARAMS)
    model.fit(train[FEATURES], train[LABEL])
    return model


def evaluate(model, test: pd.DataFrame) -> dict[str, float]:
    """Recall: share of real frauds caught. Precision: share of alarms that were real fraud."""
    predicted = model.predict(test[FEATURES])
    actual = test[LABEL]
    return {
        "recall": round(float(recall_score(actual, predicted, zero_division=0)), 4),
        "precision": round(float(precision_score(actual, predicted, zero_division=0)), 4),
        "f1": round(float(f1_score(actual, predicted, zero_division=0)), 4),
    }
