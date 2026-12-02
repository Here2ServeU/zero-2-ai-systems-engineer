"""Ask Prometheus about one group of servers (role="stable" or role="canary")."""

from __future__ import annotations

import json
import math
import urllib.parse
import urllib.request

from .analysis import Measurement


class PrometheusError(RuntimeError):
    pass


def query(base_url: str, promql: str, timeout: float = 10.0) -> float:
    """One instant query that returns one number (NaN if there's no data)."""
    url = f"{base_url.rstrip('/')}/api/v1/query?" + urllib.parse.urlencode({"query": promql})
    if not url.startswith(("http://", "https://")):
        raise PrometheusError(f"not an http(s) URL: {base_url}")
    try:
        with urllib.request.urlopen(url, timeout=timeout) as resp:  # noqa: S310 - scheme checked above
            body = json.load(resp)
    except OSError as exc:
        raise PrometheusError(f"cannot reach Prometheus at {base_url}: {exc}") from exc
    if body.get("status") != "success":
        raise PrometheusError(f"query failed: {body.get('error', body)}")
    result = body["data"]["result"]
    return float(result[0]["value"][1]) if result else math.nan


def promql(selector: str, window: str) -> dict[str, str]:
    """The three questions, for /predict calls matching ``selector`` (e.g. role="canary")."""
    calls = f'http_requests_total{{{selector},route="/predict"}}'
    errors = f'http_requests_total{{{selector},route="/predict",status=~"5.."}}'
    buckets = f'http_request_duration_seconds_bucket{{{selector},route="/predict"}}'
    return {
        "requests": f"sum(increase({calls}[{window}]))",
        "errors": f"sum(increase({errors}[{window}])) or vector(0)",
        "p95": f"histogram_quantile(0.95, sum by (le) (rate({buckets}[{window}])))",
    }


def measure(base_url: str, selector: str, window: str = "1m", ask=query) -> Measurement:
    q = promql(selector, window)
    requests = ask(base_url, q["requests"])
    return Measurement(
        requests=0.0 if math.isnan(requests) else requests,
        errors=ask(base_url, q["errors"]),
        p95_seconds=ask(base_url, q["p95"]),
    )
