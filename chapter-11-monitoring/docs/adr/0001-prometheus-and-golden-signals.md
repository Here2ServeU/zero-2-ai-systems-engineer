# ADR 0001: Prometheus metrics for the four golden signals

**Status:** Accepted · **Chapter:** 11

## Decision
The app exposes `/metrics` in Prometheus format: `http_requests_total{method,route,status}`
(traffic, errors), `http_request_duration_seconds` (latency histogram), and
`fraud_predictions_total{label}` (a business signal). Saturation (CPU, memory) comes from
Kubernetes itself (cAdvisor, kube-state-metrics), which Chapter 12 reads.

## Why
Prometheus is the de-facto standard on Kubernetes, runs the same on a laptop and in every cloud
(including their managed versions), and its query language (PromQL) is what SLO rules are written in.

## Consequences
- The app serves metrics on its main port (no second port to secure). The chart's ServiceMonitor
  scrapes the `http` port when `metricsPort` is 0, and the NetworkPolicy lets the `monitoring`
  namespace in.
- Labels use the **route template** (`/predict`), never the raw path, so nobody can create
  unlimited time series (ADR 0003).
