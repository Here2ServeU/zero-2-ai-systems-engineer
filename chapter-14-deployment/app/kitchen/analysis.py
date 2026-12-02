"""Is the new version healthy? The same questions Argo Rollouts asks in Stage 4.

Three possible answers for each check, never just two:

- ``pass``          enough customers tried it and it was healthy
- ``fail``          enough customers tried it and it broke the promise (SLO)
- ``inconclusive``  too few customers yet: we don't know, so we don't promote

The thresholds come from Chapter 11's SLO: 99.5% of /predict calls succeed,
and they answer in under 0.3 s.
"""

from __future__ import annotations

import math
from dataclasses import dataclass

PASS, FAIL, INCONCLUSIVE = "pass", "fail", "inconclusive"


@dataclass(frozen=True)
class Thresholds:
    # 1% errors over a minute: twice the SLO's 0.5%, so one unlucky request
    # doesn't stop a good release, while a broken one stops at the first check.
    max_error_ratio: float = 0.01
    max_p95_seconds: float = 0.3
    min_requests: int = 20


@dataclass(frozen=True)
class Measurement:
    requests: float
    errors: float
    p95_seconds: float  # NaN when there were no requests

    @property
    def error_ratio(self) -> float:
        return self.errors / self.requests if self.requests else math.nan


@dataclass(frozen=True)
class Verdict:
    result: str
    reason: str


def judge(m: Measurement, t: Thresholds) -> Verdict:
    if m.requests < t.min_requests:
        return Verdict(INCONCLUSIVE, f"only {m.requests:.0f} requests (need {t.min_requests}+)")
    problems = []
    if m.error_ratio > t.max_error_ratio:
        problems.append(f"errors {m.error_ratio:.1%} > {t.max_error_ratio:.1%}")
    if not math.isnan(m.p95_seconds) and m.p95_seconds > t.max_p95_seconds:
        problems.append(f"p95 {m.p95_seconds:.3f}s > {t.max_p95_seconds}s")
    if problems:
        return Verdict(FAIL, "; ".join(problems))
    p95 = "n/a" if math.isnan(m.p95_seconds) else f"{m.p95_seconds:.3f}s"
    return Verdict(PASS, f"{m.requests:.0f} requests, errors {m.error_ratio:.1%}, p95 {p95}")
