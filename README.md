# Start From Zero — The Beginner's Edition

Welcome. This edition teaches the **exact same skills** as the main book, but rewritten for
someone who has **never** written code, never used AI or machine learning, and has never
touched the cloud or DevOps. No experience needed. We start at *truly* zero.

> This is the beginner edition of *Zero to AI Systems Engineer*. Each chapter folder holds a
> gentle, tiny-step guide **and the runnable scripts** for that chapter, so you can read it,
> run it, and learn at your own pace — no prior experience needed.

## How this edition is different

- **Tiny steps.** Every chapter is broken into small steps. You always know the *one* thing
  to do next.
- **Plain words first.** We explain the idea with an everyday picture (a lunchbox, a robot
  builder, a pen pal) *before* showing any code.
- **Try-it-yourself.** Each chapter ends with little challenges so you *do*, not just read.
- **"If it breaks" help.** Beginners hit errors. We list the common ones and how to fix them.
- **No surprises about money.** Some chapters need accounts that can cost money. Those are
  clearly flagged so you never get a surprise bill.

## The labels you'll see at the top of each chapter

| Label | What it means |
|---|---|
| **Runs free on your laptop** | You can fully do this with just your computer. No account, no money. |
| **Needs the internet** | The chapter talks to something online. |
| **Needs an account that may cost money** | You must sign up somewhere, sometimes with a credit card. **Get permission first if the account isn't yours.** |
| **Easier with a helper the first time** | Setup is fiddly; a more experienced person nearby helps a lot. |
| **Read-along** | Hard or costly to run yourself. Read it to understand *what* the pros do, then move on. You lose nothing by reading instead of running. |

## The journey (18 chapters)

You'll build **one real system, one layer at a time**: a program that spots fake/fraudulent
payments, then learns to run anywhere, watch itself, heal itself, and even answer questions
in plain English.

### Part 1 — Get going (do every step yourself)
1. [Chapter 01 — Set up your computer and say hello](chapter-01-setup)
2. [Chapter 02 — Your very first tiny AI experiment](chapter-02-data)
3. [Chapter 03 — Teach the computer to spot trouble](chapter-03-models)
4. [Chapter 04 — Keep a tidy notebook of your experiments](chapter-04-mlflow)
5. [Chapter 05 — Let other programs talk to your model](chapter-05-api)

### Part 2 — Make it run anywhere
6. [Chapter 06 — Pack your program into a box (Docker)](chapter-06-docker)
7. [Chapter 07 — The Blueprint Office: build servers from files (Terraform)](chapter-07-terraform)
8. [Chapter 08 — The Neighborhood and the Front Door (VPC + load balancer)](chapter-08-cloud)
9. [Chapter 09 — The Robot Inspector: check every change, sign every release (CI/CD)](chapter-09-cicd)
10. [Chapter 10 — The Apartment Building: run many copies safely (Kubernetes)](chapter-10-kubernetes) — builds the **cloud platform** every later chapter runs on

### From Chapter 07 on: one bank, four stages

Everything from Chapter 07 on is one block of a single system, **the Fraud-Check Bank**. The
[course map](COURSE_MAP.md) shows every block, and [PROGRESS.md](PROGRESS.md) tracks yours. Each
chapter takes you through the same four stages:

| Stage | Question | Where | Cost |
|---|---|---|---|
| **1. Build it locally** | Does it work for me? | Your laptop | Free |
| **2. Make it cloud-ready** | Could it run anywhere, safely? | Your laptop | Free |
| **3. Ship it** | Does it run in a real cloud? | **AWS** (main), Azure or Google Cloud (alternatives) | Costs money while it runs |
| **4. Harden it** | Would a company trust it: reliable, secure, cost-efficient, highly available? | Same cloud | Costs money while it runs |

Every chapter has the same layout (`stage-1-local/` … `stage-4-harden/`, `docs/`), the same
`make` commands (`make local`, `make check`, `make ship CLOUD=aws`, `make harden`, `make down`), and
ends with `make down` so nothing keeps charging you. See the
[chapter template](docs/CHAPTER_TEMPLATE.md).

**`make` is the shortcut, not the lesson.** Every stage first shows the real commands behind each
`make` target in a **Do it by hand first** block (`docker`, `helm`, `kubectl`, `terraform` …).
Type them once so you know what happens and can fix it when it breaks; after that, `make` does
the same steps for you. `make help` in any chapter lists the targets.

