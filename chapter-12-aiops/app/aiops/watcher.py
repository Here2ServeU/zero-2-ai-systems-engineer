"""The night guard: one run = look, think, decide, (maybe) act, write it down.

Runs once and exits (a Kubernetes CronJob wakes it up). Settings come from
environment variables:

  PROMETHEUS_URL      where the numbers are     (default: the platform's Prometheus)
  TARGET_DEPLOYMENT   app to watch              (default: metrics-api, Chapter 11)
  TARGET_NAMESPACE    its namespace             (default: zero2ai)
  SIGNALS             kubernetes | app          (default: kubernetes; see sources.py)
  LOOKBACK_MINUTES    how much history to read  (default: 15)
  MODE                report | act              (default: report; ALLOW_SCALE=true also means act)
  MAX_REPLICAS, SCALE_STEP, COOLDOWN_MINUTES, APPROVAL_ABOVE   guardrails (guardrails.py)

Every run prints ONE JSON line (the audit record) and, in a cluster, records a
Kubernetes Event on the target, so `kubectl describe deployment <target>` shows
what the guard saw and did.
"""

from __future__ import annotations

import json
import os
import sys
import time
from dataclasses import dataclass

from .engine import assess
from .guardrails import Decision, Policy, decide
from .kube import LAST_ACTION, KubeClient
from .sources import PrometheusSource, app_queries, kubernetes_queries


@dataclass(frozen=True)
class Config:
    prometheus_url: str
    target: str
    namespace: str
    signals: str
    lookback_minutes: int
    policy: Policy
    queries: dict


def load_config(env: dict | None = None) -> Config:
    env = dict(os.environ if env is None else env)
    target = env.get("TARGET_DEPLOYMENT", "metrics-api")
    namespace = env.get("TARGET_NAMESPACE", "zero2ai")
    signals = env.get("SIGNALS", "kubernetes")
    mode = env.get("MODE", "act" if env.get("ALLOW_SCALE", "").lower() == "true" else "report")
    if mode not in ("report", "act"):
        raise ValueError(f"MODE must be report or act, not {mode!r}")
    queries = app_queries(target) if signals == "app" else kubernetes_queries(namespace, target)
    for key in ("a", "b"):
        upper = key.upper()
        if env.get(f"SIGNAL_{upper}_QUERY"):
            queries[key] = (
                env.get(f"SIGNAL_{upper}_NAME", f"Signal {upper}"),
                env[f"SIGNAL_{upper}_QUERY"],
            )
    return Config(
        prometheus_url=env.get(
            "PROMETHEUS_URL", "http://kube-prometheus-stack-prometheus.monitoring:9090"
        ),
        target=target,
        namespace=namespace,
        signals=signals,
        lookback_minutes=int(env.get("LOOKBACK_MINUTES", "15")),
        policy=Policy(
            mode=mode,
            max_replicas=int(env.get("MAX_REPLICAS", "6")),
            step=int(env.get("SCALE_STEP", "1")),
            cooldown_seconds=int(float(env.get("COOLDOWN_MINUTES", "10")) * 60),
            approval_above=int(env.get("APPROVAL_ABOVE", "4")),
        ),
        queries=queries,
    )


def in_cluster() -> bool:
    return os.path.exists("/var/run/secrets/kubernetes.io/serviceaccount/token")


def _last_action(obj: dict | None) -> float | None:
    if not obj:
        return None
    note = obj.get("metadata", {}).get("annotations", {}).get(LAST_ACTION)
    try:
        return float(note.split()[0]) if note else None
    except ValueError:
        return None


def run(cfg: Config, source, kube=None, now: float | None = None) -> dict:
    """One look-think-decide-act cycle. Returns the audit record."""
    now = time.time() if now is None else now
    (name_a, query_a), (name_b, query_b) = cfg.queries["a"], cfg.queries["b"]
    a = source.range(query_a, cfg.lookback_minutes)
    b = source.range(query_b, cfg.lookback_minutes)
    record = {
        "ts": int(now),
        "target": f"{cfg.namespace}/{cfg.target}",
        "mode": cfg.policy.mode,
        "signals": {name_a: a, name_b: b},
    }
    if len(a) < 3 or len(b) < 3:
        record.update(
            status="STABLE",
            warnings=[],
            decision="skip",
            reason="not enough data yet (need 3+ readings)",
        )
        return record

    result = assess(a, b, names=(name_a, name_b))
    record.update(status=result.status, warnings=result.warnings)
    if not result.warning:
        record.update(decision="none", reason="all signals normal")
        return record

    if kube is None:
        record.update(
            decision="propose",
            reason="no Kubernetes access (Stage 1-3): report only",
            action="add 1 copy",
        )
        return record

    hpa = kube.hpa(cfg.target)
    deployment = kube.deployment(cfg.target)
    if hpa:
        current, ceiling, holder = (
            hpa["spec"].get("minReplicas", 1),
            hpa["spec"]["maxReplicas"],
            hpa,
        )
    elif deployment:
        current, ceiling, holder = deployment["spec"].get("replicas", 1), None, deployment
    else:
        record.update(decision="skip", reason=f"cannot read {cfg.target} (missing, or RBAC)")
        return record

    decision: Decision = decide(
        cfg.policy, current, ceiling, _last_action(holder), now, kube.paused()
    )
    record.update(decision.to_dict())

    if decision.kind == "act":
        note = f"{int(now)} raised {decision.current}->{decision.wanted}"
        status = (
            kube.set_hpa_min(cfg.target, decision.wanted, note)
            if hpa
            else kube.set_replicas(cfg.target, decision.wanted, note)
        )
        record["applied"] = status == 200
        if status != 200:
            record["reason"] += f" (patch failed: HTTP {status})"

    message = f"{result.status}: {'; '.join(result.warnings)} -> {decision.kind}: {decision.reason}"
    kube.event(
        cfg.target, f"AIOps{decision.kind.capitalize()}", message, warning=decision.kind != "skip"
    )
    return record


def main() -> int:
    cfg = load_config()
    kube = KubeClient(cfg.namespace) if in_cluster() else None
    try:
        record = run(cfg, PrometheusSource(cfg.prometheus_url), kube)
    except OSError as e:  # Prometheus unreachable: fail loudly so AIOpsWatcherFailing fires
        print(
            json.dumps({"ts": int(time.time()), "error": f"cannot read Prometheus: {e}"}),
            flush=True,
        )
        return 1
    print(json.dumps(record), flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
