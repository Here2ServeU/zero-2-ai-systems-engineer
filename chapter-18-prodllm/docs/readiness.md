# Production Readiness Review: the Zero2AI Assistant

The capstone's last deliverable. Before anything serves customers, a team walks through a list
like this and attaches **evidence** to every line: a test, a command's output, a link. Tick a box
only when you have run the command yourself and kept the output. Where a line is not done, write
who will do it and by when, or why the risk is accepted.

Service: `prod-llm` (front door) → `rag-api` (library) → `llm-api` (desk) → LLM provider.
Owner: `[PLACEHOLDER: your name]` · Review date: `[PLACEHOLDER: date]` · Environment: `dev | prod`

## 1. Reliability and availability
| | Requirement | Evidence |
|---|---|---|
| [ ] | SLO written down: 99% of questions answered (or honestly refused) by our side | `stage-4-harden/values.yaml` (`assistant-slo`) |
| [ ] | Burn-rate alerts tested | `make check` → `promtool test rules` SUCCESS |
| [ ] | 3+ copies across zones; PDB `minAvailable: 2` | `kubectl -n zero2ai get rollout,pdb prod-llm`; `kubectl get pods -o wide` |
| [ ] | Shared state survives a node loss (Valkey Multi-AZ in prod) | `terraform/prod.tfvars`, `terraform test` |
| [ ] | Store outage fails closed and recovers by itself | `make chaos` output |
| [ ] | Releases go through a canary with automatic abort | `make release NAME=v3 BROKEN=bad` → Rollout `Degraded` |
| [ ] | Load test at expected peak ×2 with no 5xx | `make load-cloud` output: `[PLACEHOLDER: requests/s, p95]` |

## 2. Security and privacy
| | Requirement | Evidence |
|---|---|---|
| [ ] | Only the front door is public, limited to known IP ranges | `kubectl -n zero2ai get ingress` (only `prod-llm`) |
| [ ] | Every request needs an API key; only hashes are stored | ADR 0004; `tests/test_api.py::test_no_valid_key_no_answer` |
| [ ] | Provider keys only in the desk, from Secrets Manager | Chapter 16 `make check`: "the key comes from Secrets Manager" |
| [ ] | Personal data redacted in and out; never in logs | `tests/test_guardrails.py`, `make demo` ("redacted=card") |
| [ ] | Override attempts blocked; passages treated as data | `tests/test_guardrails.py`, Chapter 17 ADR 0003 |
| [ ] | Valkey and RDS: private, encrypted at rest and in transit, password in Secrets Manager | `terraform test` in Chapters 13 and 18 |
| [ ] | Images scanned, signed, verified at admission (Chapters 09–10) | CI image scans; `make verify` in Chapter 09 |
| [ ] | Human sign-in for people (SSO) instead of shared keys | `[PLACEHOLDER: Cognito / company IdP on the ALB, or accepted risk]` |

## 3. Cost
| | Requirement | Evidence |
|---|---|---|
| [ ] | Per-caller daily token budgets | `make demo` (bob → 429) |
| [ ] | Answer length capped; refusals and cache hits cost nothing | Chapter 16 `MAX_OUTPUT_TOKENS`; dashboard "Answered from cache" |
| [ ] | Spend visible and alerted | Chapter 16 `LLMSpendHigh`; dashboard "Estimated LLM spend today" |
| [ ] | Unit cost known | Chapter 15 "Cost per 1,000 fraud checks"; `[PLACEHOLDER: cost per 1,000 questions]` |
| [ ] | Everything has an owner tag and a teardown command | `make down`, `make down-redis`; tag `Project=zero2ai` |

## 4. Operability
| | Requirement | Evidence |
|---|---|---|
| [ ] | Every alert links to a runbook entry | `runbook:` annotations; `docs/runbook.md` |
| [ ] | One dashboard shows the whole chain | Grafana → "Zero2AI Assistant (Chapter 18)" |
| [ ] | A request can be followed across all hops | runbook: "Follow one question through every hop" |
| [ ] | Rollback in one command | `kubectl argo rollouts abort prod-llm`; `helm rollback prod-llm` |
| [ ] | Key rotation tested | `make keys` then `make test` with the new keys |
| [ ] | Quality gate on the books | Chapter 17 `make eval` in CI |

## 5. Decision
`[PLACEHOLDER: Go / No-go, open items with owners and dates, accepted risks and who accepted them]`
