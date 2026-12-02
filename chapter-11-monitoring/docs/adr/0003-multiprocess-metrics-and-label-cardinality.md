# ADR 0003: Multiprocess metrics under gunicorn; bounded labels

**Status:** Accepted · **Chapter:** 11

## Context
Gunicorn runs several worker processes. A normal Prometheus client keeps counters in memory per
process, so `/metrics` would show only the worker that happened to answer (wrong numbers).
The Chapter 11 v1 app avoided this by running one process with a second metrics port.

## Decision
Use `prometheus_client` multiprocess mode: `PROMETHEUS_MULTIPROC_DIR=/tmp/prometheus` (set in the
Dockerfile; `/tmp` is a writable emptyDir in Kubernetes), `on_starting` clears it, `child_exit`
marks dead workers. A test runs two processes and checks `/metrics` adds them up.

## Labels
`route` is the Flask rule (`/predict`), or `unmatched` for unknown paths; `status` is the HTTP
code. A test proves `/does-not-exist-1` never becomes a label.
