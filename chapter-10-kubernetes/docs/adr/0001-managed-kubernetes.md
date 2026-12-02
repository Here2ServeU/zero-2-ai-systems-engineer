# ADR 0001: Run containers on managed Kubernetes (EKS, AKS, GKE)

**Status:** Accepted · **Chapter:** 10 (the platform for Chapters 11–18)

## Context
Chapter 08's Auto Scaling group replaces sick *servers*. Chapters 11–18 add many small apps
(metrics, a watcher, retraining jobs, LLM services). One server per app is slow to change and wasteful.

## Options
- **A. More Auto Scaling groups.** Familiar; one group per app; minutes per release.
- **B. ECS / Cloud Run / Container Apps.** Simpler, but different on every cloud.
- **C. Managed Kubernetes.** The same API, YAML and Helm chart on EKS, AKS, GKE, and a laptop.

## Decision
C. The cloud runs the control plane; we describe apps as Deployments and Services. Stage 1 uses
kind or Docker Desktop, so the learning is free; Stages 3–4 use EKS (AKS and GKE Autopilot as
alternatives).

## Consequences
- An EKS control plane costs ~$73/month* while it exists, so the platform is built for a session
  and destroyed after (`make platform-down`).
- Learners must learn `kubectl`. In exchange, every later chapter is "one more Helm release".
