"""Check the Rollout files without a cluster (make check runs this).

kubeconform has no schema for Argo's Rollout, so these are the promises that
matter, checked by hand:
  - each Rollout runs the chart's Deployment (workloadRef) with the chart's selector
  - pods are labelled role=stable / role=canary (the analysis depends on it)
  - Stage 2/3 waits for a human; Stage 4 uses the analysis template
  - the analysis thresholds are the SAME numbers the laptop conductor uses
"""

from __future__ import annotations

import sys
from pathlib import Path

import yaml

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "app"))
from kitchen.analysis import Thresholds  # noqa: E402

RELEASE = "fraud-live"


def fail(msg: str) -> None:
    print(f"[ERROR] {msg}")
    sys.exit(1)


def check_rollout(path: Path) -> dict:
    doc = yaml.safe_load(path.read_text())
    if doc.get("kind") != "Rollout":
        fail(f"{path.name}: not a Rollout")
    spec = doc["spec"]
    ref = spec.get("workloadRef", {})
    if (ref.get("kind"), ref.get("name")) != ("Deployment", RELEASE):
        fail(f"{path.name}: workloadRef must point at Deployment {RELEASE}")
    want = {"app.kubernetes.io/name": RELEASE, "app.kubernetes.io/instance": RELEASE}
    if spec["selector"]["matchLabels"] != want:
        fail(f"{path.name}: selector must match the chart's pod labels {want}")
    canary = spec["strategy"]["canary"]
    if canary["canaryMetadata"]["labels"] != {"role": "canary"} or canary["stableMetadata"][
        "labels"
    ] != {"role": "stable"}:
        fail(f"{path.name}: pods must be labelled role=canary / role=stable")
    if canary.get("maxUnavailable") != 0:
        fail(f"{path.name}: maxUnavailable must be 0 (never fewer healthy pods mid-release)")
    return canary


def main(stage2: str, stage4: str, template: str) -> None:
    c2 = check_rollout(Path(stage2))
    if not any(step.get("pause") == {} for step in c2["steps"]):
        fail("stage 2/3 Rollout must have a pause with no duration (a human promotes)")
    if "analysis" in c2:
        fail("stage 2/3 Rollout must not use automatic analysis yet")
    print("[OK] Stage 2/3 Rollout: chart recipe, role labels, a human promotes")

    c4 = check_rollout(Path(stage4))
    tmpl = yaml.safe_load(Path(template).read_text())
    names = [t["templateName"] for t in c4.get("analysis", {}).get("templates", [])]
    if names != [tmpl["metadata"]["name"]]:
        fail("stage 4 Rollout must use the analysis template in analysis-template.yaml")
    if any(step.get("pause") == {} for step in c4["steps"]):
        fail("stage 4 Rollout must not wait for a human at each step")
    print("[OK] Stage 4 Rollout: background analysis from the first step")

    t = Thresholds()
    metrics = {m["name"]: m for m in tmpl["spec"]["metrics"]}
    expected = {"error-ratio": t.max_error_ratio, "p95-latency": t.max_p95_seconds}
    for name, limit in expected.items():
        m = metrics.get(name) or fail(f"analysis template has no {name} metric")
        if f"<= {limit}" not in m["successCondition"] or f"> {limit}" not in m["failureCondition"]:
            fail(f"{name}: threshold differs from kitchen.analysis.Thresholds ({limit})")
        if 'role="canary"' not in m["provider"]["prometheus"]["query"]:
            fail(f"{name}: the query must look at canary pods only")
        if m.get("failureLimit") != 1:
            fail(f"{name}: one bad reading must be enough to abort (failureLimit: 1)")
    print("[OK] Analysis thresholds match the laptop conductor (errors <= 1%, p95 <= 0.3 s)")


if __name__ == "__main__":
    main(*sys.argv[1:4])
