# Chapter 11 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.11.0`: a promise (SLO) the bank can measure, with alarms that fire before customers notice |
| **Block added** | Picture: the **Health Monitor** · Plain words: every teller reports pulse and speed; a monitor compares them to the promise · Real terms: **metrics, Prometheus, Grafana, traces (OpenTelemetry), SLI/SLO, burn-rate alerts** |
| **Where it lives** | Beside the apartment building on the [course map](../../COURSE_MAP.md) · `chapter-11-monitoring/` |

## You-do checklist
1. `make local` → open Grafana's dashboard and Jaeger.
2. `make break` → `make alerts` shows `FraudApiErrorBudgetFastBurn` → `make fix`.
3. `make check` → `5` promtool scenarios `SUCCESS`, `Stage 2 checks: GREEN`.
4. (Platform up) `make build ship test`.
5. (Stage 4) `make harden drill` → `make alerts-cloud` → `make undrill`.
6. `make down`, `make local-down`.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make break` then `make alerts` | `firing FraudApiErrorBudgetFastBurn` within ~3 minutes |
| 2 | `make check` | `30 passed`, promtool `SUCCESS`, `Stage 2 checks: GREEN` |
| 3 | `make test` | `Prometheus is collecting metrics-api` and the rules listed |
| 4 | `make drill` then `make alerts-cloud` | `firing FraudApiErrorBudgetFastBurn` |

## Stuck? cards
| Error | Fix |
|---|---|
| Grafana panels say *No data* | Prometheus **Status → Targets**: `metrics-api` must be UP. Wait 30 s after `make local`. |
| `rules.generated.yaml is out of date` | You edited `slo-rules.yaml`. Run `make rules`. |

## Recall question (opens Chapter 12)
*Your alarm fires at 3 a.m. Which of the runbook's first steps could a robot do safely by itself,
and which should always wait for a human?*

## Tiny next step (under 5 minutes)
In `stage-2-cloud-ready/tests/slo-rules.test.yaml`, change scenario 4's error series from
`0+4x70` to `0+2x70` (2%) and run `make check`. Why does the slow-burn alert no longer fire?
(2% < 6 × 0.5% = 3%.) Put it back.
