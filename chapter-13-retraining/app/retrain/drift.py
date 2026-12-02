"""The weather station: has today's data drifted away from what the model learned?

Two plain statistics per feature, no labels needed:

- **PSI** (Population Stability Index): split the reference data into buckets,
  then compare what share of today's rows land in each bucket. 0 = same,
  0.1 = worth a look, 0.2+ = the world has changed. Banks have used it for
  credit models for decades, so risk teams already trust it.
- **KS test** (Kolmogorov-Smirnov): the biggest gap between the two
  distributions, with a p-value. Very sensitive on big samples, so here it is
  reported for context and PSI makes the decision. See docs/adr/0001.
"""

from __future__ import annotations

from dataclasses import asdict, dataclass, field

import numpy as np
import pandas as pd
from scipy import stats

EPS = 1e-4  # an empty bucket would make log(0); a tiny floor keeps PSI finite


@dataclass
class FeatureDrift:
    feature: str
    psi: float
    ks_stat: float
    ks_pvalue: float
    level: str  # "stable" | "watch" | "drift"


@dataclass
class DriftReport:
    drifted: bool
    reference_rows: int
    current_rows: int
    psi_watch: float
    psi_drift: float
    features: list[FeatureDrift] = field(default_factory=list)

    @property
    def drifted_features(self) -> list[str]:
        return [f.feature for f in self.features if f.level == "drift"]

    def to_dict(self) -> dict:
        out = asdict(self)
        out["drifted_features"] = self.drifted_features
        return out


def _bucket_shares(ref: pd.Series, cur: pd.Series, bins: int) -> tuple[np.ndarray, np.ndarray]:
    values = np.unique(ref.dropna())
    if len(values) <= bins:
        # Few distinct values (yes/no flags, hours): one bucket per value.
        ref_share = ref.value_counts(normalize=True).reindex(values, fill_value=0).to_numpy()
        cur_share = cur.value_counts(normalize=True).reindex(values, fill_value=0).to_numpy()
        # Values never seen in the reference still count as change.
        unseen = 1.0 - cur_share.sum()
        if unseen > 0:
            ref_share = np.append(ref_share, 0.0)
            cur_share = np.append(cur_share, unseen)
        return ref_share, cur_share
    # Many values: equal-sized buckets cut at the reference's quantiles.
    edges = np.unique(np.quantile(ref, np.linspace(0, 1, bins + 1)))
    edges[0], edges[-1] = -np.inf, np.inf
    ref_share = np.histogram(ref, edges)[0] / len(ref)
    cur_share = np.histogram(cur, edges)[0] / len(cur)
    return ref_share, cur_share


def psi(reference: pd.Series, current: pd.Series, bins: int = 10) -> float:
    ref_share, cur_share = _bucket_shares(reference, current, bins)
    ref_share = np.clip(ref_share, EPS, None)
    cur_share = np.clip(cur_share, EPS, None)
    return float(np.sum((cur_share - ref_share) * np.log(cur_share / ref_share)))


def check(
    reference: pd.DataFrame,
    current: pd.DataFrame,
    features: list[str],
    psi_watch: float = 0.1,
    psi_drift: float = 0.2,
) -> DriftReport:
    """Compare every feature; the data has drifted if any feature reaches ``psi_drift``."""
    if psi_watch >= psi_drift:
        raise ValueError("psi_watch must be below psi_drift")
    results = []
    for name in features:
        value = psi(reference[name], current[name])
        ks = stats.ks_2samp(reference[name], current[name], method="asymp")
        level = "drift" if value >= psi_drift else "watch" if value >= psi_watch else "stable"
        results.append(
            FeatureDrift(
                feature=name,
                psi=round(value, 4),
                ks_stat=round(float(ks.statistic), 4),
                ks_pvalue=float(f"{ks.pvalue:.4g}"),
                level=level,
            )
        )
    return DriftReport(
        drifted=any(r.level == "drift" for r in results),
        reference_rows=len(reference),
        current_rows=len(current),
        psi_watch=psi_watch,
        psi_drift=psi_drift,
        features=results,
    )
