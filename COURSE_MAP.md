# The Course Map: the Fraud-Check Bank

From Chapter 07 on, everything you build is one part of a single town: **the Fraud-Check Bank**.
Inside the bank sits the teller you built in Chapters 01–06: the **fraud API**, which looks at a
payment and says `LEGIT` or `FRAUD`.

Each chapter adds **one block** to the bank. Every block has three names:

- the **picture** (what it is like in the bank),
- the **plain words** (what it does), and
- the **real term** (what engineers call it, so you can search for it and say it in interviews).

```text
                         THE FRAUD-CHECK BANK  (Chapters 07-18)

   [07 Blueprint office] ── draws every building before it is built
            │
   [08 Neighborhood + front door] ── streets, gates, and a door that shares visitors
            │
   [09 Robot inspector] ── checks every change before it moves in
            │
   [10 Apartment building] ── many copies of the teller, each in its own room
            │
   ┌────────┼────────────────┬──────────────────┐
[11 Health monitor]   [12 Night guard]   [13 Weather station]
 checks the pulse      fixes trouble      notices when the world changes
            │
   [14 Test kitchen] ── new recipes tried on a few guests first
            │
   [15 Control room] ── big screens that show the whole bank
            │
   [16 Translator's desk] ── talks to the smart writing robot
            │
   [17 Library] ── lets the robot read the bank's own notes
            │
   [18 Open-for-business sign] ── the whole bank, running for real
```

| Ch | Picture | Plain words | Real term | Tag |
|---|---|---|---|---|
| 07 | Blueprint office | Describe servers in files, then build them | Infrastructure as Code (Terraform) | `v0.7.0` |
| 08 | Neighborhood + front door | A private network and a door that shares visitors across servers | VPC, subnets, load balancer, Auto Scaling group | `v0.8.0` |
| 09 | Robot inspector | A robot that tests, scans, and ships every change | CI/CD (GitHub Actions), OIDC, container registry | `v0.9.0` |
| 10 | Apartment building | Run many copies safely | Kubernetes (EKS / AKS / GKE) | `v0.10.0` |
| 11 | Health monitor | Measure how the system is doing | Observability (OpenTelemetry, Prometheus) | `v0.11.0` |
| 12 | Night guard | Spot trouble and fix it | AIOps, auto-remediation | `v0.12.0` |
| 13 | Weather station | Notice when the data changes and retrain | Drift detection, MLOps, continuous training | `v0.13.0` |
| 14 | Test kitchen | Release to a few users first | Progressive delivery (canary, blue/green) | `v0.14.0` |
| 15 | Control room | Watch everything on one screen | Dashboards and alerting (Grafana) | `v0.15.0` |
| 16 | Translator's desk | Talk to a large language model safely | LLM gateway | `v0.16.0` |
| 17 | Library | Answer from your own documents | RAG (retrieval-augmented generation) | `v0.17.0` |
| 18 | Open-for-business sign | Run the whole thing for real | Production LLMOps (capstone) | `v1.0.0` |

Your progress is tracked in [PROGRESS.md](PROGRESS.md).

> Chapters 07–12 have been rebuilt on the four-stage path below. Chapters 13–18 are being moved
> to the same path next; until then they keep their three-phase layout (`README.md`,
> `cloud/README.md`, `cloud/PRODUCTION.md`).

## The four stages (every chapter, 07–18)

| Stage | Question it answers | Where | Cost |
|---|---|---|---|
| **1. Build it locally** | Does it work for me? | Your laptop | Free |
| **2. Make it cloud-ready** | Could it run anywhere, safely? | Your laptop (no cloud account) | Free |
| **3. Ship it** | Does it run in a real cloud? | **AWS** (primary). Azure or Google Cloud as alternatives | Costs money while it runs |
| **4. Harden it** | Would a company trust it? | Same cloud | Costs money while it runs |

Stages 1 and 2 are always free. You can stop after Stage 2 and still understand the whole idea.
Stages 3 and 4 always end with `make down` so nothing keeps charging you.
