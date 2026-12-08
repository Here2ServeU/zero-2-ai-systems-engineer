import json

import pytest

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


@pytest.fixture(scope="module")
def client():
    app = create_app(load_settings({"APP_VERSION": "test-1.2.3", "LOG_LEVEL": "WARNING"}))
    return app.test_client()


def test_health_is_ok(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json()["status"] == "healthy"


def test_ready_reports_model_version(client):
    response = client.get("/ready")
    assert response.status_code == 200
    assert response.get_json()["model_version"] == "v1.0.0"


def test_info_uses_version_from_environment(client):
    assert client.get("/info").get_json()["version"] == "test-1.2.3"


def test_predict_returns_a_label(client):
    response = client.post("/predict", json=GOOD)
    body = response.get_json()
    assert response.status_code == 200
    assert body["label"] in {"FRAUD", "LEGIT"}
    assert 0.0 <= body["confidence"] <= 1.0
    assert response.headers["X-Request-Id"] == body["req_id"]


def test_predict_keeps_the_callers_request_id(client):
    response = client.post("/predict", json=GOOD, headers={"X-Request-Id": "abc123"})
    assert response.get_json()["req_id"] == "abc123"


def test_predict_is_deterministic(client):
    first = client.post("/predict", json=GOOD).get_json()
    second = client.post("/predict", json=GOOD).get_json()
    assert first["label"] == second["label"]
    assert first["confidence"] == second["confidence"]


@pytest.mark.parametrize(
    "body",
    [
        "not json",
        json.dumps([1, 2, 3]),
    ],
)
def test_non_object_bodies_are_rejected(client, body):
    response = client.post("/predict", data=body, content_type="application/json")
    assert response.status_code == 400


@pytest.mark.parametrize(
    ("change", "message"),
    [
        ({"hour": 24}, "hour must be 0-23"),
        ({"amount": -1}, "amount must be between"),
        ({"is_weekend": 2}, "is_weekend must be 0 or 1"),
        ({"hour": "3"}, "Wrong type: hour"),
        ({"hour": 3.5}, "Must be a whole number: hour"),
        ({"is_large_txn": True}, "Wrong type: is_large_txn"),
    ],
)
def test_bad_values_are_explained(client, change, message):
    response = client.post("/predict", json={**GOOD, **change})
    assert response.status_code == 422
    assert any(message in d for d in response.get_json()["details"])


def test_missing_fields_are_listed(client):
    response = client.post("/predict", json={"amount": 10.0})
    details = response.get_json()["details"]
    assert response.status_code == 422
    assert "Missing: hour" in details
    assert len(details) == 6


def test_logs_are_one_json_object_per_line():
    import logging

    from fraud_api.api import JsonFormatter

    record = logging.LogRecord("fraud_api", logging.INFO, __file__, 1, "request", None, None)
    record.fields = {"path": "/predict", "status": 200}
    line = json.loads(JsonFormatter().format(record))
    assert line["msg"] == "request"
    assert line["path"] == "/predict"
    assert line["status"] == 200
