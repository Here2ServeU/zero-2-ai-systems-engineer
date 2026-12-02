"""Settings, all from environment variables (so the same image runs everywhere).

Model names change often. The defaults below are the small, cheap model of each
provider when this chapter was written; check the provider's model list and set
LLM_MODEL if one has been retired.
"""

from __future__ import annotations

import os
from dataclasses import dataclass

PROVIDERS = ("fake", "anthropic", "openai", "gemini")
DEFAULT_MODELS = {
    "fake": "fake-echo-1",
    "anthropic": "claude-haiku-5-5",
    "openai": "gpt-5.6-luna",
    "gemini": "gemini-3.5-flash-lite",
}
KEY_VARS = {
    "anthropic": "ANTHROPIC_API_KEY",
    "openai": "OPENAI_API_KEY",
    "gemini": "GEMINI_API_KEY",
}


@dataclass(frozen=True)
class Settings:
    provider: str
    model: str
    api_key: str
    timeout_s: float
    max_retries: int
    max_output_tokens: int
    max_input_chars: int
    price_in_per_mtok: float
    price_out_per_mtok: float

    @property
    def ready(self) -> bool:
        """A real provider needs its key; the fake one needs nothing."""
        return self.provider == "fake" or bool(self.api_key)


def _num(env: dict, name: str, default: str, kind=float):
    raw = env.get(name, "").strip() or default
    try:
        return kind(raw)
    except ValueError as exc:
        raise ValueError(f"{name} must be a number, got {raw!r}") from exc


def load(env: dict | None = None) -> Settings:
    env = dict(os.environ if env is None else env)
    provider = env.get("LLM_PROVIDER", "fake").strip().lower() or "fake"
    if provider not in PROVIDERS:
        raise ValueError(f"LLM_PROVIDER must be one of {PROVIDERS}, got {provider!r}")
    return Settings(
        provider=provider,
        model=env.get("LLM_MODEL", "").strip() or DEFAULT_MODELS[provider],
        api_key=env.get(KEY_VARS.get(provider, ""), "").strip(),
        timeout_s=_num(env, "LLM_TIMEOUT_SECONDS", "30"),
        max_retries=_num(env, "LLM_MAX_RETRIES", "2", int),
        max_output_tokens=_num(env, "MAX_OUTPUT_TOKENS", "512", int),
        max_input_chars=_num(env, "MAX_INPUT_CHARS", "12000", int),
        # Practice prices (*) in USD per million tokens, only for the cost counter.
        # Set them to your provider's real price list.
        price_in_per_mtok=_num(env, "PRICE_INPUT_PER_MTOK", "1.0"),
        price_out_per_mtok=_num(env, "PRICE_OUTPUT_PER_MTOK", "5.0"),
    )
