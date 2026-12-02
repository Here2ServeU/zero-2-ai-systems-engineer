"""Promotion gates: the checklist a new model must pass before it serves customers.

Every gate returns a plain yes/no with a reason, so a person reading the run
in MLflow can see exactly why a model was promoted or rejected.
"""

from __future__ import annotations

from dataclasses import asdict, dataclass

import pandas as pd

from .data import FEATURES, LABEL


@dataclass(frozen=True)
class Thresholds:
    min_rows: int = 1000
    min_fraud_share: float = 0.005  # below this the labels are probably broken
    max_fraud_share: float = 0.30  # above this too
    min_recall: float = 0.70  # catch at least 7 in 10 frauds
    min_precision: float = 0.30  # at least 3 in 10 alarms are real fraud
    max_recall_loss: float = 0.0  # never worse than today's champion on today's data


@dataclass
class Gate:
    name: str
    passed: bool
    reason: str


def data_gates(df: pd.DataFrame, t: Thresholds) -> list[Gate]:
    share = float(df[LABEL].mean()) if len(df) else 0.0
    nulls = int(df[FEATURES].isna().sum().sum())
    return [
        Gate("enough_rows", len(df) >= t.min_rows, f"{len(df)} rows (need {t.min_rows}+)"),
        Gate(
            "labels_look_sane",
            t.min_fraud_share <= share <= t.max_fraud_share,
            f"fraud share {share:.3f} (allowed {t.min_fraud_share}-{t.max_fraud_share})",
        ),
        Gate("no_missing_values", nulls == 0, f"{nulls} missing values"),
    ]


def model_gates(
    challenger: dict[str, float], champion: dict[str, float] | None, t: Thresholds
) -> list[Gate]:
    gates = [
        Gate(
            "recall_floor",
            challenger["recall"] >= t.min_recall,
            f"recall {challenger['recall']:.3f} (need {t.min_recall}+)",
        ),
        Gate(
            "precision_floor",
            challenger["precision"] >= t.min_precision,
            f"precision {challenger['precision']:.3f} (need {t.min_precision}+)",
        ),
    ]
    if champion is None:
        gates.append(Gate("beats_champion", True, "no champion yet: first model"))
    else:
        floor = champion["recall"] - t.max_recall_loss
        gates.append(
            Gate(
                "beats_champion",
                challenger["recall"] >= floor,
                f"recall {challenger['recall']:.3f} vs champion {champion['recall']:.3f} "
                f"on the same rows",
            )
        )
    return gates


def all_passed(gates: list[Gate]) -> bool:
    return all(g.passed for g in gates)


def as_dicts(gates: list[Gate]) -> list[dict]:
    return [asdict(g) for g in gates]
