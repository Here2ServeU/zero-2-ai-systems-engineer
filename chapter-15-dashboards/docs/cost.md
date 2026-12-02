# Chapter 15: What it costs

| Stage | What runs | Extra cost* |
|---|---|---|
| 1 Local | Fraud API + Prometheus + Grafana + a traffic loop on your laptop | $0 |
| 2 Cloud-ready | Tests, PromQL checks, renders | $0 |
| 3 Ship | Two ConfigMaps (the platform's Grafana and Prometheus already run); Chapter 11's app if it wasn't running | ~$0 on top of the platform |
| 4 Harden | + OpenCost (2 small containers) + a few thousand more Prometheus series | ~$0 while it fits on existing nodes |

\* Practice estimates; check the AWS Pricing Calculator for your region.

**The hidden cost of dashboards** is Prometheus memory: every label value on every metric is a new
series. Watch **The cost of watching** row; never put user IDs or transaction IDs in labels.

**Make it cost $0:** `make down` here, `make down` in Chapter 11 (if `make ship` started it), then
`make platform-down` in Chapter 10.
