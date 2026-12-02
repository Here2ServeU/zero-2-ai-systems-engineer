# Chapter 12: What it costs

| Stage | What runs | Extra cost* |
|---|---|---|
| 1 Local | Python on your laptop (plus Chapter 11's containers for `watch-local`) | $0 |
| 2 Cloud-ready | Tests and renders | $0 |
| 3–4 Ship/Harden | A CronJob pod for a few seconds every 2–5 minutes on the Chapter 10 platform | ~$0 on top of the platform |

The real cost risk of AIOps is **what it scales**: each extra copy it adds uses node capacity, and
enough of them make the Cluster Autoscaler add a node (~$0.013/hour* Spot t3.medium in dev).
`MAX_REPLICAS` and `APPROVAL_ABOVE` are the cost guardrails.

**Make it cost $0:** `make down`, `make down` in Chapter 11, then `make platform-down` in Chapter 10.
