"""The translator's desk: one HTTP door to whichever LLM provider is configured.

  POST /v1/chat   {"question": "..."}  or  {"system": "...", "messages": [...], "max_tokens": 200}
  GET  /health    the process is alive
  GET  /ready     a provider is configured (and has its key)
  GET  /metrics   Prometheus numbers: calls, tokens, cost, latency

Callers never see an API key and never talk to a provider directly. Prompts and
answers are never logged: only sizes, token counts and the outcome.
"""

from __future__ import annotations

import json
import logging
import time
import uuid

from flask import Flask, Response, g, jsonify, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

from . import client, config, providers

LLM_REQUESTS = Counter(
    "llm_requests_total", "Gateway requests, by outcome.", ["provider", "model", "outcome"]
)
LLM_TOKENS = Counter(
    "llm_tokens_total",
    "Tokens sent to and received from the provider.",
    ["provider", "model", "direction"],
)
LLM_COST = Counter(
    "llm_cost_usd_total", "Estimated spend in USD (from PRICE_* settings).", ["provider", "model"]
)
LLM_LATENCY = Histogram(
    "llm_request_duration_seconds",
    "Time to answer, including retries.",
    ["provider"],
    buckets=(0.1, 0.25, 0.5, 1, 2, 4, 8, 15, 30, 60),
)
LLM_RETRIES = Counter(
    "llm_retries_total", "Extra attempts after a retryable failure.", ["provider"]
)

log = logging.getLogger("gateway")


def _log(**fields) -> None:
    log.info(json.dumps({"ts": time.time(), **fields}))


def create_app(
    settings: config.Settings | None = None,
    provider: providers.Provider | None = None,
    sleep=time.sleep,
) -> Flask:
    s = settings or config.load()
    p = provider or providers.build(s.provider, s.model, s.api_key, s.timeout_s)
    app = Flask(__name__)
    labels = {"provider": s.provider, "model": s.model}

    @app.before_request
    def _start():
        g.rid = request.headers.get("X-Request-ID", "")[:64] or uuid.uuid4().hex[:12]
        g.t0 = time.perf_counter()

    @app.after_request
    def _tag(resp):
        resp.headers["X-Request-ID"] = g.rid
        return resp

    @app.get("/health")
    def health():
        return jsonify(status="ok")

    @app.get("/ready")
    def ready():
        if not s.ready:
            return jsonify(
                status="not ready", reason=f"{config.KEY_VARS[s.provider]} is not set"
            ), 503
        return jsonify(status="ready", provider=s.provider, model=s.model)

    @app.get("/metrics")
    def metrics():
        return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)

    def outcome(name: str, status: int, **extra):
        LLM_REQUESTS.labels(**labels, outcome=name).inc()
        elapsed = time.perf_counter() - g.t0
        if name in ("ok", "provider_error", "timeout"):
            LLM_LATENCY.labels(s.provider).observe(elapsed)
        _log(rid=g.rid, outcome=name, status=status, ms=round(elapsed * 1000, 1), **extra)

    @app.post("/v1/chat")
    def chat():
        if not s.ready:
            outcome("not_configured", 503)
            return jsonify(error="no provider key configured", request_id=g.rid), 503
        try:
            req = client.validate(request.get_json(silent=True), s)
        except client.BadRequest as exc:
            outcome("rejected", 422)
            return jsonify(error=str(exc), request_id=g.rid), 422
        try:
            done, attempts = client.call(p, req, s, sleep=sleep)
        except providers.ProviderError as exc:
            kind = "timeout" if exc.status is None and "timed out" in str(exc) else "provider_error"
            outcome(kind, 504 if kind == "timeout" else 502, upstream=exc.status)
            return jsonify(error=str(exc), request_id=g.rid), 504 if kind == "timeout" else 502
        if attempts > 1:
            LLM_RETRIES.labels(s.provider).inc(attempts - 1)
        spent = client.cost_usd(done, s)
        LLM_TOKENS.labels(**labels, direction="in").inc(done.tokens_in)
        LLM_TOKENS.labels(**labels, direction="out").inc(done.tokens_out)
        LLM_COST.labels(**labels).inc(spent)
        outcome("ok", 200, tokens_in=done.tokens_in, tokens_out=done.tokens_out, attempts=attempts)
        return jsonify(
            text=done.text,
            provider=done.provider,
            model=done.model,
            usage={"input_tokens": done.tokens_in, "output_tokens": done.tokens_out},
            cost_usd=round(spent, 6),
            request_id=g.rid,
        )

    return app


def main() -> Flask:  # gunicorn entry point: gateway.api:main()
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    return create_app()
