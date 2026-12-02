# ADR 0003: An Application Load Balancer in front of an Auto Scaling group

**Status:** Accepted · **Chapter:** 08

## Context
Users should never notice a server failing, and traffic spikes shouldn't need a human.

## Options
- **A. Bigger single server.** Simple. Still a single point of failure; downtime for every change.
- **B. ALB + Auto Scaling group using ELB health checks.** The ALB only sends traffic to servers
  passing `/health`; the ASG replaces any server that fails it, and spreads servers across AZs.
- **C. Containers on Kubernetes.** Where the course goes in Chapter 10, after this foundation.

## Decision
B. `min_size` is at least 2 (one per AZ in dev), 3 in prod. Instance refresh replaces servers in
rolling batches keeping 50% healthy. Stage 4 adds target-tracking autoscaling at 50% CPU.

## Consequences
- A 10-minute health-check grace period, because each server builds the image on first boot
  (Chapter 07 ADR 0005). Chapter 09's prebuilt images make boot much faster.
- Health checks only prove `/health` answers. Chapter 11 adds deeper signals (latency, errors).
