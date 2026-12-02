# ADR 0002: Judge the canary with the SLO's numbers; no data means "a human decides"

**Status:** Accepted · **Chapter:** 14

## Decision
Every 30 seconds from the first step, Prometheus is asked about **canary pods only**, `/predict`
calls only, over the last minute:
- error ratio **≤ 1%** (Chapter 11's SLO allows 0.5%; 2× over a short window tolerates one unlucky
  request but stops a broken release at the first reading);
- p95 latency **≤ 0.3 s** (the SLO's latency line).

One bad reading (`failureLimit: 1`) aborts. No number at all (no traffic, Prometheus down) is
**inconclusive**: after 4 of those the Rollout **pauses** instead of promoting. The laptop
conductor (`app/kitchen/analysis.py`) uses the same numbers; `make check` fails if they drift apart.

## Why
- Releases should be judged by the same promise the business already agreed to (the SLO), not by
  new numbers invented for the release.
- "Not enough data" is not "healthy". Promoting on silence is how a release that never got traffic
  reaches 100%.

## Consequences
- Releases need customers. At night, run `make traffic` (synthetic customers) or the release pauses.
- The canary is judged on its own, not against stable. A problem that hits both (a bad database)
  will stop releases too, which is usually right.
