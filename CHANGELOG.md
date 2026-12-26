# Changelog

All notable changes to this course. Versions follow [Semantic Versioning](https://semver.org/);
each chapter from 07 on is one minor version (`v0.7.0` … `v0.17.0`), and the capstone is `v1.0.0`.

## [Unreleased]

### Changed (every chapter: one layout)
- All 18 chapters now follow the same layout as Python for AI/ML Systems: core idea, story, three steps, three new words, a guess
  before you run, one thing to break and fix, a lab, a checkpoint, a self-check, and one sentence to teach back.
- Folder names, step numbers, stages, `make` commands and code are the same, so older videos and links still work.
- New [START-HERE.md](START-HERE.md) with the Terminal Bridge. The Windows `make` setup is there once, not in 13 places.
- `COURSE_MAP.md` and `PROGRESS.md` now include Chapters 01 to 06.

### Fixed (numbers that didn't match the code, Chapters 02-04, 06)
- Chapter 02 prints `Rec:1.000`, not `0.800`. Chapter 03 has 10 frauds, not 41, and catches 2 of 2. Chapter 04 prints
  `Recall: 1.000`, and its three trees tie. The pages now say so, and say why a perfect score on easy data proves little.
- Chapter 03: a challenge with `amounts>900` crashed, because it left only 1 fraud. Another changed one number where three were needed.
- Chapter 04: `--criterion` defaults to `gini`, not `entropy`.
- Chapter 06: `docker stop` doesn't bring a container back with `restart: unless-stopped`. That challenge is now about the health check.

### Fixed (Windows setup, Chapters 01-05)
- `pip install` no longer fails on pandas (`Encountered error while generating package metadata`, then
  `No module named 'pandas'`). Chapter 04's MLflow needs pandas 2, which has no Windows package for
  Python 3.15, for ARM or for 32-bit. Chapter 01 now installs 64-bit Python 3.13, and Chapters 02-05 build
  their virtual environment with it.
- New `chapter-01-setup/check_setup.py` says `READY` or `NOT READY` before anything is installed.
- Windows commands are now separate PowerShell lines (no `&&`), and Chapter 01 has a Windows install help table.
- Chapter 05 has PowerShell versions of its `curl` commands.
- Chapters 02-05 have Git Bash steps and say to use `python`, not `py`, once the toolbox is on. Chapter 04
  checks that MLflow is installed before the first run.
- `.gitignore` now covers `venv/`.

### Fixed (Chapter 10 platform)
- The platform now builds on AWS's **Free plan**. That plan only launches Free Tier instance types, so the
  dev node group (t3.medium Spot) failed about 15 minutes into `terraform apply` with
  `AsgInstanceLaunchFailures ... The specified instance type is not eligible for Free Tier`.
  `platform-up.sh` now asks AWS which plan the account is on (`aws freetier get-account-plan-state`). On
  the Free plan it adds `terraform/eks/environments/free-plan.tfvars` (2 × m7i-flex.large On-Demand,
  paid from credits). `check-aws-permissions.sh` says which plan it found, and on the Free plan checks
  that the node type is Free Tier eligible in your region before anything is built. Paid-plan accounts
  are unchanged. If you hit the error: `git pull`, then re-run `platform-up.sh`; Terraform replaces only
  the failed node group.
- `platform-up.sh` first checks that your AWS login has every permission the platform needs
  (`scripts/check-aws-permissions.sh`, also `make check-aws`). The check uses the IAM policy simulator, so
  it is free and changes nothing. A missing permission now stops the script in about 10 seconds, before
  anything is built, instead of 15 minutes into `terraform apply` with paid resources running. It lists
  what's missing and writes a ready-to-attach policy to `.zero2ai/<env>/missing-aws-permissions.json`.
  Found with an IAM user that could create the LLM secret but not tag it (`secretsmanager:TagResource`).
- `scripts/delete-vpc.sh` deletes a leftover VPC and everything in it, for `VpcLimitExceeded` (5 VPCs
  per region) and for a destroy that ends in `DependencyViolation`. Before it deletes anything, it
  refuses the default VPC, a VPC that isn't in `AWS_REGION`, and a VPC that still holds an EKS cluster,
  an RDS database or ElastiCache. It deletes Auto Scaling groups first, so their servers aren't
  replaced, and network interfaces nothing uses. If the VPC still won't go, it lists what's left.
  PLATFORM.md explains it step by step under "Clean up a leftover VPC", and the Stuck? tables in
  Chapters 08 and 10 link there.
- `modules/pod-identity-role`: a new `attach_inline_policy` flag decides whether to create the inline policy.
  Before, the module decided by checking `inline_policy_json`, which failed with `Invalid count argument`
  when the policy contained an ARN that isn't known until apply (the MLflow bucket).

### Fixed (CI)
- Chapter 14 Stage 1: `make bad` could pass the 10% check and only roll back at 25%. Each step now waits
  60 s, as long as the check looks back, so traffic from the previous release is never counted (CI waited
  30 s). Chapter 11's API also starts its `/predict` 500 counter at 0, so Prometheus sees the first errors.
- Chapter 09-18 images install Debian's security updates at build time, and CI never reuses a cached
  runtime stage. Fixes the grype failures on CVE-2026-150246 (`passwd`, `login.defs`).
- Chapter 13 Stage 1: the PostgreSQL volume is mounted at `/var/lib/postgresql`, as version 18+
  requires. If you ran this stage with an older version, run `make local-down` first (it deletes the
  laptop registry).
- `.gitleaksignore`: the reviewed README example tags are listed under their current commit hash.

### Removed (cleanup)
- `chapter-10-kubernetes/fraud-api/`: the old Chapter 06 copy; nothing used it after Chapter 14 moved
  to Chapter 09's image.
- Root `data/fintech_transactions.csv` (an exact copy of Chapter 03's) and root `requirements.txt`
  (out of date; each chapter installs its own list).
- `chapter-02-data/logs/experiments.txt`: a run log the training script writes; now gitignored.

### Changed (Batch 4: Chapters 16-18 on the four-stage path)
- **Chapter 16 (LLM gateway):** one tested Flask gateway over plain httpx with adapters for three
  providers plus a fake one (no key, no cost), retries with backoff and jitter, timeouts, token and
  cost counters, and no prompts in logs. Stage 3 reads the provider keys from Secrets Manager through
  External Secrets; Stage 4 adds unit-tested alerts for errors, latency, spend and missing keys.
- **Chapter 17 (RAG):** a small, explainable retriever (chunking, a hashing embedder, cosine search)
  over a practice bank's policy pages, built into the image, answering only from its sources and
  refusing below a score. An eval set (hit@3, refusals) gates every change; it calls Chapter 16's
  gateway, never a provider directly.
- **Chapter 18 (Production assistant):** a front door with hashed API keys, per-user rate limits
  and token budgets, PII redaction, prompt-injection blocking and a cache, kept in Valkey and failing
  closed. Stage 4: ElastiCache Valkey (Terraform + mock tests), an Argo canary judged by SLO numbers,
  burn-rate alerts, a dashboard, a load test and a readiness review.
- "Do it by hand first" now covers Chapters 16-18 too.
- `validate-chart.sh` renders the Chapter 16-18 values; `PLATFORM.md` and the platform Terraform
  speak of stages and list Chapter 18's port.
- New CI workflow `ch16-18-ci.yml`; Dependabot watches the new folders.

### Fixed (Batch 4)
- Chapter 13 cost notes: the retrain job already runs on Spot nodes in dev.

### Removed (Batch 4)
- The old `cloud/` folders and single-file apps of Chapters 16-18.

### Changed (Batch 3: Chapters 13-15 on the four-stage path)
- **Chapter 13 (Drift & retraining):** a tested pipeline: PSI drift check against the
  champion's own training data, a challenger trained on recent labelled transactions, promotion
  gates (data sanity, recall/precision floors, never worse than the champion on the same rows),
  and an MLflow registry with `champion` / `candidate` / `previous` aliases and lineage tags.
  Stage 1: PostgreSQL + MLflow + the job in Docker Compose (calm, storm and strict runs).
  Stage 3: MLflow on EKS with model files in S3 through Pod Identity and no public entrance.
  Stage 4: the registry on RDS PostgreSQL (Terraform + mock tests), its password only in Secrets
  Manager via External Secrets, 2 MLflow copies, human approval, alerts, one-command rollback.
- **Chapter 14 (Progressive delivery):** a laptop "conductor" (canary steps, blue/green, judged
  with Chapter 11's SLO numbers; pause on no data) and, in the cloud, Argo Rollouts 1.10.2 taking
  over the shared chart's pods through `workloadRef`: manual promotion in Stage 3, Prometheus
  analysis with automatic abort in Stage 4. A check keeps Argo's thresholds equal to the laptop's.
- **Chapter 15 (Dashboards):** dashboards as Python code (a small builder), tested against a
  catalog of real metrics, every query syntax-checked by promtool, loaded read-only on the laptop
  and through the Grafana sidecar on the cluster. A Platform & Cost dashboard with a unit cost
  (per 1,000 fraud checks); Stage 4 adds OpenCost and unit-tested alerts for the control room itself.
- **"Do it by hand first" in every four-stage chapter (07-15)**: each stage's BUILD IT shows the
  real commands its `make` targets run, then "Next time, `make <target>` does this for you".
  `make help` points to it.
- **Shared chart 1.2.0** (backward-compatible): `serviceMonitor.podTargetLabels`.
- New CI workflow `ch13-15-ci.yml`.

### Fixed (Batch 3)
- Chapters 13 and 15 Stage 1: compose values containing `: ` are quoted (`docker compose config` failed).
- Chapter 13: the MLflow server uses psycopg 3 (SQLAlchemy 2.1 picks it for `postgresql://` URLs).

### Removed (Batch 3)
- `chapter-13-retraining/cloud/` and the single-file scripts and workflow example;
  `chapter-14-deployment/cloud/` and `src/`; `chapter-15-dashboards/cloud/` and the single-file app.

### Changed (Batch 2: Chapters 10-12 on the four-stage path)
- **Chapter 10 (Kubernetes):** runs Chapter 09's cloud-ready image (gunicorn on 8000, `/ready`,
  user 10001) in every stage. Stage 1: kind (3 nodes, 2 pretend zones) or Docker Desktop with
  plain YAML. Stage 2: the shared chart with layered values per stage, rendered and
  schema-checked offline. Stage 3: the existing EKS platform Terraform + `make build ship test`,
  with runnable AKS and GKE Autopilot alternatives (Terraform + registry). Stage 4: HPA, PDB,
  zone spread, NetworkPolicy, and **Kyverno refusing any fraud-api image not signed by the
  Chapter 09 release workflow** (new read-only ECR Pod Identity role for Kyverno).
- **Chapter 11 (Observability):** the fraud API now reports the golden signals at `/metrics`
  (multiprocess-safe under gunicorn, bounded labels) and sends OpenTelemetry traces. Stage 1:
  app + Prometheus + Grafana + Jaeger + traffic in Docker Compose, with break/slow drills.
  Stage 2: a 99.5% SLO with multi-window burn-rate alerts, unit-tested with promtool (5
  scenarios). Stages 3-4: ServiceMonitor, PrometheusRule, dashboard as code, an in-cloud alert
  drill; Azure Monitor and Google Managed Prometheus equivalents.
- **Chapter 12 (AIOps):** the night guard rewritten as a tested package (engine, guardrails,
  Prometheus source, Kubernetes client, watcher). Report-only until Stage 4; then +1 copy per
  action, a cap, a 10-minute cooldown stored on the target, human approval above 4 copies, a
  ConfigMap kill switch, RBAC on named objects only, and an audit trail in Kubernetes Events.
- **Shared chart 1.1.0** (backward-compatible): `probes.readinessPath`, ServiceMonitor on the main
  port when `metricsPort` is 0 (and NetworkPolicy lets Prometheus in), `prometheusRule.groups`.
- New CI workflow `ch10-12-ci.yml`; `validate-chart.sh` renders the new stage values.

### Removed (Batch 2)
- `chapter-10-kubernetes/cloud/` (phases 2A/2B/3), `chapter-11-monitoring/cloud/` and the
  single-file apps, `chapter-12-aiops/cloud/` and the single-file scripts. Their content moved
  into the four stages.


### Changed (Batch 1: Chapters 07-09)
- **Chapters 07–09 rebuilt on the four-stage path**: build it locally → make it cloud-ready →
  ship it (AWS, with Azure and Google Cloud alternatives) → harden it. Each chapter now has a
  `Makefile`, `stage-1-local/` … `stage-4-harden/`, unit tests that run without a cloud account,
  and `docs/` with a build-along sheet, ADRs, a runbook, and a cost page.
- **Chapter 07 (Terraform):** Stage 1 runs the fraud API through Terraform's Docker provider; a
  tested, secure-by-default `app-server` module (no SSH, IMDSv2, encrypted disk, SSM); remote
  state in S3 with native lock files (no DynamoDB); AWS account setup uses `aws login`
  short-lived credentials instead of access keys; Stage 4 adds budget, self-healing alarms, and
  termination protection. Azure and Google Cloud stacks included.
- **Chapter 08 (Cloud network):** replaces the single-server dev/qa/prod layout with a `network`
  module (public/private subnets across AZs, NAT none/single/per-AZ, flow logs) and a `web-tier`
  module (ALB + Auto Scaling group with ELB health checks, chained security groups). Local
  stage uses nginx + 3 replicas with a chaos test. Stage 4: 3 AZs, private servers, autoscaling,
  alarms. Azure (VMSS + Standard LB) and Google Cloud (MIG + global LB + Cloud Armor) included.
- **Chapter 09 (CI/CD):** a cloud-ready fraud API (`app/`: gunicorn, env config, JSON logs,
  18 tests); `ch09-ci.yml` (lint, test, audit, Terraform checks for Ch 07–09, gitleaks,
  actionlint, image build/scan/SBOM/smoke); OIDC-only releases to ECR, ACR, or Artifact
  Registry; Terraform plan on PRs and approval-gated apply for Chapter 08; Stage 4 adds cosign
  signing, SBOM and provenance attestations, CodeQL, Dependabot, branch protection.

### Fixed
- Chapter 09 image moved to `python:3.13-slim`: the first CI run's grype scan failed the build on
  a high-severity CVE in the 3.12 base image (fixed in 3.13.11+). CI now tests on Python 3.13.
- Added `.gitleaksignore` for four reviewed false positives (example image tags in the
  Chapter 09 README).

### Added
- `COURSE_MAP.md` (the Fraud-Check Bank), `PROGRESS.md`, `docs/CHAPTER_TEMPLATE.md`,
  `.pre-commit-config.yaml`, `.github/dependabot.yml`, glossary entries for Chapters 07–09.

### Removed
- `chapter-07-terraform/main.tf` (replaced by the staged layout).
- `chapter-08-cloud/terraform/` (backend, ec2 stack, modules) and its SSH-key workflow.
- `chapter-09-cicd/ci.yml` (replaced by `.github/workflows/ch09-ci.yml`).
