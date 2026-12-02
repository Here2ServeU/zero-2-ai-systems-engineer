# Changelog

All notable changes to this course. Versions follow [Semantic Versioning](https://semver.org/);
each chapter from 07 on is one minor version (`v0.7.0` … `v0.17.0`), and the capstone is `v1.0.0`.

## [Unreleased]

### Changed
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
