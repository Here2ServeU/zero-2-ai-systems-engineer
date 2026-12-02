"""Call a provider with a deadline, a few retries, and the bank's own limits."""

from __future__ import annotations

import random
import time
from dataclasses import dataclass

from .config import Settings
from .providers import Completion, Provider, ProviderError

ROLES = {"user", "assistant"}


class BadRequest(ValueError):
    """The caller's request breaks a rule (too long, wrong shape). Never sent to the provider."""


@dataclass(frozen=True)
class Request:
    system: str
    messages: list[dict]
    max_tokens: int


def validate(body: dict, s: Settings) -> Request:
    if not isinstance(body, dict):
        raise BadRequest("send a JSON object")
    messages = body.get("messages")
    if messages is None and isinstance(body.get("question"), str):
        messages = [{"role": "user", "content": body["question"]}]
    if not isinstance(messages, list) or not messages:
        raise BadRequest("send 'question' or a non-empty 'messages' list")
    for m in messages:
        if (
            not isinstance(m, dict)
            or m.get("role") not in ROLES
            or not isinstance(m.get("content"), str)
        ):
            raise BadRequest("each message needs role user|assistant and text content")
        if not m["content"].strip():
            raise BadRequest("messages may not be empty")
    if messages[-1]["role"] != "user":
        raise BadRequest("the last message must be from the user")
    system = body.get("system", "You are a careful assistant for Zero2AI Bank.")
    if not isinstance(system, str):
        raise BadRequest("'system' must be text")
    size = len(system) + sum(len(m["content"]) for m in messages)
    if size > s.max_input_chars:
        raise BadRequest(f"request is {size} characters; the limit is {s.max_input_chars}")
    max_tokens = body.get("max_tokens", s.max_output_tokens)
    if not isinstance(max_tokens, int) or not 1 <= max_tokens <= s.max_output_tokens:
        raise BadRequest(f"max_tokens must be 1-{s.max_output_tokens}")
    return Request(system, messages, max_tokens)


def call(provider: Provider, req: Request, s: Settings, sleep=time.sleep) -> tuple[Completion, int]:
    """Returns (completion, attempts). Retries only what's worth retrying, with backoff + jitter."""
    attempt = 0
    while True:
        attempt += 1
        try:
            return provider.complete(req.system, req.messages, req.max_tokens), attempt
        except ProviderError as exc:
            if not exc.retryable or attempt > s.max_retries:
                raise
            # 1 s, 2 s, 4 s ... (+ up to 0.5 s random), or what the provider asked for, max 10 s.
            wait = exc.retry_after if exc.retry_after is not None else 2 ** (attempt - 1)
            sleep(min(10.0, wait) + random.uniform(0, 0.5))  # noqa: S311 - jitter, not security


def cost_usd(c: Completion, s: Settings) -> float:
    return (c.tokens_in * s.price_in_per_mtok + c.tokens_out * s.price_out_per_mtok) / 1_000_000
