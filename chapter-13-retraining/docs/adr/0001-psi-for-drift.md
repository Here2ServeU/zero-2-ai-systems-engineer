# ADR 0001: PSI decides drift; the KS test is shown for context

**Status:** Accepted · **Chapter:** 13

## Decision
For every feature, compare today's data with the data the **champion** was trained on, using the
**Population Stability Index** (10 buckets cut at the reference's quantiles; one bucket per value
for flags and other features with few values). A feature at **PSI ≥ 0.2** has drifted and triggers
a retrain; **0.1–0.2** is logged as "watch". The KS test's statistic and p-value are recorded next
to it but don't decide anything.

## Why
- PSI's scale doesn't depend on sample size. The KS p-value does: with thousands of rows, even a
  harmless shift gets p < 0.05, so a KS-only rule retrains every week.
- PSI's 0.1 / 0.2 rule of thumb has been used on bank credit models for decades, so risk reviewers
  already know how to read it.
- It needs **no labels**. Drift shows up the day the data changes; labels (chargebacks) arrive
  weeks later.

## Consequences
- The reference moves: after a promotion, the new champion's training data becomes "normal"
  (stored as the `training_data` tag on the model version). Without this the job would retrain
  every week forever after the first storm.
- PSI looks at one feature at a time. A change in how features combine (same amounts, same hours,
  but fraud moves between them) isn't drift by PSI; only labels catch it. That's why the gates
  also compare the champion and the challenger **on the same new labelled rows**.
- `FORCE_RETRAIN=true` exists for the cases PSI can't see.
