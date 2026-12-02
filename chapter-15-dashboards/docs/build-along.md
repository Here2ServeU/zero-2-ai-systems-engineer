# Chapter 15 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.15.0`: the whole bank on one screen, built from code, plus what it costs |
| **Block added** | Picture: the **Control Room** · Plain words: big screens that show every part of the bank at once, and an alarm when the screens themselves go dark · Real terms: **dashboards as code, golden signals, Grafana provisioning, PromQL testing, unit cost, OpenCost** |
| **Where it lives** | Beside the test kitchen on the [course map](../../COURSE_MAP.md) · `chapter-15-dashboards/` |

## You-do checklist
1. `make local` → http://localhost:3015 opens on the Control Room.
2. Try to edit a panel and save: Grafana refuses. Why is that good?
3. `make break` → watch **Errors (5 min)** turn orange, then red; `make fix`.
4. Edit `app/control_room/dashboards.py` (add a panel), `make dashboards`, restart Grafana, see it.
5. `make check` → `Stage 2 checks: GREEN`.
6. `make ship test` → both dashboards in the platform's Grafana, read-only.
7. `make harden`, wait 10 minutes → **Real prices (OpenCost)** fills in. Compare with the estimate.
8. `make down`.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make local` | the Control Room shows copies up, fraud checks per second and decisions by label |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make test` | both dashboard UIDs listed, `[OK] Read-only` |
| 4 | `make harden` | `ReleaseAborted`, `ClusterCpuNearlyFull`, `ControlRoomBlind` in Prometheus → Alerts |

## Stuck? cards
| Error | Fix |
|---|---|
| `GRAFANA_ADMIN_PASSWORD ... run 'make local' first` | Run `make local`: it writes `stage-1-local/.env`. |
| `committed JSON is up to date` test fails | You edited the Python: run `make dashboards`. |
| `metrics nobody produces (typo?)` | Fix the metric name, or add a real metric to `catalog.py` with who produces it. |
