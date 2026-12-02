import json

import pytest

from gateway import api, config, providers


class Script(providers.Provider):
    """A provider that plays back a script: exceptions to raise, then an answer."""

    name = "script"

    def __init__(self, *steps):
        super().__init__("script-1")
        self.steps = list(steps)
        self.calls = 0

    def complete(self, system, messages, max_tokens):
        self.calls += 1
        step = self.steps.pop(0)
        if isinstance(step, Exception):
            raise step
        return step


OK = providers.Completion("Hello.", 1000, 200, "anthropic", "claude-test")


def settings(**env):
    return config.load({"LLM_PROVIDER": "anthropic", "ANTHROPIC_API_KEY": "k", **env})


def make(provider, **env):
    app = api.create_app(settings(**env), provider, sleep=lambda _s: None)
    return app.test_client()


def test_a_question_gets_text_usage_and_cost():
    web = make(Script(OK))
    r = web.post("/v1/chat", json={"question": "Hi"}, headers={"X-Request-ID": "abc"})
    body = r.get_json()
    assert r.status_code == 200 and r.headers["X-Request-ID"] == "abc"
    assert body["text"] == "Hello." and body["usage"] == {
        "input_tokens": 1000,
        "output_tokens": 200,
    }
    assert body["cost_usd"] == pytest.approx((1000 * 1.0 + 200 * 5.0) / 1e6)


def test_retries_a_busy_provider_then_answers():
    busy = providers.ProviderError("busy", 529, retryable=True)
    p = Script(busy, busy, OK)
    assert make(p).post("/v1/chat", json={"question": "Hi"}).status_code == 200
    assert p.calls == 3


def test_gives_up_after_max_retries_with_502():
    busy = providers.ProviderError("anthropic answered HTTP 529", 529, retryable=True)
    p = Script(busy, busy, busy)
    r = make(p, LLM_MAX_RETRIES="2").post("/v1/chat", json={"question": "Hi"})
    assert r.status_code == 502 and p.calls == 3


def test_does_not_retry_a_bad_key():
    p = Script(providers.ProviderError("anthropic answered HTTP 401", 401), OK)
    assert make(p).post("/v1/chat", json={"question": "Hi"}).status_code == 502
    assert p.calls == 1


def test_timeout_is_a_504():
    p = Script(*[providers.ProviderError("anthropic timed out", None, retryable=True)] * 3)
    assert make(p).post("/v1/chat", json={"question": "Hi"}).status_code == 504


@pytest.mark.parametrize(
    ("body", "words"),
    [
        (None, "JSON object"),
        ({}, "question"),
        ({"messages": [{"role": "system", "content": "x"}]}, "role user|assistant"),
        ({"messages": [{"role": "user", "content": "  "}]}, "may not be empty"),
        (
            {"messages": [{"role": "user", "content": "a"}, {"role": "assistant", "content": "b"}]},
            "last message",
        ),
        ({"question": "x" * 20000}, "limit is 12000"),
        ({"question": "hi", "max_tokens": 9999}, "max_tokens must be 1-512"),
        ({"question": "hi", "system": 5}, "'system' must be text"),
    ],
)
def test_bad_requests_never_reach_the_provider(body, words):
    p = Script(OK)
    r = make(p).post("/v1/chat", data=json.dumps(body), content_type="application/json")
    assert r.status_code == 422 and words in r.get_json()["error"]
    assert p.calls == 0


def test_not_ready_without_a_key():
    s = config.load({"LLM_PROVIDER": "openai"})
    web = api.create_app(s, Script(OK)).test_client()
    assert web.get("/ready").status_code == 503
    assert "OPENAI_API_KEY" in web.get("/ready").get_json()["reason"]
    assert web.post("/v1/chat", json={"question": "Hi"}).status_code == 503
    assert web.get("/health").status_code == 200


def test_fake_provider_is_ready_with_no_key_and_metrics_count_everything():
    web = api.create_app(config.load({}), None).test_client()
    assert web.get("/ready").get_json()["provider"] == "fake"
    assert web.post("/v1/chat", json={"question": "Hi"}).status_code == 200
    text = web.get("/metrics").get_data(as_text=True)
    assert 'llm_requests_total{model="fake-echo-1",outcome="ok",provider="fake"}' in text
    assert "llm_cost_usd_total" in text and "llm_request_duration_seconds_bucket" in text


def test_logs_never_contain_the_prompt(caplog):
    caplog.set_level("INFO", logger="gateway")
    make(Script(OK)).post("/v1/chat", json={"question": "my card is 4111 1111 1111 1111"})
    assert "4111" not in caplog.text and '"outcome": "ok"' in caplog.text


def test_settings_validation():
    with pytest.raises(ValueError, match="LLM_PROVIDER"):
        config.load({"LLM_PROVIDER": "skynet"})
    with pytest.raises(ValueError, match="LLM_TIMEOUT_SECONDS"):
        config.load({"LLM_TIMEOUT_SECONDS": "soon"})
    s = config.load({"LLM_PROVIDER": "gemini", "GEMINI_API_KEY": "k", "LLM_MODEL": "g-x"})
    assert (s.model, s.ready) == ("g-x", True)
