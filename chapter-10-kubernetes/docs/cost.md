# Chapter 10: What it costs

`*` = list prices (us-east-1) when this chapter was built. Estimates, not a quote.

| Stage | What runs | Cost* |
|---|---|---|
| 1 Local | kind or Docker Desktop on your laptop | $0 |
| 2 Cloud-ready | Chart checks, local Helm release | $0 |
| 3 Ship (AWS dev) | EKS control plane + 2 × t3.medium Spot + platform ALB | ~$0.16/hour → a 3-hour session ≈ $0.50 |
| 4 Harden (AWS dev) | Same, plus HPA copies and Kyverno | ~$0.17/hour |
| Forgotten for a month (dev) | Everything above | ~$120 |
| AWS **Free plan** (any env) | Nodes are 2 × m7i-flex.large On-Demand instead (Free plan only launches Free Tier types) | ~$0.32/hour from your credits → a 3-hour session ≈ $1 |
| Forgotten for a month (prod) | 3 × t3.large On-Demand, NAT, KMS, logs | ~$300+ |

Breakdown (per hour*): EKS control plane $0.10 · t3.medium Spot ~$0.013 each · ALB ~$0.0225 + LCUs
· public IPv4 $0.005 each.

**The control plane is charged whether or not anything runs.** `make platform-down` is the
habit that matters.

## Azure and Google Cloud*
- **AKS:** Free tier control plane ($0) + 2 × Standard_B2s (~$0.04/hour each) + a public IP for
  the load balancer. Standard tier (SLA) adds $0.10/hour.
- **GKE Autopilot:** $0.10/hour cluster fee (one zonal/Autopilot cluster per billing account is
  covered by the free tier credit) + per-pod CPU/memory while pods run.

## Make it cost $0
`make down` then `make platform-down` (AWS) · `make down CLOUD=azure` · `make down CLOUD=gcp`.
Check **EKS → Clusters**, **EC2 → Load Balancers**, and **EC2 → NAT gateways** are empty.
