"""The laptop release conductor: move traffic to the new version step by step, and stop on bad news.

    python -m kitchen.conductor canary      10% -> 25% -> 50% -> 100%, checking at every step
    python -m kitchen.conductor bluegreen   test green alone, switch 100% at once, keep watching
    python -m kitchen.conductor reset       everyone back to stable

This is the loop Argo Rollouts runs for you in Stage 4, written out in ~100
lines so you can read every decision. Settings (environment variables):

  PROMETHEUS_URL   http://localhost:9090
  STEP_SECONDS     60 (wait at each step; keep it at least as long as the 60 s we measure)
  ROUTER_CONF      ../stage-1-local/router/nginx.conf
  RELOAD_CMD       command that makes nginx re-read its config
  GREEN_URL        http://localhost:8002 (blue/green: talk to green directly)

Exit codes: 0 promoted (or reset), 1 rolled back, 3 paused (not enough data: a human decides).
"""

from __future__ import annotations

import json
import os
import shlex
import subprocess
import sys
import time
import urllib.request
from collections.abc import Callable
from dataclasses import dataclass, field
from pathlib import Path

from . import prom, router
from .analysis import FAIL, INCONCLUSIVE, Thresholds, judge

CANARY_STEPS = (10, 25, 50)
EXIT_PROMOTED, EXIT_ROLLED_BACK, EXIT_PAUSED = 0, 1, 3
MAX_INCONCLUSIVE = 2
# How far back each check looks. Waiting at least this long at every step means a check
# only counts customers served at that step, never the release before it.
WINDOW_SECONDS = 60


@dataclass
class Kitchen:
    """Everything the conductor touches, so tests can swap in fakes."""

    set_weight: Callable[[int], None]
    measure: Callable[[], prom.Measurement]
    wait: Callable[[float], None] = time.sleep
    smoke: Callable[[], bool] = lambda: True
    step_seconds: float = WINDOW_SECONDS
    thresholds: Thresholds = field(default_factory=Thresholds)
    log: Callable[[str], None] = print


def _check(k: Kitchen, label: str) -> str:
    """Wait, measure, judge; retry while inconclusive. Returns pass, fail or inconclusive."""
    for attempt in range(1, MAX_INCONCLUSIVE + 2):
        k.wait(k.step_seconds)
        v = judge(k.measure(), k.thresholds)
        k.log(f"  {label} check {attempt}: {v.result.upper()}  {v.reason}")
        if v.result != INCONCLUSIVE:
            return v.result
    return INCONCLUSIVE


def canary(k: Kitchen, steps=CANARY_STEPS) -> tuple[int, dict]:
    for weight in steps:
        k.set_weight(weight)
        k.log(f"[{weight:>3}% canary] serving the new version to {weight}% of customers")
        result = _check(k, f"{weight}%")
        if result == FAIL:
            k.set_weight(0)
            k.log("[  0% canary] ROLLED BACK: everyone is on the stable version again")
            return EXIT_ROLLED_BACK, {"decision": "rolled_back", "failed_at": weight}
        if result == INCONCLUSIVE:
            k.log(f"[{weight:>3}% canary] PAUSED: not enough traffic to judge. A human decides.")
            return EXIT_PAUSED, {"decision": "paused", "at": weight}
    k.set_weight(100)
    k.log("[100% canary] PROMOTED: the new version serves everyone")
    return EXIT_PROMOTED, {"decision": "promoted", "steps": [*steps, 100]}


def bluegreen(k: Kitchen) -> tuple[int, dict]:
    k.set_weight(0)
    k.log("[blue 100%] green is running but gets no customers. Testing green directly...")
    if not k.smoke():
        k.log("[blue 100%] green failed its own test: no customer ever saw it")
        return EXIT_ROLLED_BACK, {"decision": "rolled_back", "failed_at": "preview"}
    k.set_weight(100)
    k.log("[green 100%] SWITCHED: all customers on green; blue still running, just in case")
    if _check(k, "green") == FAIL:
        k.set_weight(0)
        k.log("[blue 100%] SWITCHED BACK in one move: blue was never turned off")
        return EXIT_ROLLED_BACK, {"decision": "rolled_back", "failed_at": "after_switch"}
    k.log("[green 100%] PROMOTED: blue can be retired")
    return EXIT_PROMOTED, {"decision": "promoted", "strategy": "bluegreen"}


# ---------------------------------------------------------------- the real laptop wiring
def _laptop_kitchen() -> Kitchen:
    here = Path(__file__).resolve().parent
    conf = Path(os.environ.get("ROUTER_CONF", here / "../../stage-1-local/router/nginx.conf"))
    reload_cmd = shlex.split(os.environ.get("RELOAD_CMD", ""))
    prom_url = os.environ.get("PROMETHEUS_URL", "http://localhost:9090")
    green = os.environ.get("GREEN_URL", "http://localhost:8002")

    def set_weight(weight: int) -> None:
        conf.write_text(router.render(weight))
        if reload_cmd:
            subprocess.run(reload_cmd, check=True, capture_output=True)  # noqa: S603 - our own make target

    def smoke() -> bool:
        body = json.dumps(
            {
                "amount": 42.0,
                "hour": 14,
                "is_weekend": 0,
                "amount_vs_avg": 1.0,
                "is_large_txn": 0,
                "is_late_night": 0,
                "merch_txn_ct": 12,
            }
        ).encode()
        try:
            urllib.request.urlopen(f"{green}/ready", timeout=5)  # noqa: S310 - fixed http URL
            req = urllib.request.Request(  # noqa: S310
                f"{green}/predict", data=body, headers={"Content-Type": "application/json"}
            )
            urllib.request.urlopen(req, timeout=5)  # noqa: S310
            return True
        except OSError:
            return False

    return Kitchen(
        set_weight=set_weight,
        measure=lambda: prom.measure(prom_url, 'role="canary"', window=f"{WINDOW_SECONDS}s"),
        smoke=smoke,
        step_seconds=float(os.environ.get("STEP_SECONDS", WINDOW_SECONDS)),
    )


def main(argv: list[str]) -> int:
    if argv[:1] not in (["canary"], ["bluegreen"], ["reset"]):
        print(__doc__)
        return 2
    k = _laptop_kitchen()
    if argv[0] == "reset":
        k.set_weight(0)
        print("Everyone is on the stable version.")
        return EXIT_PROMOTED
    try:
        code, summary = canary(k) if argv[0] == "canary" else bluegreen(k)
    except prom.PrometheusError as exc:
        k.set_weight(0)
        print(f"Can't see the numbers ({exc}). Rolled back to be safe.")
        return EXIT_ROLLED_BACK
    print(json.dumps(summary))
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
