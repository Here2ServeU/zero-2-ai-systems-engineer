"""Stage 1 warm-up: the night guard on made-up numbers. No Prometheus, no cluster.

python -m aiops.demo
"""

from __future__ import annotations

from .engine import analyze_trend, assess, detect_anomaly
from .guardrails import Policy, decide

QUIET_NIGHT = ([45, 46, 44, 45, 47, 46, 45, 44, 46, 45], [60, 61, 60, 60, 61, 60, 61, 60, 60, 61])
BUSY_NIGHT = ([45, 47, 48, 52, 60, 72, 85, 91, 95, 98], [60, 62, 63, 66, 72, 80, 88, 92, 95, 97])
SPIKE = ([45, 46, 44, 45, 47, 46, 45, 44, 46, 97], [60, 61, 60, 60, 61, 60, 61, 60, 60, 61])


def show(title: str, cpu: list[float], mem: list[float], copies: int = 2) -> None:
    print(f"\n=== {title} ===")
    print(f"CPU %:    {cpu}")
    print(f"Memory %: {mem}")
    trend, unusual = analyze_trend(cpu), len(detect_anomaly(cpu))
    print(f"CPU trend: {trend:+.1f} per reading;  unusual readings: {unusual}")
    result = assess(cpu, mem)
    print(f"Status: {result.status}")
    for w in result.warnings:
        print(f"  WARNING: {w}")
    if result.warning:
        for mode in ("report", "act"):
            d = decide(
                Policy(mode=mode),
                copies,
                ceiling=6,
                last_action_epoch=None,
                now_epoch=0,
                paused=False,
            )
            print(f"  [{mode:6}] {d.kind}: {d.current} -> {d.wanted} copies ({d.reason})")
        d = decide(
            Policy(mode="act"), copies, ceiling=6, last_action_epoch=None, now_epoch=0, paused=True
        )
        print(f"  [paused] {d.kind}: {d.reason}")


def main() -> None:
    show("A quiet night", *QUIET_NIGHT)
    show("A busy night: numbers keep climbing", *BUSY_NIGHT)
    show("A sudden spike", *SPIKE)
    show("Busy, but already at 4 copies", *BUSY_NIGHT, copies=4)


if __name__ == "__main__":
    main()
