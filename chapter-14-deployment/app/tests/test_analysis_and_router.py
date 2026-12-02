import math

import pytest

from kitchen import prom, router
from kitchen.analysis import FAIL, INCONCLUSIVE, PASS, Measurement, Thresholds, judge

T = Thresholds()


@pytest.mark.parametrize(
    ("m", "result", "words"),
    [
        (Measurement(100, 0, 0.05), PASS, "100 requests, errors 0.0%"),
        (Measurement(100, 1, 0.05), PASS, "errors 1.0%"),  # one unlucky request is fine
        (Measurement(100, 20, 0.05), FAIL, "errors 20.0% > 1.0%"),
        (Measurement(100, 0, 0.45), FAIL, "p95 0.450s > 0.3s"),
        (Measurement(100, 5, 0.9), FAIL, "errors 5.0% > 1.0%; p95 0.900s"),
        (Measurement(5, 5, 0.9), INCONCLUSIVE, "only 5 requests"),
        (Measurement(0, math.nan, math.nan), INCONCLUSIVE, "only 0 requests"),
        (Measurement(50, 0, math.nan), PASS, "p95 n/a"),
    ],
)
def test_judge(m, result, words):
    v = judge(m, T)
    assert v.result == result
    assert words in v.reason


def test_router_splits_traffic():
    assert "* stable;" in router.render(0) and "canary;" not in router.render(0).split("{", 3)[3]
    assert "10% canary;\n    * stable;" in router.render(10)
    assert "* canary;" in router.render(100)
    with pytest.raises(ValueError):
        router.render(101)


def test_promql_targets_predict_calls_of_one_role():
    q = prom.promql('role="canary"', "1m")
    assert q["requests"] == 'sum(increase(http_requests_total{role="canary",route="/predict"}[1m]))'
    assert 'status=~"5.."' in q["errors"] and q["errors"].endswith("or vector(0)")
    assert q["p95"].startswith("histogram_quantile(0.95")


def test_measure_treats_no_data_as_zero_requests():
    answers = iter([math.nan, 0.0, math.nan])
    m = prom.measure("http://p", 'role="canary"', ask=lambda _u, _q: next(answers))
    assert m.requests == 0 and judge(m, T).result == INCONCLUSIVE


def test_query_rejects_non_http_urls():
    with pytest.raises(prom.PrometheusError, match="not an http"):
        prom.query("file:///etc", "up")


def test_query_reports_an_unreachable_prometheus():
    with pytest.raises(prom.PrometheusError, match="cannot reach"):
        prom.query("http://127.0.0.1:9", "up", timeout=1)
