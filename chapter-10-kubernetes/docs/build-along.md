# Chapter 10 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.10.0`: many copies that heal themselves, on any cloud |
| **Block added** | Picture: the **Apartment Building** · Plain words: many copies of the teller, each in its own room, replaced when one gets sick · Real term: **Kubernetes (Deployment, Service, Helm, EKS/AKS/GKE)** |
| **Where it lives** | The centre of the [course map](../../COURSE_MAP.md) · `chapter-10-kubernetes/` |

## You-do checklist
1. `make cluster` (or turn on Docker Desktop's Kubernetes) → `kubectl get nodes` shows `Ready`.
2. `make local` → `make local-test` → `make heal`.
3. `make check` → `make local-helm`.
4. `make platform-up` → `make build ship test`.
5. (Stage 4) `SIGNED_IMAGE=... make harden` → `make harden-policy` → `make test4`.
6. `make down` → `make platform-down`.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make local-test` | `[OK] All checks passed.` |
| 2 | `make check` | four `[OK] rendered` lines and `Stage 2 checks: GREEN` |
| 3 | `make test` | `[OK] Stage 3 checks passed: http://...:8010/health` |
| 4 | `make test4` | `Unsigned image refused (as it should be)` and `Stage 4 checks passed` |

## Stuck? cards
| Error | Fix |
|---|---|
| `ImagePullBackOff` on your laptop | `make local` again: it loads the image into kind/minikube. |
| `Cluster zero2ai-eks-dev not found` | `make platform-up` first (and keep the same `ENV`). |

## Recall question (opens Chapter 11)
*Kubernetes restarts a copy that stops answering. How would you know a copy is answering, but
slowly, or wrongly, before your users tell you?*

## Tiny next step (under 5 minutes)
In `stage-4-harden/values.yaml`, set `topologySpread.enabled: false` and run `make check`. Which
check fails, and why? Put it back.
