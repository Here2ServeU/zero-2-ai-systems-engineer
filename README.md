# Zero to AI/ML Systems Engineering

**Build one real system, one layer at a time: the Fraud-Check Bank. It spots fake payments, runs in the cloud, watches itself, fixes small problems, and answers questions in plain English.**

A hands-on course by **Emmanuel Naweji** · Transformed 2 Succeed (T2S). Plain, everyday words. The first 6 chapters, and the first
2 stages of every other chapter, are free on your own computer.

## Start here

You need no IT experience. Never opened a terminal? Good, you're who this is for.

1. Follow **[START-HERE.md](START-HERE.md)**. Watch one setup video, meet the terminal, and download the course.
2. Open **[Chapter 01](chapter-01-setup/README.md)**. The computer says hello to you, by name.
3. Meet a word you don't know? It's in the [GLOSSARY](GLOSSARY.md).

> **One golden rule:** read the whole step, then do it.

## The promise

> By the end, you take a model from your laptop to a real cloud. You can run it, watch it, fix it, and prove it's ready for customers.

## The one picture

**You build a bank, one block at a time.** First you train the teller. Then you build the bank around it.

| Part | What happens | Chapters |
|---|---|:-:|
| **1. Train the teller** | A model learns to spot fake payments, and answers other programs | 01 to 05 |
| **2. Make it run anywhere** | Pack it, draw the blueprint, open the front door, check every change, run many copies | 06 to 10 |
| **3. Keep it healthy** | Alarms, a night guard, retraining, careful releases, one screen | 11 to 15 |
| **4. Let it talk** | A writing robot that uses the bank's own rules, behind a safe front door | 16 to 18 |

See every block on the [course map](COURSE_MAP.md).

## The journey: 18 chapters

