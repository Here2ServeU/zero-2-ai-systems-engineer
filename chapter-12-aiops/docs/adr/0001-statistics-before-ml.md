# ADR 0001: Simple statistics (z-score + trend) before machine learning

**Status:** Accepted · **Chapter:** 12

## Decision
The guard flags a **recent spike** (a reading more than 2 standard deviations from the window's
mean, in the last 3 readings) or a **steady climb** (slope of a straight-line fit above 1.5 units
per reading), on two signals.

## Why
Explainable in one sentence, testable with made-up numbers, no training data needed. Every
warning says *why* ("CPU trend up: +6.9 per reading"), which a human must be able to check at 3 a.m.

## Consequences
- Seasonal patterns (busy every Monday 9 a.m.) look like trends. A team would add seasonality-aware
  models (or the cloud's anomaly detection) once this baseline proves useful.
- A spike that already passed is ignored on purpose (only the last 3 readings count).
