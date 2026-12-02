"""The night guard's rulebook: what it may do on its own, and what it may not.

A robot that can change production must be boxed in. Every rule here exists
because an automated fix once made an outage worse somewhere:

  paused          a human flipped the kill switch: do nothing at all
  report mode     only describe what it WOULD do
  cooldown        one action per COOLDOWN_MINUTES, so it can't loop
  step            add at most SCALE_STEP copies per action (small blast radius)
  max_replicas    never above this, ever
  approval_above  going above this many copies needs a human: propose, don't act
"""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class Policy:
    mode: str = "report"  # "report" or "act"
    max_replicas: int = 6
    step: int = 1
    cooldown_seconds: int = 600
    approval_above: int = 4


@dataclass(frozen=True)
class Decision:
    kind: str  # "act", "propose", "skip"
    current: int
    wanted: int
    reason: str

    def to_dict(self) -> dict:
        return {
            "decision": self.kind,
            "current": self.current,
            "wanted": self.wanted,
            "reason": self.reason,
        }


def decide(
    policy: Policy,
    current: int,
    ceiling: int | None,
    last_action_epoch: float | None,
    now_epoch: float,
    paused: bool,
) -> Decision:
    """What to do about a WARNING. `ceiling` is the HPA's maxReplicas, if any."""
    if paused:
        return Decision(
            "skip", current, current, "paused by the kill switch (configmap aiops-control)"
        )

    limit = policy.max_replicas if ceiling is None else min(policy.max_replicas, ceiling)
    wanted = min(current + policy.step, limit)
    if wanted <= current:
        return Decision("skip", current, current, f"already at the cap ({limit} copies)")

    if last_action_epoch is not None and now_epoch - last_action_epoch < policy.cooldown_seconds:
        wait = int(policy.cooldown_seconds - (now_epoch - last_action_epoch))
        return Decision(
            "skip", current, wanted, f"cooling down: last action was too recent ({wait}s left)"
        )

    if wanted > policy.approval_above:
        return Decision(
            "propose",
            current,
            wanted,
            f"{wanted} copies is above {policy.approval_above}: needs a human",
        )

    if policy.mode != "act":
        return Decision("propose", current, wanted, "report-only mode")

    return Decision("act", current, wanted, f"add {wanted - current} copy within all limits")
