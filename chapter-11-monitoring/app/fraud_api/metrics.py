"""The teller's vital signs, in Prometheus format, at /metrics.

The four "golden signals" every service should report:
  traffic     http_requests_total            (how many requests)
  errors      http_requests_total{status=5xx} (how many failed)
  latency     http_request_duration_seconds  (how long they took, as a histogram)
  saturation  CPU and memory, which Kubernetes measures for us (Chapter 12 reads them)

Plus one business signal: fraud_predictions_total{label="FRAUD"|"LEGIT"}.

Gunicorn runs several worker processes. Each keeps its own counters, so in
production we use prometheus_client's multiprocess mode: every worker writes
its numbers to files in PROMETHEUS_MULTIPROC_DIR, and /metrics adds them up.
"""

from __future__ import annotations

import os

from prometheus_client import (
    CONTENT_TYPE_LATEST,
    REGISTRY,
    CollectorRegistry,
    Counter,
    Gauge,
    Histogram,
    generate_latest,
    multiprocess,
)

# Buckets chosen around the SLO threshold (0.3 s), so "fast enough?" is exact.
LATENCY_BUCKETS = (0.01, 0.025, 0.05, 0.1, 0.2, 0.3, 0.5, 1.0, 2.5, 5.0)

HTTP_REQUESTS = Counter(
    "http_requests_total",
    "HTTP requests, by method, route template and status code.",
    ["method", "route", "status"],
)
HTTP_LATENCY = Histogram(
    "http_request_duration_seconds",
    "Time to answer an HTTP request, by route template.",
    ["method", "route"],
    buckets=LATENCY_BUCKETS,
)
PREDICTIONS = Counter(
    "fraud_predictions_total",
    "Predictions made, by label.",
    ["label"],
)
MODEL_INFO = Gauge(
    "fraud_model_info",
    "Always 1; the labels say which model and app version are running.",
    ["model_version", "app_version"],
    multiprocess_mode="max",  # one series, not one per worker
)


def route_of(rule: str | None) -> str:
    """Use the route TEMPLATE (e.g. /predict), never the raw path.

    Raw paths let anyone create unlimited label values (/x1, /x2, ...), which
    can exhaust Prometheus's memory. Unknown paths share one label.
    """
    return rule or "unmatched"


def render() -> tuple[bytes, str]:
    """The /metrics response body and content type."""
    if os.environ.get("PROMETHEUS_MULTIPROC_DIR"):
        registry = CollectorRegistry()
        multiprocess.MultiProcessCollector(registry)
    else:
        registry = REGISTRY
    return generate_latest(registry), CONTENT_TYPE_LATEST
