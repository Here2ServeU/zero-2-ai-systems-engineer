"""One small adapter per LLM provider, all speaking plain HTTPS.

Every provider gets the same question (a system instruction plus a list of
user/assistant turns) and must give back the same answer shape: text and token
counts. The rest of the bank never sees which company answered.

We call the providers' public REST APIs with httpx instead of three different
SDKs: one dependency, the exact request visible in the code, and easy tests.
"""

from __future__ import annotations

import re
from dataclasses import dataclass

import httpx

ANTHROPIC_URL = "https://api.anthropic.com/v1/messages"
OPENAI_URL = "https://api.openai.com/v1/chat/completions"
GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent"


@dataclass(frozen=True)
class Completion:
    text: str
    tokens_in: int
    tokens_out: int
    provider: str
    model: str


class ProviderError(Exception):
    """A provider call failed. retryable: worth trying again (busy, overloaded, network)."""

    def __init__(
        self,
        message: str,
        status: int | None = None,
        retryable: bool = False,
        retry_after: float | None = None,
    ):
        super().__init__(message)
        self.status = status
        self.retryable = retryable
        self.retry_after = retry_after


def _raise_for(resp: httpx.Response, provider: str) -> None:
    if resp.status_code < 400:
        return
    retry_after = None
    if "retry-after" in resp.headers:
        try:
            retry_after = float(resp.headers["retry-after"])
        except ValueError:
            retry_after = None
    retryable = resp.status_code in (408, 409, 429) or resp.status_code >= 500
    # Never include the response body: it can echo the prompt back.
    raise ProviderError(
        f"{provider} answered HTTP {resp.status_code}", resp.status_code, retryable, retry_after
    )


class Provider:
    name = "base"

    def __init__(self, model: str, api_key: str = "", http: httpx.Client | None = None):
        self.model = model
        self.api_key = api_key
        self.http = http

    def complete(self, system: str, messages: list[dict], max_tokens: int) -> Completion:
        raise NotImplementedError

    def _post(self, url: str, **kwargs) -> dict:
        try:
            resp = self.http.post(url, **kwargs)
        except httpx.TimeoutException as exc:
            raise ProviderError(f"{self.name} timed out", None, True) from exc
        except httpx.TransportError as exc:
            raise ProviderError(
                f"{self.name} unreachable: {type(exc).__name__}", None, True
            ) from exc
        _raise_for(resp, self.name)
        return resp.json()


class FakeProvider(Provider):
    """Free and offline. Answers from the context it is given, so RAG can be tested without a key.

    If the prompt contains numbered passages like "[1] ...", it repeats the first
    sentence of passage 1 and cites it. Otherwise it gives a fixed polite answer.
    Token counts are estimated as characters / 4, like the providers' rule of thumb.
    """

    name = "fake"

    def complete(self, system: str, messages: list[dict], max_tokens: int) -> Completion:
        prompt = messages[-1]["content"]
        # "[1] (Optional title) First sentence. ..." -> "First sentence. [1]"
        match = re.search(
            r"\[1\]\s*(?:\([^)]*\)\s*)?(.+?)(?:(?<=[.!?])\s|\n|$)", prompt, flags=re.S
        )
        if match:
            text = f"{match.group(1).strip()} [1]"
        else:
            text = (
                "This is the practice provider (LLM_PROVIDER=fake). "
                "Set a real provider to get real answers."
            )
        words = text.split()
        text = " ".join(words[: max(1, max_tokens)])
        chars_in = len(system) + sum(len(m["content"]) for m in messages)
        return Completion(
            text, max(1, chars_in // 4), max(1, len(text) // 4), self.name, self.model
        )


class AnthropicProvider(Provider):
    name = "anthropic"

    def complete(self, system, messages, max_tokens):
        body = self._post(
            ANTHROPIC_URL,
            headers={"x-api-key": self.api_key, "anthropic-version": "2023-06-01"},
            json={
                "model": self.model,
                "max_tokens": max_tokens,
                "system": system,
                "messages": messages,
            },
        )
        text = "".join(
            b.get("text", "") for b in body.get("content", []) if b.get("type") == "text"
        )
        usage = body.get("usage", {})
        return Completion(
            text,
            usage.get("input_tokens", 0),
            usage.get("output_tokens", 0),
            self.name,
            body.get("model", self.model),
        )


class OpenAIProvider(Provider):
    name = "openai"

    def complete(self, system, messages, max_tokens):
        body = self._post(
            OPENAI_URL,
            headers={"Authorization": f"Bearer {self.api_key}"},
            json={
                "model": self.model,
                "max_completion_tokens": max_tokens,
                "messages": [{"role": "system", "content": system}, *messages],
            },
        )
        text = body["choices"][0]["message"].get("content") or ""
        usage = body.get("usage", {})
        return Completion(
            text,
            usage.get("prompt_tokens", 0),
            usage.get("completion_tokens", 0),
            self.name,
            body.get("model", self.model),
        )


class GeminiProvider(Provider):
    name = "gemini"

    def complete(self, system, messages, max_tokens):
        contents = [
            {
                "role": "model" if m["role"] == "assistant" else "user",
                "parts": [{"text": m["content"]}],
            }
            for m in messages
        ]
        body = self._post(
            GEMINI_URL.format(model=self.model),
            headers={"x-goog-api-key": self.api_key},
            json={
                "systemInstruction": {"parts": [{"text": system}]},
                "contents": contents,
                "generationConfig": {"maxOutputTokens": max_tokens},
            },
        )
        parts = body.get("candidates", [{}])[0].get("content", {}).get("parts", [])
        usage = body.get("usageMetadata", {})
        return Completion(
            "".join(p.get("text", "") for p in parts),
            usage.get("promptTokenCount", 0),
            usage.get("candidatesTokenCount", 0),
            self.name,
            self.model,
        )


REGISTRY = {p.name: p for p in (FakeProvider, AnthropicProvider, OpenAIProvider, GeminiProvider)}


def build(name: str, model: str, api_key: str, timeout_s: float) -> Provider:
    http = httpx.Client(timeout=httpx.Timeout(timeout_s, connect=5.0))
    return REGISTRY[name](model, api_key, http)
