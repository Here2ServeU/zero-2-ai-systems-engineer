"""Settings and API keys, from environment variables."""

from __future__ import annotations

import hashlib
import json
import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Client:
    user: str
    daily_tokens: int
    rate_per_minute: int | None = None  # None: the door's default (RATE_PER_MINUTE)


@dataclass(frozen=True)
class Settings:
    rag_url: str
    store: str
    redis_url: str
    rate_per_minute: int
    cache_ttl_s: int
    max_question_chars: int
    clients: dict[str, Client]  # sha256(api key) -> who and how much


def key_hash(api_key: str) -> str:
    return hashlib.sha256(api_key.encode()).hexdigest()


def parse_clients(raw: str) -> dict[str, Client]:
    """API_KEYS_JSON: {"<sha256 of key>": {"user": "alice", "daily_tokens": 20000}, ...}.

    Optional per caller: "rate_per_minute" (e.g. a load-test client that may go faster).

    Only HASHES of keys are stored, so the config (and a leaked copy of it) can't be used to call
    the API. People get their real key once, when it's made.
    """
    data = json.loads(raw or "{}")
    clients = {}
    for h, v in data.items():
        if len(h) != 64 or not all(c in "0123456789abcdef" for c in h):
            raise ValueError("API_KEYS_JSON keys must be sha256 hex digests, not raw API keys")
        rate = v.get("rate_per_minute")
        clients[h] = Client(
            str(v["user"]),
            int(v.get("daily_tokens", 20000)),
            int(rate) if rate is not None else None,
        )
    return clients


def load(env: dict | None = None) -> Settings:
    env = dict(os.environ if env is None else env)
    store = env.get("STORE", "memory")
    if store not in ("memory", "redis"):
        raise ValueError("STORE must be memory or redis")
    return Settings(
        rag_url=env.get("RAG_URL", "http://rag-api"),
        store=store,
        redis_url=env.get("REDIS_URL", ""),
        rate_per_minute=int(env.get("RATE_PER_MINUTE", "20")),
        cache_ttl_s=int(env.get("CACHE_TTL_SECONDS", "3600")),
        max_question_chars=int(env.get("MAX_QUESTION_CHARS", "1000")),
        clients=parse_clients(env.get("API_KEYS_JSON", "")),
    )
