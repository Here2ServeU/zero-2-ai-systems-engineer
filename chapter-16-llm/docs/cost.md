# Chapter 16: What it costs

| Stage | What runs | Extra cost* |
|---|---|---|
| 1 Local | One container. `PROVIDER=fake`: $0. A real provider: you pay per token | $0, or a fraction of a cent per question* |
| 2 Cloud-ready | Tests with a fake HTTP server | $0 |
| 3 Ship | One small pod on the Chapter 10 platform; `PROVIDER=fake` is free | ~$0 on top of the platform + tokens |
| 4 Harden | 2–4 pods | ~$0 while they fit on existing nodes + tokens |

\* Practice estimates. Token prices differ by provider and model and change often; check the
provider's price list and set `PRICE_INPUT_PER_MTOK` / `PRICE_OUTPUT_PER_MTOK` so the
`llm_cost_usd_total` counter matches your bill.

**What drives the bill:** output tokens usually cost several times input tokens. `MAX_OUTPUT_TOKENS`
(512 by default, enforced by the gateway) is the simplest cost control there is.

**Make it cost $0:** `make down`, and `make local-down` with `PROVIDER=fake`. Revoke keys you no
longer use in the provider's console.
