# ADR 0001: Dashboards are generated from Python and loaded read-only

**Status:** Accepted · **Chapter:** 15

## Decision
Dashboards are written in `app/control_room/` (a ~150-line builder plus the dashboard
definitions), generated into `stage-2-cloud-ready/dashboards/*.json`, committed, and loaded by
Grafana **from files** (laptop) or **from labelled ConfigMaps** (cluster). Grafana can't save
changes made on screen (`editable: false`, `allowUiUpdates: false`).

## Why
- A dashboard clicked together in the UI lives in one Grafana's database: no review, no history,
  gone when the pod restarts (the dev platform's Grafana has no disk).
- Code can be **tested**: every query is checked against a catalog of metrics the course really
  produces (a typo fails `make check` instead of showing "No data" during an incident), every
  query's PromQL syntax is checked by `promtool`, and the layout is checked for overlaps.
- Shared constants (SLO numbers from Chapter 11) live in one place.

## Alternatives considered
| Option | Why not (here) |
|---|---|
| Hand-written JSON | Thousands of lines, copy-paste between panels, no tests |
| Grafonnet (Jsonnet) | The standard for big teams; one more language to learn for a beginner course |
| Grafana's Terraform provider | Good for managed Grafana; needs Grafana credentials in Terraform state |
| `grafanalib` (Python) | Close to this; a dependency for something 150 lines can do |

## Consequences
- After editing the Python you must run `make dashboards`; a test fails if the committed JSON is
  stale, so CI catches a forgotten step.
- People who want to experiment can still **Save As** a copy in their own folder; the official
  dashboards stay as Git says.
