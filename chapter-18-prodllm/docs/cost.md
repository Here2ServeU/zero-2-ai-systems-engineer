# Chapter 18: What it costs

| Stage | What runs | Extra cost* |
|---|---|---|
| 1 Local | Four containers; `PROVIDER=fake` is free | $0 (or tokens with a real provider) |
| 2 Cloud-ready | Tests, rule tests, Terraform tests with a mock AWS | $0 |
| 3 Ship | One front door pod + Chapters 16–17 + a listener on the platform ALB + one secret | ~$0.40/month* for the secret, + tokens |
| 4 Harden | 3–8 front door pods; Valkey `cache.t4g.micro` (1 node in dev, 2 in prod); one more secret | ~$0.016/hour* (~$12/month*) per Valkey node; pods ~$0 while they fit on existing nodes |

\* Practice estimates for `us-east-1` on-demand prices, to plan your budget. Check the AWS
Pricing Calculator for your region; prices change.

**What the front door saves:** the cache answers repeated questions with **zero** tokens; refusals
cost zero tokens (Chapter 17); per-caller daily budgets cap the worst case; `MAX_OUTPUT_TOKENS`
(Chapter 16) caps each answer. The dashboard's "Answered from cache" and "Estimated LLM spend today"
show the effect.

**Make it cost $0:** `make down` and `make down-redis` here; `make down` in Chapters 17 and 16;
then `make platform-down` in Chapter 10. Delete the two secrets if you won't come back:
`aws secretsmanager delete-secret --secret-id zero2ai/dev/frontdoor-api-keys --force-delete-without-recovery`.
