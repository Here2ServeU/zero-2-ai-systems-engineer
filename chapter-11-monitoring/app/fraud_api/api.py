"""The fraud API, now with vital signs (Chapter 11).

Chapter 09's cloud-ready API (/health, /ready, /info, /predict, JSON logs) plus:
  - /metrics: Prometheus counters and histograms (metrics.py)
  - traces sent with OpenTelemetry when OTEL_EXPORTER_OTLP_ENDPOINT is set (tracing.py)
  - a request ID in every log line, response header, and trace
"""

from __future__ import annotations

import datetime as dt
import json
import logging
import random
import time
import uuid

from flask import Flask, Response, g, jsonify, request

from . import metrics
from .config import Settings, load_settings
from .model import FEATURES, MODEL_VERSION, predict_one, train_model
from .tracing import enable_tracing, span

NUMBER_FIELDS = {"amount", "amount_vs_avg"}
FLAG_FIELDS = {"is_weekend", "is_large_txn", "is_late_night"}


class JsonFormatter(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        entry = {
            "ts": dt.datetime.now(dt.UTC).isoformat(),
            "level": record.levelname,
            "msg": record.getMessage(),
        }
        entry.update(getattr(record, "fields", {}))
        return json.dumps(entry)


def _logger(level: str) -> logging.Logger:
    log = logging.getLogger("fraud_api")
    if not log.handlers:
        handler = logging.StreamHandler()
        handler.setFormatter(JsonFormatter())
        log.addHandler(handler)
    log.setLevel(level)
    log.propagate = False
    return log


def validate(data: dict, settings: Settings) -> list[str]:
    errors = []
    for field in FEATURES:
        value = data.get(field)
        if field not in data:
            errors.append(f"Missing: {field}")
        elif isinstance(value, bool) or not isinstance(value, (int, float)):
            errors.append(f"Wrong type: {field}")
        elif field not in NUMBER_FIELDS and not isinstance(value, int):
            errors.append(f"Must be a whole number: {field}")
    if errors:
        return errors
    if not 0 <= data["hour"] <= 23:
        errors.append("hour must be 0-23")
    if not 0 <= data["amount"] <= settings.max_amount:
        errors.append(f"amount must be between 0 and {settings.max_amount:g}")
    for flag in FLAG_FIELDS:
        if data[flag] not in (0, 1):
            errors.append(f"{flag} must be 0 or 1")
    if data["merch_txn_ct"] < 0:
        errors.append("merch_txn_ct must be 0 or more")
    return errors


def create_app(settings: Settings | None = None) -> Flask:
    settings = settings or load_settings()
    log = _logger(settings.log_level)
    model = train_model(seed=settings.model_seed)

    app = Flask(__name__)
    app.config["SETTINGS"] = settings
    app.config["TRACING"] = enable_tracing(app)
    metrics.MODEL_INFO.labels(model_version=MODEL_VERSION, app_version=settings.app_version).set(1)
    # Start these counters at 0. Prometheus's increase() can't see the jump from "no series"
    # to 1, so without this the first errors of a new version would go unnoticed.
    for status in ("200", "500"):
        metrics.HTTP_REQUESTS.labels("POST", "/predict", status)

    @app.before_request
    def _start() -> None:
        g.req_id = request.headers.get("X-Request-Id", uuid.uuid4().hex[:12])
        g.started = time.perf_counter()

    @app.after_request
    def _log(response):
        seconds = time.perf_counter() - g.started
        ms = round(seconds * 1000, 1)
        response.headers["X-Request-Id"] = g.req_id
        if request.path != "/metrics":  # don't count Prometheus's own visits
            route = metrics.route_of(request.url_rule.rule if request.url_rule else None)
            metrics.HTTP_REQUESTS.labels(request.method, route, str(response.status_code)).inc()
            metrics.HTTP_LATENCY.labels(request.method, route).observe(seconds)
        log.info(
            "request",
            extra={
                "fields": {
                    "req_id": g.req_id,
                    "method": request.method,
                    "path": request.path,
                    "status": response.status_code,
                    "ms": ms,
                }
            },
        )
        return response

    @app.get("/health")
    def health():
        """Liveness: the process is up."""
        return jsonify(status="healthy", ts=dt.datetime.now(dt.UTC).isoformat())

    @app.get("/ready")
    def ready():
        """Readiness: the model is loaded and can answer."""
        return jsonify(status="ready", model_version=predict_one(model, _SAMPLE)["model_version"])

    @app.get("/metrics")
    def prometheus_metrics():
        body, content_type = metrics.render()
        return Response(body, content_type=content_type)

    @app.get("/info")
    def info():
        return jsonify(name="Zero2AI Fraud API", version=settings.app_version, program="Zero2AI")

    @app.post("/predict")
    def predict():
        data = request.get_json(silent=True)
        if not isinstance(data, dict):
            return jsonify(error="Body must be a JSON object", req_id=g.req_id), 400
        with span("validate"):
            errors = validate(data, settings)
        if errors:
            return jsonify(error="Validation failed", details=errors, req_id=g.req_id), 422
        if settings.chaos_delay_ms:
            time.sleep(settings.chaos_delay_ms / 1000)
        if settings.chaos_error_rate and random.random() < settings.chaos_error_rate:  # noqa: S311
            return jsonify(error="Practice failure (CHAOS_ERROR_RATE)", req_id=g.req_id), 500
        with span("model.predict"):
            result = predict_one(model, data)
        metrics.PREDICTIONS.labels(result["label"]).inc()
        result.update(req_id=g.req_id, ts=dt.datetime.now(dt.UTC).isoformat())
        return jsonify(result), 200

    return app


_SAMPLE = {
    "amount": 42.0,
    "hour": 12,
    "is_weekend": 0,
    "amount_vs_avg": 1.0,
    "is_large_txn": 0,
    "is_late_night": 0,
    "merch_txn_ct": 10,
}
