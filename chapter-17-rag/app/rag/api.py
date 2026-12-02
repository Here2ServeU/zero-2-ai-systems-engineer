"""The library desk: ask a question, get an answer from the bank's policies with its sources.

  POST /ask       {"question": "..."}  -> answer, refused, sources, cited, usage
  GET  /health    alive
  GET  /ready     the index is loaded (and says which one)
  GET  /metrics   Prometheus numbers

It never holds an LLM key: it asks the gateway (Chapter 16) at GATEWAY_URL.
"""

from __future__ import annotations

import json
import logging
import os
import time
import uuid
from pathlib import Path

import httpx
from flask import Flask, Response, g, jsonify, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

from . import answer as rag_answer
from . import index as idx

RAG_REQUESTS = Counter("rag_requests_total", "Questions, by outcome.", ["outcome"])
RAG_TOP_SCORE = Histogram(
    "rag_retrieval_top_score",
    "How well the best passage matched.",
    buckets=(0.02, 0.05, 0.08, 0.1, 0.15, 0.2, 0.3, 0.5, 0.8),
)
RAG_LATENCY = Histogram(
    "rag_request_duration_seconds",
    "Time to answer.",
    buckets=(0.05, 0.1, 0.25, 0.5, 1, 2, 4, 8, 15, 30),
)
MAX_QUESTION_CHARS = 1000
log = logging.getLogger("rag")


def create_app(
    index: idx.Index | None = None, http: httpx.Client | None = None, gateway_url: str | None = None
) -> Flask:
    index = index or idx.load(Path(os.environ.get("INDEX_DIR", "index")))
    http = http or httpx.Client(timeout=httpx.Timeout(60.0, connect=5.0))
    gateway_url = gateway_url or os.environ.get("GATEWAY_URL", "http://llm-api")
    app = Flask(__name__)

    @app.before_request
    def _start():
        g.rid = request.headers.get("X-Request-ID", "")[:64] or uuid.uuid4().hex[:12]
        g.t0 = time.perf_counter()

    @app.after_request
    def _tag(resp):
        resp.headers["X-Request-ID"] = g.rid
        return resp

    def done(outcome: str, status: int, **extra):
        RAG_REQUESTS.labels(outcome).inc()
        elapsed = time.perf_counter() - g.t0
        RAG_LATENCY.observe(elapsed)
        log.info(
            json.dumps(
                {
                    "rid": g.rid,
                    "outcome": outcome,
                    "status": status,
                    "ms": round(elapsed * 1000, 1),
                    **extra,
                }
            )
        )

    @app.get("/health")
    def health():
        return jsonify(status="ok")

    @app.get("/ready")
    def ready():
        return jsonify(
            status="ready",
            passages=len(index.chunks),
            embedder=index.embedder.name,
            fingerprint=index.fingerprint,
        )

    @app.get("/metrics")
    def metrics():
        return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)

    @app.post("/ask")
    def ask():
        body = request.get_json(silent=True) or {}
        question = body.get("question", "") if isinstance(body, dict) else ""
        if not isinstance(question, str) or not question.strip():
            done("rejected", 422)
            return jsonify(error="send {'question': '...'}", request_id=g.rid), 422
        if len(question) > MAX_QUESTION_CHARS:
            done("rejected", 422)
            return jsonify(
                error=f"questions are limited to {MAX_QUESTION_CHARS} characters", request_id=g.rid
            ), 422
        try:
            result = rag_answer.ask(question.strip(), index, gateway_url, http, g.rid)
        except rag_answer.GatewayError as exc:
            done("error", 502, reason=str(exc))
            return jsonify(error=str(exc), request_id=g.rid), 502
        RAG_TOP_SCORE.observe(result.top_score)
        done(
            "refused" if result.refused else "answered",
            200,
            top_score=result.top_score,
            cited=result.cited,
        )
        return jsonify(**result.to_dict(), request_id=g.rid)

    return app


def main() -> Flask:  # gunicorn entry point: rag.api:main()
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    logging.getLogger("httpx").setLevel(logging.WARNING)  # one JSON line per request is enough
    return create_app()
