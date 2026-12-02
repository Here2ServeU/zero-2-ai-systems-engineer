# ADR 0002: Promotion through gates, labels (aliases) instead of copies, a human in Stage 4

**Status:** Accepted · **Chapter:** 13

## Decision
1. A new model is registered only if it passes **every** gate: enough rows, sane fraud share, no
   missing values, recall ≥ 0.70, precision ≥ 0.30, and recall **not below the champion's on the
   same held-out rows**.
2. "Which model serves" is an MLflow **alias** (`champion`) on a version of one registered model.
   Promotion moves `champion` and puts `previous` on the old one; rollback swaps them back.
3. Stage 3 promotes automatically. Stage 4 sets `PROMOTE_MODE=approve`: a passing model becomes
   `candidate`, and a person runs `make approve VERSION=n`.
4. A rejected run exits with code **2**, so the Kubernetes Job shows as failed and the
   `RetrainRejectedModel` alert fires. The old champion keeps serving.

## Why
- "Better than nothing" isn't enough at a bank: a new model must be at least as good as today's
  **on today's data**. Comparing on the same rows is the only fair race.
- Aliases are instant and copy nothing, so promotion and rollback are one small API call each, and
  the registry's history shows who moved what, when.
- Model risk rules at banks usually require a named human sign-off before a model changes customer
  decisions. Automatic promotion is fine for learning and low-risk models.

## Consequences
- The serving side (Chapter 14) must deploy **by alias** (`models:/FraudDetectionModel@champion`),
  never by a hard-coded version number.
- An exit code of 2 looks like an error in `kubectl get jobs`. The JSON line says why; the runbook
  explains it.
- The very first model (no champion yet) is promoted directly even in approve mode, because there
  is nothing to compare it with. Its gates still run.
