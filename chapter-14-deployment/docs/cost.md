# Chapter 14: What it costs

| Stage | What runs | Extra cost* |
|---|---|---|
| 1 Local | 2 fraud API containers + nginx + Prometheus + a traffic loop on your laptop | $0 |
| 2 Cloud-ready | Tests and renders | $0 |
| 3 Ship | Argo Rollouts (2 small pods) + 4 fraud API pods (+1 extra during a release, `maxSurge: 1`) + a listener on the platform ALB + a 10-minute traffic pod | ~$0 on top of the platform while pods fit on existing nodes |
| 4 Harden | Bigger pod requests (250m CPU each); the Cluster Autoscaler may add a node | up to one more node: ~$0.04/hour* (t3.medium on-demand) |

\* Practice estimates for `us-east-1`, to plan your budget. Check the AWS Pricing Calculator for
your region; prices change.

**Why canary is cheap:** blue/green doubles the fleet during a release (two full kitchens); a
pod-count canary adds one pod (`maxSurge: 1`).

**Make it cost $0:** `make down`, `make down-controller`, then `make platform-down` in Chapter 10.
