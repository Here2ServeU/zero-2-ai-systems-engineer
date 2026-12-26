# Course map: the Fraud-Check Bank

**Course 11 of 12** · 18 chapters · go at your own pace

## Part 1 and 2: train the teller (Chapters 01 to 06)

```text
set up -> first try -> judge fairly -> keep notes -> front desk -> pack it
```

| Ch | Title | Core idea | Your win |
|---|---|---|---|
| 01 | [Set Up Your Computer and Say Hello](chapter-01-setup/README.md) | A program is a list of small steps. The computer does exactly what you type. | You wrote a program, and it knows your name. |
| 02 | [Your First Tiny AI Experiment](chapter-02-data/README.md) | Show it examples. Hide some for the quiz. | You trained a model, and gave it a fair quiz. |
| 03 | [Teach the Computer to Spot Trouble](chapter-03-models/README.md) | Count what it missed, not only what it got right. | You can read a model's report card. |
| 04 | [Keep a Tidy Notebook of Your Experiments](chapter-04-mlflow/README.md) | If you didn't write it down, you can't pick the best one. | You never lose a good model again. |
| 05 | [Let Other Programs Talk to Your Model](chapter-05-api/README.md) | One question in, one answer out. | Any program can ask your model a question. |
| 06 | [Pack Your Program into a Box (Docker)](chapter-06-docker/README.md) | Pack the code and its helpers together. It runs the same anywhere. | Your model runs the same on any computer with Docker. |

## The bank (Chapters 07 to 18)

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

> Every chapter from 07 to 18 follows the four-stage path below, and every stage starts with
> **Do it by hand first** (the real commands behind each `make` target).

## The four stages (every chapter, 07–18)

| Stage | Question it answers | Where | Cost |
|---|---|---|---|
| **1. Build it locally** | Does it work for me? | Your laptop | Free |
| **2. Make it cloud-ready** | Could it run anywhere, safely? | Your laptop (no cloud account) | Free |
| **3. Ship it** | Does it run in a real cloud? | **AWS** (main). Azure or Google Cloud as alternatives | Costs money while it runs |
| **4. Harden it** | Would a company trust it? | Same cloud | Costs money while it runs |

Stages 1 and 2 are always free. You can stop after Stage 2 and still understand the whole idea.
Stages 3 and 4 always end with `make down` so nothing keeps charging you.
