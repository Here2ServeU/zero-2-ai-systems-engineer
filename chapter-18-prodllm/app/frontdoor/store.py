"""Counters and the answer cache, shared by every copy of the front door.

`MemoryStore` keeps them in this process: fine for one copy on a laptop. With two or more
copies, each would have its own counters (a user could get 2x the budget) and its own cache,
so Stage 4 uses `RedisStore` (Valkey on Amazon ElastiCache): one shared place.
"""

from __future__ import annotations

import json
import time
from datetime import UTC, datetime


def today() -> str:
    return datetime.now(UTC).strftime("%Y-%m-%d")


class MemoryStore:
    def __init__(self, clock=time.time):
        self.clock = clock
        self.counters: dict[str, tuple[int, float]] = {}
        self.cache: dict[str, tuple[str, float]] = {}

    def ping(self) -> bool:
        return True

    def _incr(self, key: str, by: int, ttl: int) -> int:
        value, expires = self.counters.get(key, (0, 0.0))
        if expires <= self.clock():
            value, expires = 0, self.clock() + ttl
        value += by
        self.counters[key] = (value, expires)
        return value

    def hit(self, user: str, window_s: int = 60) -> int:
        """Count one request in the current window; returns the count so far."""
        bucket = int(self.clock() // window_s)
        return self._incr(f"rate:{user}:{bucket}", 1, window_s)

    def tokens_used(self, user: str) -> int:
        value, expires = self.counters.get(f"tokens:{user}:{today()}", (0, 0.0))
        return value if expires > self.clock() else 0

    def add_tokens(self, user: str, n: int) -> int:
        return self._incr(f"tokens:{user}:{today()}", n, 2 * 86400)

    def get_cached(self, key: str) -> dict | None:
        raw, expires = self.cache.get(key, ("", 0.0))
        return json.loads(raw) if raw and expires > self.clock() else None

    def put_cached(self, key: str, value: dict, ttl: int) -> None:
        self.cache[key] = (json.dumps(value), self.clock() + ttl)


class RedisStore:
    """Same methods, kept in Redis / Valkey. Every key expires by itself: nothing to clean up."""

    def __init__(self, client):
        self.r = client

    @classmethod
    def from_url(cls, url: str) -> RedisStore:
        import redis

        return cls(
            redis.Redis.from_url(
                url, socket_timeout=2, socket_connect_timeout=2, health_check_interval=30
            )
        )

    def ping(self) -> bool:
        try:
            return bool(self.r.ping())
        except Exception:  # noqa: BLE001 - any failure means "not ready"
            return False

    def _incr(self, key: str, by: int, ttl: int) -> int:
        pipe = self.r.pipeline()
        pipe.incrby(key, by)
        pipe.expire(key, ttl, nx=True)  # set the expiry only once, when the key is new
        value, _ = pipe.execute()
        return int(value)

    def hit(self, user: str, window_s: int = 60) -> int:
        bucket = int(time.time() // window_s)
        return self._incr(f"rate:{user}:{bucket}", 1, window_s)

    def tokens_used(self, user: str) -> int:
        return int(self.r.get(f"tokens:{user}:{today()}") or 0)

    def add_tokens(self, user: str, n: int) -> int:
        return self._incr(f"tokens:{user}:{today()}", n, 2 * 86400)

    def get_cached(self, key: str) -> dict | None:
        raw = self.r.get(f"cache:{key}")
        return json.loads(raw) if raw else None

    def put_cached(self, key: str, value: dict, ttl: int) -> None:
        self.r.set(f"cache:{key}", json.dumps(value), ex=ttl)
