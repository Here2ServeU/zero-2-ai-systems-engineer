# Chapter 18 Build-Along Sheet (capstone)

| Field | What it holds |
|---|---|
| **Tag** | `v1.0.0`: the Fraud-Check Bank's assistant is open for business: keys, limits, budgets, guardrails, shared cache, safe releases, SLOs, a dashboard and a readiness review |
| **Block added** | Picture: the **Open-for-Business Sign** · Plain words: one guarded front door for the public, with a guest list, a line manager, a spending limit, a privacy filter and a memory for repeat questions · Real terms: **API gateway pattern, authentication, rate limiting, token budgets, PII redaction, prompt-injection filtering, distributed cache, fail-closed, canary releases, SLOs, production readiness** |
| **Where it lives** | The last block on the [course map](../../COURSE_MAP.md) · `chapter-18-prodllm/` |

## You-do checklist
1. `make local`, `make demo`: read every line.
2. `make load`, then `make chaos`.
3. `make check` → `Stage 2 checks: GREEN`.
4. `make build keys ship test`.
5. `make redis harden test`, `make load-cloud`, `make release NAME=v2`, `make release NAME=v3 BROKEN=bad`.
6. Fill in [the readiness review](readiness.md) with your own evidence.
7. `make down down-redis` (and Chapters 17, 16, 10).

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make demo` | 401, answered, cached, redacted, blocked, refused, budget 429, rate 429 |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make test` | the same eight outcomes, through the platform ALB |
| 4 | `make release NAME=v3 BROKEN=bad` | Rollout `Degraded` (aborted), customers on the stable version |

## Stuck? cards
| Error | Fix |
|---|---|
| `API_KEYS_JSON ... run make local first` | Run `make local`: it writes `stage-1-local/.env` and `keys.txt`. |
| `401` with your key | Keys changed (`make keys` / new `.env`)? Use the newest `keys.txt`. |
| `503 temporarily unavailable` | Valkey is down (fail closed). `make chaos` shows this on purpose. |
