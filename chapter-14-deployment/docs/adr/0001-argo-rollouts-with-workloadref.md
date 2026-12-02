# ADR 0001: Argo Rollouts runs the pods; the shared chart's Deployment is only the recipe

**Status:** Accepted · **Chapter:** 14

## Decision
Install Argo Rollouts. The fraud API is still a release of the shared chart, but with
`replicaCount: 0`; an Argo **Rollout** (`workloadRef` → that Deployment) runs the pods and moves
them from the old pod template to the new one in steps. Pods carry `role=stable` or
`role=canary`; the chart's ServiceMonitor copies that label onto every metric.

## Why
- **Same chart for every chapter.** No Rollout template in the chart; Chapters 10–13 are untouched,
  and `helm upgrade` stays the way you ship.
- **Rollouts know how to stop.** A plain Deployment rolls forward even when the new version is
  failing; a Rollout pauses, analyses, aborts, and sends everyone back to the stable pods.
- **The analysis runs in the cluster**, next to Prometheus, so a release is judged even if your
  laptop is closed.

## Alternatives considered
| Option | Why not (here) |
|---|---|
| Two Helm releases + ALB weighted target groups (the old Chapter 14) | Exact percentages, but every step and every rollback is a manual script; nothing watches the numbers |
| Flagger | Same idea; needs a service mesh or ingress controller integration for its traffic shifting |
| Argo traffic routing via the ALB controller | Exact %, but needs two Services and ALB-specific annotations; pod-count canary is enough to learn the loop |

## Consequences
- Traffic split follows **pod count**: 1 canary of 4 pods ≈ 25%. Small percentages (1%) need
  traffic routing (ALB, NGINX, Gateway API) instead.
- `helm upgrade` finishes in seconds and says "deployed" even for a version the Rollout will
  reject. The Rollout's status, not Helm's, is the truth.
- After an abort, the recipe (Deployment) still says "new version"; `make undo` (`helm rollback`)
  puts it back.
