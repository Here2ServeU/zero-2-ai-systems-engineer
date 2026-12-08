"""Settings come from environment variables, never from the code.

The same image runs on your laptop, in CI, and in every cloud. Only these
variables change between them (the "config from the environment" rule).
"""

from __future__ import annotations

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class Settings:
    app_version: str
    log_level: str
    model_seed: int
    max_amount: float


def load_settings(environ: dict[str, str] | None = None) -> Settings:
    env = os.environ if environ is None else environ
    return Settings(
        app_version=env.get("APP_VERSION", "dev"),
        log_level=env.get("LOG_LEVEL", "INFO").upper(),
        model_seed=int(env.get("MODEL_SEED", "42")),
        max_amount=float(env.get("MAX_AMOUNT", "1000000")),
    )
