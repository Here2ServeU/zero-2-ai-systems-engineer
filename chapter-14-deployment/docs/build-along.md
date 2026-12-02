# Chapter 14 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.14.0`: new versions reach a few customers first and roll back by themselves when they misbehave |
| **Block added** | Picture: the **Test Kitchen** · Plain words: new recipes go to a few tables first; if guests make a face, the kitchen goes back to the old recipe before anyone else tastes it · Real terms: **progressive delivery, canary, blue/green, automated analysis, rollback, Argo Rollouts** |
| **Where it lives** | Beside the weather station on the [course map](../../COURSE_MAP.md) · `chapter-14-deployment/` |

## You-do checklist
1. `make local`, wait 30 s, `make split` → all `stable`.
2. `make good` → 10% → 25% → 50% → PROMOTED. `make split` → all `canary`.
3. `make bad` → ROLLED BACK at 10%. `make slow` → ROLLED BACK on p95.
4. `make bluegreen GREEN_ERROR_RATE=0.2` → switched, then switched back.
5. `make check` → `Stage 2 checks: GREEN`.
6. `make ship traffic release` → paused at 25%; `make promote` twice → Healthy.
7. `make harden traffic`, `make release VERSION=v3 BROKEN=bad` → Degraded (aborted) by itself; `make undo`.
8. `make down down-controller`.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make bad` | `ROLLED BACK` with `"failed_at": 10` |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make release` | Rollout `Paused` at 25%, `make promote` moves it on |
| 4 | `make release VERSION=v3 BROKEN=bad` | Rollout `Degraded`, AnalysisRun `Failed` on `error-ratio` |

## Stuck? cards
| Error | Fix |
|---|---|
| `INCONCLUSIVE only 0 requests` (laptop) | Prometheus needs ~30 s of numbers after `make local`; the `customers` container must be running. |
| `kubectl argo rollouts: unknown command` | Install the kubectl plugin (link in README Stage 3). |
| Stage 4 release pauses instead of finishing | No traffic: `make traffic`, then `make promote` once you've seen healthy numbers. |
