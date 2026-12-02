# Chapter 13: What it costs

| Stage | What runs | Extra cost* |
|---|---|---|
| 1 Local | PostgreSQL + MLflow + a job container on your laptop | $0 |
| 2 Cloud-ready | Tests, Terraform tests with a mock AWS, chart renders | $0 |
| 3 Ship | One MLflow pod (~0.1 vCPU, 0.5 GB) + a weekly job of a few minutes on the Chapter 10 platform; model files in S3 (a few MB) | ~$0 on top of the platform |
| 4 Harden | + RDS `db.t4g.micro` PostgreSQL, 20 GB gp3, single zone, 7 days of backups; + one Secrets Manager secret | ~$0.016/hour* (~$12/month*) for the database, ~$0.40/month* for the secret |

\* Practice estimates for `us-east-1` on-demand prices, to plan your budget. Check the AWS
Pricing Calculator for your region; prices change.

**Where the money goes in production:** Multi-AZ (`prod.tfvars`) roughly doubles the database
price. The retrain job itself is cheap because it runs for minutes a week, and in dev it
already runs on Spot: the platform's dev nodes are Spot (cheap, can be taken back). In prod
they're On-Demand; because the job is interruptible and retried next week, a separate Spot node group
with a taint and a matching toleration is a safe saving there.

**Make it cost $0:** `make down` and `make down-db` here, then `make platform-down` in Chapter 10.
The database is the one thing that keeps billing if you only tear down the cluster.
