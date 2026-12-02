"""The night guard's brain: spot trouble coming, from two lists of numbers.

Pure functions, no network, no printing, so they're easy to test.

  detect_anomaly   "this reading is far from normal"  (z-score)
  analyze_trend    "the numbers keep climbing"         (slope of a straight-line fit)
  assess           combines both, for two signals, into STABLE or WARNING
"""

from __future__ import annotations

from dataclasses import dataclass, field

import numpy as np


@dataclass(frozen=True)
class Anomaly:
    index: int
    value: float
    zscore: float


@dataclass(frozen=True)
class Assessment:
    status: str  # "STABLE" or "WARNING"
    warnings: list[str] = field(default_factory=list)

    @property
    def warning(self) -> bool:
        return self.status == "WARNING"


def detect_anomaly(values: list[float], threshold: float = 2.0) -> list[Anomaly]:
    """Readings more than `threshold` standard deviations from the mean."""
    if len(values) < 3:
        return []
    data = np.asarray(values, dtype=float)
    std = float(np.std(data)) or 0.001  # all equal: nothing is unusual
    mean = float(np.mean(data))
    return [
        Anomaly(i, float(v), abs(float(v) - mean) / std)
        for i, v in enumerate(data)
        if abs(float(v) - mean) / std > threshold
    ]


def analyze_trend(values: list[float]) -> float:
    """Average change per reading (the slope of the best straight line)."""
    if len(values) < 3:
        return 0.0
    x = np.arange(len(values))
    return float(np.polyfit(x, np.asarray(values, dtype=float), 1)[0])


def assess(
    signal_a: list[float],
    signal_b: list[float],
    names: tuple[str, str] = ("CPU", "Memory"),
    trend_limit: float = 1.5,
    only_recent: int = 3,
) -> Assessment:
    """WARNING if either signal has a RECENT spike or keeps climbing.

    Only spikes in the last `only_recent` readings count: a spike an hour ago
    that already passed is history, not trouble coming.
    """
    warnings: list[str] = []
    for name, values in zip(names, (signal_a, signal_b), strict=True):
        recent = [a for a in detect_anomaly(values) if a.index >= len(values) - only_recent]
        if recent:
            warnings.append(f"{name} spike: {recent[-1].value:.1f} (z={recent[-1].zscore:.1f})")
        slope = analyze_trend(values)
        if slope > trend_limit:
            warnings.append(f"{name} trend up: +{slope:.1f} per reading")
    return Assessment("WARNING" if warnings else "STABLE", warnings)
