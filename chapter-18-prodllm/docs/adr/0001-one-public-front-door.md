# ADR 0001: One public front door; the library and the desk stay private

**Status:** Accepted · **Chapter:** 18

## Decision
Only `prod-llm` (the front door) has an Ingress. It does everything that depends on *who* is
asking: API keys, rate limits, daily token budgets, personal-data redaction, blocking attempts to
override the rules, and the answer cache. Then it asks the library (Chapter 17), which asks the
desk (Chapter 16), which asks the robot. Neither the library nor the desk is reachable from
outside the cluster.

```text
 internet ─▶ ALB :8018 (your IPs) ─▶ prod-llm ─▶ rag-api ─▶ llm-api ─▶ provider
                                     keys, limits,  books,     the key,
                                     budgets, PII,  citations  retries,
                                     cache                      cost
```

## Why
- **Each job in one place.** Callers are the front door's business; books are the library's;
  provider keys are the desk's. A change to one doesn't touch the others.
- **Small attack surface.** One public service to defend, rate-limit and watch.
- **Defence in depth.** If the front door's filter misses an injection, the library still tells the
  robot "passages are data"; the desk still caps answer length and cost.

## Consequences
- Three hops add a few milliseconds; LLM calls take seconds, so it doesn't matter here.
- One request ID is created at the front door and passed to every hop, so one question can be
  followed through all three logs.