| Chapter | Title | Core idea | You make |
|:-:|---|---|---|
| 01 | [Set Up Your Computer and Say Hello](chapter-01-setup/README.md) | *A program is a list of small steps. The computer does exactly what you type.* | Three tools, and a program that says hello |
| 02 | [Your First Tiny AI Experiment](chapter-02-data/README.md) | *Show it examples. Hide some for the quiz.* | A model that finds pretend fraud |
| 03 | [Teach the Computer to Spot Trouble](chapter-03-models/README.md) | *Count what it missed, not only what it got right.* | A report card, and an odd-one-out finder |
| 04 | [Keep a Tidy Notebook of Your Experiments](chapter-04-mlflow/README.md) | *If you didn't write it down, you can't pick the best one.* | A notebook that writes itself |
| 05 | [Let Other Programs Talk to Your Model](chapter-05-api/README.md) | *One question in, one answer out.* | A front desk other programs can ask |
| 06 | [Pack Your Program into a Box (Docker)](chapter-06-docker/README.md) | *Pack the code and its helpers together. It runs the same anywhere.* | One box that runs anywhere |
| 07 | [The Blueprint Office (Terraform)](chapter-07-terraform/README.md) | *Write it down once. Build it the same way every time.* | One file builds your server, and one command removes it |
| 08 | [The Neighborhood and the Front Door (VPC + Load Balancer)](chapter-08-cloud/README.md) | *One teller can fail. The bank stays open.* | You stopped a server, and no visitor noticed |
| 09 | [The Robot Inspector (CI/CD)](chapter-09-cicd/README.md) | *Check every change the same way, every time.* | No change gets in unchecked |
| 10 | [The Apartment Building (Kubernetes)](chapter-10-kubernetes/README.md) | *Say how many you want. Kubernetes keeps the promise.* | Your app heals itself |
| 11 | [The Health Monitor (Observability)](chapter-11-monitoring/README.md) | *Make a promise you can measure.* | The alarm rings before your customers call |
| 12 | [The Night Guard (AIOps)](chapter-12-aiops/README.md) | *A robot may take small steps. Big steps need a person.* | Your guard takes small steps, and writes them all down |
| 13 | [The Weather Station (Drift and Retraining)](chapter-13-retraining/README.md) | *The world changes. A model doesn't, unless you retrain it.* | Your model keeps up with the world, safely |
| 14 | [The Test Kitchen (Progressive Delivery)](chapter-14-deployment/README.md) | *Serve a few guests first.* | A bad release reaches a few people, then goes away by itself |
| 15 | [The Control Room (Dashboards)](chapter-15-dashboards/README.md) | *Every panel answers a question.* | One screen answers your 3 a.m. questions |
| 16 | [The Translator's Desk (LLM Gateway)](chapter-16-llm/README.md) | *One desk holds the key, and counts every word.* | Your AI has one door, one key and one bill |
| 17 | [The Library (RAG)](chapter-17-rag/README.md) | *Find the page first. Then answer, and show the page.* | Your AI shows the page its answer came from |
| 18 | [The Open-for-Business Sign (Capstone)](chapter-18-prodllm/README.md) | *Working isn't the same as open for business.* | The Fraud-Check Bank is open for business |

Go at your own pace. Tick each chapter off in [PROGRESS.md](PROGRESS.md).

## Every chapter looks the same

A story, three steps, three new words, small steps to type, one thing to break and fix, a lab, a checkpoint, and one sentence to
teach back. Learned Python with T2S? You already know the layout.

## From Chapter 07 on: four stages

| Stage | Question | Where | Cost |
|---|---|---|---|
| **1. Build it locally** | Does it work for me? | Your laptop | Free |
| **2. Make it cloud-ready** | Could it run anywhere, safely? | Your laptop | Free |
| **3. Ship it** | Does it run in a real cloud? | **AWS** (main), Azure or Google Cloud (alternatives) | Costs money while it runs |
| **4. Harden it** | Would a company trust it? | Same cloud | Costs money while it runs |

- **You can stop after Stage 2** and still have the whole idea.
- **Stages 3 and 4 end with `make down`,** so nothing keeps charging you. Using someone else's account? Ask first.
- **`make` is the shortcut, not the lesson.** Every stage shows the real commands first, in **Do it by hand first**.
- **On Windows,** `make` needs [one small setup](START-HERE.md#windows-get-make).

Before your first cloud stage (Chapter 10 Stage 3 onward), build the shared cloud platform once:
**[chapter-10-kubernetes/PLATFORM.md](chapter-10-kubernetes/PLATFORM.md)** (Terraform for the
cluster and image registries, Helm for the add-ons). One shared **Application Load Balancer** is
its front door: open its landing page in your browser (or `curl` it) to reach Grafana,
Prometheus and every chapter's app. It costs money while it runs, and every chapter shows how to
tear it down.

## The jobs behind the chapters

| Chapter | The platform you build | Who builds it at work |
|---|---|---|
| [10: The Apartment Building (Kubernetes)](chapter-10-kubernetes/README.md) | Container platform on Kubernetes (EKS, AKS, GKE) | Platform Engineer, DevOps Engineer |
| [11: The Health Monitor (Observability)](chapter-11-monitoring/README.md) | Observability platform: metrics, traces, SLOs, burn-rate alerts | Site Reliability Engineer (SRE) |
| [12: The Night Guard (AIOps)](chapter-12-aiops/README.md) | Self-healing (AIOps) platform with guardrails | SRE, AIOps Engineer |
| [13: The Weather Station (Drift and Retraining)](chapter-13-retraining/README.md) | MLOps continuous-training platform: drift checks, promotion gates, model registry | MLOps Engineer |
| [14: The Test Kitchen (Progressive Delivery)](chapter-14-deployment/README.md) | Progressive delivery platform: canary, analysis, automatic rollback (Argo Rollouts) | Release Engineer, DevOps Engineer |
| [15: The Control Room (Dashboards)](chapter-15-dashboards/README.md) | Dashboards-as-code and cost visibility platform (Grafana, OpenCost) | SRE, Observability Engineer, FinOps |
| [16: The Translator's Desk (LLM Gateway)](chapter-16-llm/README.md) | LLM gateway: one key, provider adapters, retries, token and cost accounting | AI Engineer, AI Platform Engineer |
| [17: The Library (RAG)](chapter-17-rag/README.md) | Enterprise knowledge (RAG) platform: search, citations, refusal, an evaluation gate | AI Engineer, ML Engineer |
| [18: The Open-for-Business Sign (Capstone)](chapter-18-prodllm/README.md) | Production GenAI front door: keys, budgets, guardrails, shared cache, canary releases, SLOs, a readiness review | LLMOps Engineer, AI Platform Engineer |

## Check your work

| Where | Command | What it tells you |
|---|---|---|
| Chapters 01 to 06 | The **Checkpoint** near the end of the chapter | The exact words you should see |
| Chapters 07 to 18 | `make tools` | Do you have the tools for this chapter? |
| Chapters 07 to 18 | `make check` | Is your work ready for the cloud? Look for `GREEN` |

## Where this course fits

This is **course 11 of 12**. The [Python](https://github.com/Here2ServeU/python-for-ai-ml-systems) course leads to Chapters 01 to 05.
Next: the [ARK Agent Platform](https://github.com/Here2ServeU/agent-platform-course).

---

📚 Get every course at **[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.

## License and attribution

This course is open source under the [MIT License](LICENSE). You are free to use, copy, and adapt this code in your own projects and at work, as long as you keep the copyright and license notice.

**Zero 2 AI Systems Engineer Course** by **Transformed 2 Succeed (T2S)**, taught by **Emmanuel Naweji**, Ph.D. Researcher in applied Agentic AI and Robotics for highly regulated environments.

If this course helped you, a credit like this in your project's README is appreciated:

> Based on the Zero 2 AI Systems Engineer Course by Transformed 2 Succeed (T2S), taught by Emmanuel Naweji.
