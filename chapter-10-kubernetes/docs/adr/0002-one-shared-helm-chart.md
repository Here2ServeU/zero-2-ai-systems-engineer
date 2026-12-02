# ADR 0002: One shared Helm chart, one values file per stage

**Status:** Accepted · **Chapter:** 10 (used by 11–18)

## Decision
Every chapter installs `helm/zero2ai-app` with its own values. Values are layered:
`stage-2-cloud-ready/values.yaml` → `stage-3-ship/aws/values.yaml` → `stage-4-harden/values.yaml`
(→ `values-prod.yaml`). The chart is secure by default (non-root, read-only root filesystem, no
Linux capabilities, no service-account token unless asked for) and production features
(HPA, PDB, zone spread, NetworkPolicy, Ingress, ServiceMonitor, PrometheusRule, ExternalSecret)
are switches.

## Why
Learners read one template set once. A security fix in the chart reaches every chapter.
`scripts/validate-chart.sh` renders every chapter's values in CI, so a chart change can't
silently break a later chapter.

## Consequences
- Chart changes must stay backward-compatible (new keys default to the old behaviour). Example:
  `probes.readinessPath` (empty = same as `probes.path`) was added for Chapter 09's `/ready`.
