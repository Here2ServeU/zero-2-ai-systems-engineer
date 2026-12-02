# Chapter 07: What it costs

Numbers marked `*` are list prices for `us-east-1` written down when this chapter was built.
They are estimates, not a quote. Check the [AWS Pricing Calculator](https://calculator.aws/)
and your own **Billing → Bills** page for the truth.

| Stage | What runs | Per hour* | If you forget it for a month (730 h)* |
|---|---|---|---|
| 1 Local | A container on your laptop | $0 | $0 |
| 2 Cloud-ready | Tests, scans, optional LocalStack | $0 | $0 |
| 3 Ship (dev) | `t3.micro` + 10 GB gp3 disk + public IPv4 | ~$0.016 | ~$11.50 |
| 4 Harden (prod) | `t3.small` + disk + IPv4 + 1-min metrics + 3 alarms | ~$0.030 | ~$22 |
| State bucket | A few KB in S3 | ~$0 | a few cents |

Breakdown (per month*): `t3.micro` $7.59 · `t3.small` $15.18 · 10 GB gp3 $0.80 ·
public IPv4 $3.65 · detailed monitoring ~$2.10 · 3 alarms $0.30.

New accounts on the Free plan get credits that cover a few hours of this many times over.

## How to make it cost $0

1. `make down CLOUD=aws ENV=dev` (and `ENV=prod` if you ran Stage 4).
2. Check **EC2 → Instances** in **us-east-1**: nothing should say *Running*.
3. When you finish Chapter 09 too: `make down-state`.

## Azure and Google Cloud*

| Cloud | Size | Per month if left running* |
|---|---|---|
| Azure | `Standard_B1s` + public IP | ~$11 (750 free hours/month for 12 months on new accounts) |
| Google Cloud | `e2-micro` in us-central1/us-west1/us-east1 | always-free allowance covers one; the external IPv4 address may still cost ~$3 |
