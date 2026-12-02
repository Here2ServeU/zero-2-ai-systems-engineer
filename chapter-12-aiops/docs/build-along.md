# Chapter 12 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.12.0`: a robot that spots trouble coming and takes small, safe, reversible actions |
| **Block added** | Picture: the **Night Guard** · Plain words: watches the monitor all night, adds a teller when the line keeps growing, never does anything big without waking someone · Real terms: **AIOps, anomaly detection, auto-remediation, guardrails, RBAC, kill switch, audit trail** |
| **Where it lives** | Beside the health monitor on the [course map](../../COURSE_MAP.md) · `chapter-12-aiops/` |

## You-do checklist
1. `make demo` → read the four nights.
2. (Chapter 11 `make local` running) `make watch-local` → a JSON report from real numbers.
3. `make check` → `37 passed`, `[OK] RBAC is limited to named objects`.
4. `make build ship run` → a report-only decision in the cloud.
5. `make harden load` → wait 4 minutes → `make run` → `decision: act`, one more copy, an Event.
6. `make run` again → `cooling down`. `make pause` → `make run` → `paused by the kill switch`.
7. `make resume`, `make down`.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make watch-local` | JSON with `"status"` and `"decision": "propose"` or `"none"` |
| 2 | `make check` | `37 passed` and `Stage 2 checks: GREEN` |
| 3 | `make run` | a report; nothing changed (`"mode": "report"`) |
| 4 | `make load` then `make run` | `"decision": "act"`, `"applied": true`, an `AIOpsAct` Event |

## Stuck? cards
| Error | Fix |
|---|---|
| `"reason": "not enough data yet"` | Prometheus needs 3+ minutes of numbers. Wait and run again. |
| `"reason": "cannot read metrics-api"` (Stage 4) | Chapter 11's app isn't deployed: `make ship` in Chapter 11 (or rerun `make harden` here, which deploys it). |

## Recall question (opens Chapter 13)
*The guard watches the teller's speed and load. What would it miss if the world changed, for
example fraudsters started using new tricks the model never saw?*

## Tiny next step (under 5 minutes)
In `app/tests/test_guardrails.py`, add a test that a `MAX_REPLICAS` of 1 never scales anything.
