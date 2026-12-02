# Chapter 16 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.16.0`: one safe door between the bank and any LLM provider |
| **Block added** | Picture: the **Translator's Desk** · Plain words: one desk talks to the smart writing robot for everyone, keeps the robot's phone number (the key) in a drawer, counts every word and its price · Real terms: **LLM gateway, provider adapters, API keys in a secret store, retries with backoff, token accounting, cost alerts** |
| **Where it lives** | Below the control room on the [course map](../../COURSE_MAP.md) · `chapter-16-llm/` |

## You-do checklist
1. `make local`, `make ask`, `make metrics` (free: the practice provider).
2. With a key: `export ANTHROPIC_API_KEY=...`, `make local PROVIDER=anthropic`, `make ask Q="..."`.
3. `make check` → `Stage 2 checks: GREEN`.
4. `make build ship test` (free, `PROVIDER=fake`), then with your key in Secrets Manager:
   `make ship PROVIDER=anthropic test`.
5. `make harden`, then `make down`.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make ask` | JSON with `text`, `usage`, `cost_usd` |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make test` | `helm test passed` and an answer through the tunnel |
| 4 | `make harden` | an HPA, a PDB, a NetworkPolicy and a PrometheusRule for `llm-api` |

## Stuck? cards
| Error | Fix |
|---|---|
| `Set ANTHROPIC_API_KEY in this terminal first` | `export ANTHROPIC_API_KEY=...` in the same terminal, then `make local PROVIDER=anthropic`. |
| `anthropic answered HTTP 401` | Wrong or revoked key. Make a new one in the provider's console. |
| `anthropic answered HTTP 404` | The model name was retired: set `LLM_MODEL` to a current one from the provider's list. |
