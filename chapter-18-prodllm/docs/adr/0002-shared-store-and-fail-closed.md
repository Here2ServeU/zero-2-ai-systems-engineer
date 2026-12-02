# ADR 0002: Budgets, limits and cache in Valkey; fail closed when it's down

**Status:** Accepted · **Chapter:** 18

## Decision
- Stage 1 and Stage 4 keep rate-limit counters, daily token budgets and cached answers in
  **Valkey** (the open-source fork of Redis; Amazon ElastiCache in the cloud). Stage 3 runs one
  copy with an in-memory store.
- Every key expires by itself (one-minute rate windows, two-day budget counters, one-hour cache).
- If Valkey can't be reached, the front door answers **503** to everyone (fail closed) and
  `/ready` fails, so the load balancer stops sending traffic to that copy.

## Why
- With three copies and memory stores, a caller gets three budgets and three rate limits. Shared
  counters are the only correct ones.
- Failing **open** (answering without checking budgets) would turn a cache outage into an
  unlimited bill. For a bank, a short outage is cheaper than an uncapped one.
- Valkey: same protocol as Redis (the `redis` Python client works unchanged), BSD-licensed, and
  ElastiCache prices it below Redis OSS.

## Consequences
- Valkey is now on the critical path: Multi-AZ with automatic failover in prod, the
  `AssistantStoreDown` alert, and a chaos drill (`make chaos`).
- Cached answers are shared across callers. That's fine for policy answers; personal data never
  reaches the cache because questions are redacted before the cache key is computed.
