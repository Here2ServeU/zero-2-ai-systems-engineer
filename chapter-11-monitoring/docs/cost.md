# Chapter 11: What it costs

`*` = estimates when this chapter was built.

| Stage | What runs | Extra cost* |
|---|---|---|
| 1 Local | 5 containers on your laptop | $0 |
| 2 Cloud-ready | Tests, promtool, chart renders | $0 |
| 3–4 Ship/Harden | One more Helm release on the Chapter 10 platform; Prometheus already runs there | ~$0 on top of the platform (~$0.16/hour*) |

Prometheus storage in the platform is 2 days in dev (no disk) and 15 days on a 20 GB volume in prod
(~$1.60/month*).

**Managed alternatives*:** Amazon Managed Service for Prometheus charges per metric sample
ingested (~$0.90 per 10 million) and per GB stored; Azure Monitor and Google Managed Prometheus
charge per sample ingested. Fewer labels and longer scrape intervals are the main cost levers.

**Make it cost $0:** `make down`, then `make platform-down` in Chapter 10.
