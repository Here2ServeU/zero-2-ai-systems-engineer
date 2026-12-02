# ADR 0004: Chain security groups: visitors → ALB → servers

**Status:** Accepted · **Chapter:** 08

## Decision
The ALB's security group accepts port 80/443 only from `allowed_http_cidrs` (your IP). The
servers' security group accepts port 80 only from the ALB's security group, by reference, never
by address range. No SSH rule exists anywhere; shells go through SSM.

## Why
Address ranges drift; a security-group reference follows the ALB wherever AWS places it. Even when
dev servers have public IPs (ADR 0002), nothing but the ALB can connect to them.

## Consequences
- A unit test (`servers_only_trust_the_front_door`) fails if someone swaps the reference for a CIDR.
- Opening the API to the whole internet later means changing one list, on the ALB only.
