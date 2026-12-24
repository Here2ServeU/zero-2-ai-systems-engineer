import subprocess
import sys

import pytest
from prometheus_client import REGISTRY

from fraud_api import create_app
from fraud_api.config import load_settings

GOOD = {
    "amount": 950.0,
    "hour": 3,
    "is_weekend": 1,
    "amount_vs_avg": 2.8,
    "is_large_txn": 1,
    "is_late_night": 1,
    "merch_txn_ct": 4,
}


def value(name, **labels):
    return REGISTRY.get_sample_value(name, labels) or 0.0


@pytest.fixture(scope="module")
def client():
    return create_app(
        load_settings({"APP_VERSION": "metrics-test", "LOG_LEVEL": "WARNING"})
    ).test_client()


def test_metrics_endpoint_speaks_prometheus(client):
    response = client.get("/metrics")
    assert response.status_code == 200
    assert response.content_type.startswith("text/plain")
    body = response.get_data(as_text=True)
    assert "# TYPE http_requests_total counter" in body
    assert "# TYPE http_request_duration_seconds histogram" in body


def test_requests_are_counted_by_route_and_status(client):
    before = value("http_requests_total", method="POST", route="/predict", status="200")
    client.post("/predict", json=GOOD)
    client.post("/predict", json=GOOD)
    assert value("http_requests_total", method="POST", route="/predict", status="200") == before + 2


def test_bad_requests_are_counted_separately(client):
    before = value("http_requests_total", method="POST", route="/predict", status="422")
    client.post("/predict", json={"amount": 1.0})
    assert value("http_requests_total", method="POST", route="/predict", status="422") == before + 1


def test_error_counter_exists_before_the_first_error():
    # A fresh process, so no other test has already created the series.
    code = (
        "from fraud_api import create_app\n"
        "from prometheus_client import REGISTRY\n"
        "create_app()\n"
        "labels = {'method': 'POST', 'route': '/predict', 'status': '500'}\n"
        "assert REGISTRY.get_sample_value('http_requests_total', labels) == 0.0\n"
    )
    subprocess.run([sys.executable, "-c", code], check=True)  # noqa: S603


def test_latency_histogram_has_the_slo_bucket(client):
    client.post("/predict", json=GOOD)
    assert (
        value("http_request_duration_seconds_bucket", method="POST", route="/predict", le="0.3")
        >= 1
    )


def test_unknown_paths_share_one_label(client):
    before = value("http_requests_total", method="GET", route="unmatched", status="404")
    client.get("/does-not-exist-1")
    client.get("/does-not-exist-2")
    assert value("http_requests_total", method="GET", route="unmatched", status="404") == before + 2
    body = client.get("/metrics").get_data(as_text=True)
    assert "does-not-exist" not in body


def test_predictions_are_counted_by_label(client):
    label = client.post("/predict", json=GOOD).get_json()["label"]
    assert value("fraud_predictions_total", label=label) >= 1


def test_metrics_scrapes_are_not_counted(client):
    before = value("http_requests_total", method="GET", route="/metrics", status="200")
    client.get("/metrics")
    assert value("http_requests_total", method="GET", route="/metrics", status="200") == before


def test_model_info_reports_versions(client):
    assert value("fraud_model_info", model_version="v1.0.0", app_version="metrics-test") == 1


def test_chaos_knob_makes_predictions_fail():
    app = create_app(load_settings({"CHAOS_ERROR_RATE": "1.0", "LOG_LEVEL": "WARNING"}))
    response = app.test_client().post("/predict", json=GOOD)
    assert response.status_code == 500


def test_tracing_is_off_without_an_endpoint(monkeypatch):
    monkeypatch.delenv("OTEL_EXPORTER_OTLP_ENDPOINT", raising=False)
    app = create_app(load_settings({"LOG_LEVEL": "WARNING"}))
    assert app.config["TRACING"] is False


def test_tracing_turns_on_with_an_endpoint(monkeypatch):
    from opentelemetry.exporter.otlp.proto.http import trace_exporter
    from opentelemetry.sdk.trace.export.in_memory_span_exporter import InMemorySpanExporter

    exported = InMemorySpanExporter()
    monkeypatch.setattr(trace_exporter, "OTLPSpanExporter", lambda: exported)
    monkeypatch.setenv("OTEL_EXPORTER_OTLP_ENDPOINT", "http://collector.invalid:4318")
    app = create_app(load_settings({"LOG_LEVEL": "WARNING"}))
    assert app.config["TRACING"] is True
    assert app.test_client().post("/predict", json=GOOD).status_code == 200
