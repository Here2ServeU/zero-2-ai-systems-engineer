# ADR 0002: A 99.5% SLO with multi-window burn-rate alerts

**Status:** Accepted · **Chapter:** 11

## Context
"Alert when CPU > 80%" wakes people for things users don't feel, and misses things they do.

## Decision
Two SLIs on `/predict`: **availability** (not 5xx) and **latency** (< 300 ms). One SLO for both:
**99.5% over 30 days** (error budget 0.5%). Alerts fire on **burn rate**, needing both a long and
a short window (Google SRE Workbook, chapter 5):

| Alert | Burn rate | Windows | Means | Severity |
|---|---|---|---|---|
| `FraudApiErrorBudgetFastBurn` | 14.4× | 1 h and 5 m | 2% of the month's budget gone in an hour | page |
| `FraudApiErrorBudgetSlowBurn` | 6× | 6 h and 30 m | budget gone in ~5 days | ticket |
| `FraudApiLatencyBudgetFastBurn` | 14.4× | 1 h and 5 m | slow calls, same rule | page |
| `FraudApiDown` | — | 2 m | no copy reachable | page |

## Why 99.5% and not 99.99%?
A course app on Spot nodes can't honestly promise more. Choosing an SLO you can keep, and
measuring it, is the skill; raising it later is one number.

## Consequences
- Rules live once, in `stage-2-cloud-ready/slo-rules.yaml`, and are **unit-tested** with
  `promtool test rules` (5 scenarios) before they ever reach a cluster.
- The 30-day view needs 30 days of data; the dashboard's "budget left" uses the 6-hour window.