> **For Windows computer users:** Chapters 07–18 use `make`, which Windows does not include.
> The Makefiles run `bash`, so install `make` in one of these ways (option 1 is recommended):
>
> 1. **WSL (Ubuntu)**: open PowerShell **as Administrator** and run:
>    ```powershell
>    wsl --install          # restart your computer when it finishes, then open "Ubuntu"
>    ```
>    then, inside the Ubuntu window:
>    ```bash
>    sudo apt update && sudo apt install -y make
>    ```
> 2. **Git Bash**: install [Git for Windows](https://git-scm.com/download/win) (it includes Git Bash), then in PowerShell run
>    **one** of these:
>    ```powershell
>    winget install ezwinports.make     # Windows Package Manager (built in to Windows 10/11)
>    choco install make                 # if you use Chocolatey (run as Administrator)
>    scoop install make                 # if you use Scoop
>    ```
>    Close and reopen **Git Bash**, and run every `make` command from Git Bash (not PowerShell or Command Prompt).
>
> Check it worked: `make --version` should print a version number.

> **Every chapter from 07 to 18** is on the four-stage path.

From here on, **every chapter builds a platform that companies hire for**, and each one plugs into
the platform you built in the chapter before:

| Chapter | The platform you build | Who builds it at work |
|---|---|---|
| [10 — The Apartment Building (Kubernetes)](chapter-10-kubernetes) | Container platform on Kubernetes (EKS, AKS, GKE) | Platform Engineer, DevOps Engineer |
| [11 — The Health Monitor (Observability)](chapter-11-monitoring) | Observability platform: metrics, traces, SLOs, burn-rate alerts | Site Reliability Engineer (SRE) |
| [12 — The Night Guard (AIOps)](chapter-12-aiops) | Self-healing (AIOps) platform with guardrails | SRE, AIOps Engineer |
| [13 — The Weather Station (Drift & retraining)](chapter-13-retraining) | MLOps continuous-training platform: drift checks, promotion gates, model registry | MLOps Engineer |
| [14 — The Test Kitchen (Progressive delivery)](chapter-14-deployment) | Progressive delivery platform: canary, analysis, automatic rollback (Argo Rollouts) | Release Engineer, DevOps Engineer |
| [15 — The Control Room (Dashboards as code)](chapter-15-dashboards) | Dashboards-as-code and cost visibility platform (Grafana, OpenCost) | SRE, Observability Engineer, FinOps |
| [16 — The Translator's Desk (LLM gateway)](chapter-16-llm) | LLM gateway: one key, provider adapters, retries, token and cost accounting | AI Engineer, AI Platform Engineer |
| [17 — The Library (RAG)](chapter-17-rag) | Enterprise knowledge (RAG) platform: search, citations, refusal, an evaluation gate | AI Engineer, ML Engineer |
| [18 — The Open-for-Business Sign (capstone)](chapter-18-prodllm) | Production GenAI front door: keys, budgets, guardrails, shared cache, canary releases, SLOs, a readiness review | LLMOps Engineer, AI Platform Engineer |

Before your first cloud stage (Chapter 10 Stage 3 onward), build the shared cloud platform once:
**[chapter-10-kubernetes/PLATFORM.md](chapter-10-kubernetes/PLATFORM.md)** (Terraform for the
cluster and image registries, Helm for the add-ons). One shared **Application Load Balancer** is
its front door: open its landing page in your browser (or `curl` it) to reach Grafana,
Prometheus and every chapter's app. It costs money while it runs, and every chapter shows how to
tear it down.

## Prerequisites: set up your computer

No IT experience needed. Before you start, watch the setup video for your computer.
It installs Git, Python and VS Code, one click at a time.

| Your computer | Video | Length |
|---|---|---|
| Mac | [How to Install Git, Python and Visual Studio Code on Mac](https://www.youtube.com/watch?v=8ZIiXg4XOY0) | about 16 min |
| Windows | [How to Install Git, Python and Visual Studio Code on Windows](https://www.youtube.com/watch?v=f091sbQSv7I) | about 28 min |

> **One change from the videos:** install **Python 3.13**, not the newest Python from the yellow
> button. Some packages don't support the newest one yet.
> [Chapter 01, Step 1](chapter-01-setup/README.md#step-1--install-python) shows how.

More setup videos: [youtube.com/@BuildWithEmmanuelN](https://www.youtube.com/@BuildWithEmmanuelN).

## What you need before Chapter 01

Almost nothing. Just:
- A computer (Windows, Mac, or Linux).
- About 30 minutes for the first setup.
- Curiosity. That's it.

Chapter 01 installs everything else, slowly, one piece at a time.

## One golden rule for beginners

> **Read the whole step, then do it. If something looks scary, it's just a new word — every
> new word is explained in the [GLOSSARY](GLOSSARY.md).**

Open the [GLOSSARY](GLOSSARY.md) in a second tab. Whenever you meet a bold word you don't
know, look it up there.

Start now: [Chapter 01 — Set up your computer and say hello](chapter-01-setup)

---

## License and attribution

This course is open source under the [MIT License](LICENSE). You are free to use, copy, and adapt this code in your own projects and at work, as long as you keep the copyright and license notice.

**Zero 2 AI Systems Engineer Course** by **Transformed 2 Succeed (T2S)**, taught by **Emmanuel Naweji**, Ph.D. Researcher in applied Agentic AI and Robotics for highly regulated environments.

If this course helped you, a credit like this in your project's README is appreciated:

> Based on the Zero 2 AI Systems Engineer Course by Transformed 2 Succeed (T2S), taught by Emmanuel Naweji.
