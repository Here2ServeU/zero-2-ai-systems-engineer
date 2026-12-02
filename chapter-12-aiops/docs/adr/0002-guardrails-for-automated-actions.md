# ADR 0002: The robot acts only inside guardrails

**Status:** Accepted · **Chapter:** 12 (Stage 4)

## Context
Automated remediation can turn a small incident into a big one (scaling loops, fighting the
autoscaler, acting on bad data).

## Decision
| Guardrail | Value | Why |
|---|---|---|
| Report mode by default | `MODE=report` until Stage 4 | Earn trust by watching its proposals first |
| One small step | +1 copy | Small blast radius |
| Hard cap | `MAX_REPLICAS=5` and the HPA's `maxReplicas` | Can't run up the bill |
| Cooldown | 10 minutes, stored as an annotation on the target | Can't loop; survives restarts |
| Human approval | above 4 copies it only **proposes** | Big changes are a person's call |
| Kill switch | ConfigMap `aiops-control` `paused=true` | Any on-call can stop it in one command |
| Least privilege | RBAC on **named** objects only | It can touch metrics-api, nothing else |
| Audit | one JSON line per run + a Kubernetes Event on the target | `kubectl describe deployment metrics-api` shows what it did and why |

## Consequences
- With an HPA, the guard raises `minReplicas` instead of fighting the autoscaler.
- The next `helm upgrade` of metrics-api resets `minReplicas`; Helm stays the source of truth.
