"""Where the numbers come from.

PrometheusSource reads real metrics (the laptop Prometheus from Chapter 11,
or the platform's Prometheus in the cloud). The queries depend on where you are:

  SIGNALS=kubernetes  (cloud)  CPU % of request and memory % of limit, per pod
                               (from cAdvisor and kube-state-metrics)
  SIGNALS=app         (laptop) request rate and p95 latency from the app's own /metrics

You can also set SIGNAL_A_QUERY / SIGNAL_B_QUERY (and _NAME) to anything.
"""

from __future__ import annotations

import json
import math
import time
import urllib.parse
import urllib.request


def kubernetes_queries(namespace: str, deployment: str) -> dict[str, tuple[str, str]]:
    pods = f'namespace="{namespace}",pod=~"{deployment}-[a-z0-9]+-[a-z0-9]+"'
    return {
        "a": (
            "CPU %",
            f'100 * sum(rate(container_cpu_usage_seconds_total{{{pods},container!=""}}[2m]))'
            f' / sum(kube_pod_container_resource_requests{{{pods},resource="cpu"}})',
        ),
        "b": (
            "Memory %",
            f'100 * sum(container_memory_working_set_bytes{{{pods},container!=""}})'
            f' / sum(kube_pod_container_resource_limits{{{pods},resource="memory"}})',
        ),
    }


def app_queries(job: str) -> dict[str, tuple[str, str]]:
    return {
        "a": ("Requests/s", f'sum(rate(http_requests_total{{job="{job}",route="/predict"}}[1m]))'),
        "b": (
            "p95 latency ms",
            "1000 * histogram_quantile(0.95, sum by (le) "
            f'(rate(http_request_duration_seconds_bucket{{job="{job}",route="/predict"}}[1m])))',
        ),
    }


class PrometheusSource:
    def __init__(self, url: str, timeout: float = 20.0):
        self.url = url.rstrip("/")
        self.timeout = timeout

    def range(self, query: str, minutes: int = 15, step: int = 60) -> list[float]:
        end = time.time()
        params = urllib.parse.urlencode(
            {"query": query, "start": end - minutes * 60, "end": end, "step": step}
        )
        url = f"{self.url}/api/v1/query_range?{params}"
        with urllib.request.urlopen(url, timeout=self.timeout) as r:  # noqa: S310 (URL from config)
            data = json.load(r)
        result = data.get("data", {}).get("result", [])
        if not result:
            return []
        values = []
        for _, raw in result[0]["values"]:
            v = float(raw)
            if math.isfinite(v):  # skip NaN/Inf gaps (e.g. right after a restart)
                values.append(round(v, 2))
        return values
