"""The front door: the only public way to the bank's assistant.

  POST /v1/assist   Authorization: Bearer <api key>   {"question": "..."}
  GET  /health      alive
  GET  /ready       its store (memory or Redis/Valkey) answers
  GET  /metrics     Prometheus numbers

In order, for every question:
  who are you (API key) -> not too fast (rate limit) -> not over today's budget -> sane size
  -> not an attempt to override the rules -> personal data redacted -> asked before? (cache)
  -> ask the library (Chapter 17) -> charge the tokens -> redact the answer too -> remember it
"""

from __future__ import annotations

import hashlib
import json
import logging
import time
import uuid

import httpx
from flask import Flask, Response, g, jsonify, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

from . import config, guardrails
from .store import MemoryStore, RedisStore

REQUESTS = Counter("frontdoor_requests_total", "Assistant requests, by outcome.", ["outcome"])
REDACTIONS = Counter(
    "frontdoor_redactions_total",
    "Personal data removed, by kind and direction.",
    ["kind", "direction"],
)
TOKENS = Counter("frontdoor_tokens_total", "Tokens charged to callers (all callers together).")
LATENCY = Histogram(
    "frontdoor_request_duration_seconds",
    "Time to answer /v1/assist.",
    buckets=(0.05, 0.1, 0.25, 0.5, 1, 2, 4, 8, 15, 30),
)
log = logging.getLogger("frontdoor")


def _cache_key(question: str) -> str:
    normal = " ".join(question.lower().split())
    return hashlib.sha256(normal.encode()).hexdigest()


def create_app(
    settings: config.Settings | None = None, store=None, http: httpx.Client | None = None
) -> Flask:
    s = settings or config.load()
    if store is None:
        store = RedisStore.from_url(s.redis_url) if s.store == "redis" else MemoryStore()
    http = http or httpx.Client(timeout=httpx.Timeout(60.0, connect=5.0))
    app = Flask(__name__)

    @app.before_request
    def _start():
        g.rid = uuid.uuid4().hex[:12]  # never trust a caller's ID on the public door
        g.t0 = time.perf_counter()

    @app.after_request
    def _tag(resp):
        resp.headers["X-Request-ID"] = g.rid
        resp.headers["Cache-Control"] = "no-store"
        return resp

    def finish(outcome: str, status: int, body: dict, user: str = "-", headers=None):
        REQUESTS.labels(outcome).inc()
        elapsed = time.perf_counter() - g.t0
        LATENCY.observe(elapsed)
        log.info(
            json.dumps(
                {
                    "rid": g.rid,
                    "user": user,
                    "outcome": outcome,
                    "status": status,
                    "ms": round(elapsed * 1000, 1),
                }
            )
        )
        return jsonify(**body, request_id=g.rid), status, headers or {}

    @app.get("/health")
    def health():
        return jsonify(status="ok")

    @app.get("/ready")
    def ready():
        if not store.ping():
            return jsonify(status="not ready", reason="store unreachable"), 503
        return jsonify(status="ready", store=s.store, clients=len(s.clients))

    @app.get("/metrics")
    def metrics():
        return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)

    @app.post("/v1/assist")
    def assist():
        # 1. Who are you?
        auth = request.headers.get("Authorization", "")
        presented = auth[7:].strip() if auth.lower().startswith("bearer ") else ""
        client = s.clients.get(config.key_hash(presented)) if presented else None
        if client is None:
            return finish(
                "unauthorized",
                401,
                {"error": "a valid API key is required"},
                headers={"WWW-Authenticate": "Bearer"},
            )
        user = client.user
        # 2. Not too fast, 3. not over budget.
        try:
            if store.hit(user) > (client.rate_per_minute or s.rate_per_minute):
                return finish(
                    "rate_limited",
                    429,
                    {"error": "too many requests: slow down"},
                    user,
                    {"Retry-After": "60"},
                )
            used = store.tokens_used(user)
        except Exception:  # noqa: BLE001 - store down: fail closed, never give free unlimited use
            return finish("store_error", 503, {"error": "temporarily unavailable"}, user)
        if used >= client.daily_tokens:
            return finish(
                "budget_exceeded", 429, {"error": "today's token budget is used up"}, user
            )
        # 4. Sane size.
        body = request.get_json(silent=True)
        question = body.get("question") if isinstance(body, dict) else None
        if not isinstance(question, str) or not question.strip():
            return finish("rejected", 422, {"error": "send {'question': '...'}"}, user)
        if len(question) > s.max_question_chars:
            return finish(
                "rejected",
                422,
                {"error": f"questions are limited to {s.max_question_chars} characters"},
                user,
            )
        # 5. Not an attempt to override the rules.
        reason = guardrails.injection(question)
        if reason:
            return finish("blocked", 422, {"error": f"blocked: {reason}"}, user)
        # 6. Personal data never leaves the bank.
        clean = guardrails.redact(question.strip())
        for kind in clean.kinds:
            REDACTIONS.labels(kind, "in").inc()
        # 7. Asked before? Same answer, no tokens.
        key = _cache_key(clean.text)
        cached = store.get_cached(key)
        if cached:
            return finish(
                "cached",
                200,
                {
                    **cached,
                    "cached": True,
                    "redacted": clean.kinds,
                    "tokens_left_today": client.daily_tokens - used,
                },
                user,
            )
        # 8. Ask the library.
        try:
            resp = http.post(
                f"{s.rag_url.rstrip('/')}/ask",
                json={"question": clean.text},
                headers={"X-Request-ID": g.rid},
            )
        except httpx.TimeoutException:
            return finish("timeout", 504, {"error": "the assistant took too long"}, user)
        except httpx.HTTPError:
            return finish("upstream_error", 502, {"error": "the assistant is unavailable"}, user)
        if resp.status_code != 200:
            return finish("upstream_error", 502, {"error": "the assistant is unavailable"}, user)
        lib = resp.json()
        # 9. Charge the tokens.
        spent = int(lib.get("usage", {}).get("input_tokens", 0)) + int(
            lib.get("usage", {}).get("output_tokens", 0)
        )
        if spent:
            TOKENS.inc(spent)
            used = store.add_tokens(user, spent)
        # 10. Redact the answer too, then remember it.
        out = guardrails.redact(lib.get("text", ""))
        for kind in out.kinds:
            REDACTIONS.labels(kind, "out").inc()
        titles = {s_["id"]: s_["title"] for s_ in lib.get("sources", [])}
        answer = {
            "answer": out.text,
            "refused": bool(lib.get("refused")),
            "citations": [{"id": c, "title": titles.get(c, "")} for c in lib.get("cited", [])],
        }
        store.put_cached(key, answer, s.cache_ttl_s)
        return finish(
            "refused" if answer["refused"] else "answered",
            200,
            {
                **answer,
                "cached": False,
                "redacted": clean.kinds,
                "tokens_left_today": max(0, client.daily_tokens - used),
            },
            user,
        )

    return app


def main() -> Flask:  # gunicorn entry point: frontdoor.api:main()
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    logging.getLogger("httpx").setLevel(logging.WARNING)  # one JSON line per request is enough
    return create_app()
