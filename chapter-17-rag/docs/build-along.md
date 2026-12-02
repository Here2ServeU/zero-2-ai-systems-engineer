# Chapter 17 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.17.0`: the robot answers from the bank's own policies, with citations, and says "I don't know" when the books are silent |
| **Block added** | Picture: the **Library** · Plain words: before the robot answers, a librarian finds the right pages and hands them over; no pages, no answer · Real terms: **RAG, chunking, embeddings, vector search, retrieval evaluation (hit@k), grounding, citations, refusal** |
| **Where it lives** | Below the translator's desk on the [course map](../../COURSE_MAP.md) · `chapter-17-rag/` |

## You-do checklist
1. `make search Q="..."` (no robot), then `make eval`: read the two misses.
2. `make local`, `make ask`, `make ask Q="Give me a recipe for pancakes."`.
3. Add a question to `app/eval/golden.yaml` that fails; fix it with a thesaurus entry; `make eval`.
4. `make check` → `Stage 2 checks: GREEN`.
5. `make build ship test`, `make harden`, `make down`.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make eval` | `Library exam: PASSED` |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make test` | one answer with `cited`, one `"refused": true` |
| 4 | `make harden` | HPA, PDB, NetworkPolicy, PrometheusRule for `rag-api` |

## Stuck? cards
| Error | Fix |
|---|---|
| `Library exam: FAILED` | Read the `MISS` lines; add a thesaurus entry or fix the book; never lower the bar without a reason. |
| `gateway unreachable` | Chapter 16's `llm-api` isn't running (`make ship` deploys it). |
