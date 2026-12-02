# ADR 0003: A CronJob with `concurrencyPolicy: Forbid` instead of a long-running guard

**Status:** Accepted · **Chapter:** 12

## Context
A long-running controller with several copies needs **leader election** so only one acts.

## Decision
Run the guard as a CronJob every 2–5 minutes with `concurrencyPolicy: Forbid` and
`backoffLimit: 0`. Kubernetes guarantees at most one run at a time, and each run is short.

## Consequences
- No leader-election code to get wrong. A failed run is a failed Job, which the
  `AIOpsWatcherFailing` alert watches; a missing schedule fires `AIOpsWatcherNotRunning`.
- Reaction time is the schedule (2 minutes in Stage 4), which is fine for capacity trends; it is
  not a replacement for the HPA's 15-second loop.
