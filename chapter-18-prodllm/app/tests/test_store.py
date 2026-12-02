import fakeredis
import pytest

from frontdoor.store import MemoryStore, RedisStore


class Clock:
    def __init__(self):
        self.t = 1_000_000.0

    def __call__(self):
        return self.t


@pytest.fixture(params=["memory", "redis"])
def store(request):
    if request.param == "memory":
        return MemoryStore(Clock())
    return RedisStore(fakeredis.FakeRedis())


def test_rate_counts_per_user(store):
    assert [store.hit("alice") for _ in range(3)] == [1, 2, 3]
    assert store.hit("bob") == 1


def test_token_budget_adds_up(store):
    assert store.tokens_used("alice") == 0
    store.add_tokens("alice", 300)
    assert store.add_tokens("alice", 50) == 350
    assert store.tokens_used("alice") == 350 and store.tokens_used("bob") == 0


def test_cache_round_trip(store):
    assert store.get_cached("k") is None
    store.put_cached("k", {"answer": "x"}, ttl=60)
    assert store.get_cached("k") == {"answer": "x"}
    assert store.ping()


def test_memory_store_forgets_after_the_window():
    clock = Clock()
    s = MemoryStore(clock)
    s.hit("alice")
    s.put_cached("k", {"a": 1}, ttl=10)
    clock.t += 61
    assert s.hit("alice") == 1 and s.get_cached("k") is None


def test_redis_keys_expire_by_themselves():
    r = fakeredis.FakeRedis()
    s = RedisStore(r)
    s.hit("alice")
    s.add_tokens("alice", 5)
    s.put_cached("k", {"a": 1}, ttl=10)
    assert all(r.ttl(k) > 0 for k in r.keys("*"))


def test_redis_ping_false_when_down():
    class Down:
        def ping(self):
            raise ConnectionError("down")

    assert RedisStore(Down()).ping() is False
