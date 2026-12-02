# ADR 0003: One platform load balancer, one port per chapter

**Status:** Accepted · **Chapter:** 10

## Decision
The `eks-addons` stack builds one Application Load Balancer. Every Ingress with
`alb.ingress.kubernetes.io/group.name: zero2ai` joins it; each chapter gets its own listener port
(Chapter 10 → `:8010`). Stage 3 limits that port to the learner's IP (`ingress.allowedCidrs`).

## Why
One ALB is ~$16/month* instead of one per chapter, and one address to remember.

## Consequences
- Plain HTTP unless the learner owns a domain and sets `ingress.host` + `ingress.certificateArn`.
- A team would use host-based routing on 443 with a wildcard certificate instead of ports.
