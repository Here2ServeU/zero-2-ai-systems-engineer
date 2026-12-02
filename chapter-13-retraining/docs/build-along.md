# Chapter 13 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.13.0`: the bank notices when customers' behaviour changes and retrains the fraud model, safely |
| **Block added** | Picture: the **Weather Station** · Plain words: watches the weather every week, notices the storm, trains a new model for the new weather, and only lets it serve if it's truly better · Real terms: **data drift, PSI, continuous training, model registry, promotion gates, champion/challenger, lineage, rollback** |
| **Where it lives** | Beside the night guard on the [course map](../../COURSE_MAP.md) · `chapter-13-retraining/` |

## You-do checklist
1. `make local` → MLflow on http://localhost:5013.
2. `make first` → `"decision": "promoted"`, `"trigger": "bootstrap"` (v1).
3. `make calm` → `"decision": "no_drift"`.
4. `make storm` → `"drifted_features": ["merch_txn_ct"]`, champion recall ~0.16 vs challenger ~0.88, v2 promoted.
5. `make strict` → `"decision": "rejected"` (recall_floor). `make status` → v2 is still champion.
6. `make check` → `Stage 2 checks: GREEN`.
7. `make build ship run` → the same story in the cloud, model files in S3.
8. `make db harden run` → `"decision": "awaiting_approval"`; `make approve VERSION=n`; `make rollback`.
9. `make down down-db`.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make storm` | `"decision": "promoted"`, `"previous": "1"` |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make run` | the job's audit line in the cloud; model files under `s3://<bucket>/artifacts` |
| 4 | `make run` after `make harden` | `"decision": "awaiting_approval"`, then `make approve` works |

## Stuck? cards
| Error | Fix |
|---|---|
| `PG_PASSWORD ... run 'make local' first` | Run `make local`: it writes `stage-1-local/.env`. |
| `"decision": "error"` with `Connection refused` | MLflow isn't up yet: `docker compose -f stage-1-local/docker-compose.yml ps`. |
| `No database secret yet` (Stage 4) | Run `make db` first (about 10 minutes). |
