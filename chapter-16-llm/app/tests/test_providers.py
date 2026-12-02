"""Each provider adapter against a fake HTTP server (httpx.MockTransport): no keys, no cost."""

import json

import httpx
import pytest

from gateway import providers

SYSTEM = "Be brief."
MSGS = [{"role": "user", "content": "What is KYC?"}]


def adapter(cls, handler, model="m-1"):
    return cls(model, "test-key", httpx.Client(transport=httpx.MockTransport(handler)))


def test_anthropic_request_and_answer_shape():
    seen = {}

    def handler(req):
        seen.update(url=str(req.url), headers=req.headers, body=json.loads(req.content))
        return httpx.Response(
            200,
            json={
                "model": "m-1",
                "content": [{"type": "text", "text": "Know your customer."}],
                "usage": {"input_tokens": 11, "output_tokens": 4},
            },
        )

    c = adapter(providers.AnthropicProvider, handler).complete(SYSTEM, MSGS, 100)
    assert (c.text, c.tokens_in, c.tokens_out, c.provider) == (
        "Know your customer.",
        11,
        4,
        "anthropic",
    )
    assert seen["url"] == providers.ANTHROPIC_URL
    assert seen["headers"]["x-api-key"] == "test-key" and seen["headers"]["anthropic-version"]
    assert seen["body"] == {"model": "m-1", "max_tokens": 100, "system": SYSTEM, "messages": MSGS}


def test_openai_puts_the_system_instruction_first():
    seen = {}

    def handler(req):
        seen.update(headers=req.headers, body=json.loads(req.content))
        return httpx.Response(
            200,
            json={
                "model": "m-1",
                "choices": [{"message": {"content": "KYC."}}],
                "usage": {"prompt_tokens": 9, "completion_tokens": 2},
            },
        )

    c = adapter(providers.OpenAIProvider, handler).complete(SYSTEM, MSGS, 50)
    assert (c.text, c.tokens_in, c.tokens_out) == ("KYC.", 9, 2)
    assert seen["headers"]["authorization"] == "Bearer test-key"
    assert seen["body"]["messages"][0] == {"role": "system", "content": SYSTEM}
    assert seen["body"]["max_completion_tokens"] == 50


def test_gemini_maps_roles_and_reads_usage():
    seen = {}

    def handler(req):
        seen.update(url=str(req.url), body=json.loads(req.content))
        return httpx.Response(
            200,
            json={
                "candidates": [{"content": {"parts": [{"text": "K"}, {"text": "YC"}]}}],
                "usageMetadata": {"promptTokenCount": 7, "candidatesTokenCount": 1},
            },
        )

    turns = [{"role": "user", "content": "hi"}, {"role": "assistant", "content": "hello"}, *MSGS]
    c = adapter(providers.GeminiProvider, handler, "g-1").complete(SYSTEM, turns, 20)
    assert (c.text, c.tokens_in, c.tokens_out) == ("KYC", 7, 1)
    assert seen["url"].endswith("/models/g-1:generateContent")
    assert [t["role"] for t in seen["body"]["contents"]] == ["user", "model", "user"]
    assert seen["body"]["systemInstruction"]["parts"][0]["text"] == SYSTEM


@pytest.mark.parametrize(
    ("status", "retryable"),
    [(400, False), (401, False), (404, False), (429, True), (500, True), (529, True)],
)
def test_errors_say_whether_to_retry_and_never_echo_the_body(status, retryable):
    def handler(_req):
        return httpx.Response(
            status, json={"error": "the secret prompt was ..."}, headers={"retry-after": "3"}
        )

    with pytest.raises(providers.ProviderError) as err:
        adapter(providers.AnthropicProvider, handler).complete(SYSTEM, MSGS, 10)
    assert err.value.status == status and err.value.retryable is retryable
    assert err.value.retry_after == 3.0
    assert "secret prompt" not in str(err.value)


def test_timeouts_and_network_errors_are_retryable():
    def slow(_req):
        raise httpx.ReadTimeout("slow")

    def down(_req):
        raise httpx.ConnectError("refused")

    for handler, words in ((slow, "timed out"), (down, "unreachable")):
        with pytest.raises(providers.ProviderError, match=words) as err:
            adapter(providers.OpenAIProvider, handler).complete(SYSTEM, MSGS, 10)
        assert err.value.retryable


def test_fake_provider_answers_from_context_and_cites_it():
    fake = providers.FakeProvider("fake-echo-1")
    ctx = (
        "Context:\n[1] KYC records are kept for five years. More text.\n[2] Other.\n\n"
        "Question: how long?"
    )
    c = fake.complete(SYSTEM, [{"role": "user", "content": ctx}], 200)
    assert c.text == "KYC records are kept for five years. [1]"
    assert c.tokens_in > 0 and c.tokens_out > 0
    titled = fake.complete(
        SYSTEM, [{"role": "user", "content": "[1] (AML) File within 30 days. X"}], 200
    )
    assert titled.text == "File within 30 days. [1]"
    plain = fake.complete(SYSTEM, MSGS, 200)
    assert "practice provider" in plain.text


def test_build_picks_the_adapter():
    p = providers.build("gemini", "g", "k", 5)
    assert isinstance(p, providers.GeminiProvider) and p.model == "g"
