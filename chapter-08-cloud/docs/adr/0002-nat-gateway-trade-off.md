# ADR 0002: NAT gateways: none in dev, one per AZ in prod

**Status:** Accepted · **Chapter:** 08

## Context
Servers in private subnets can't reach the internet to download packages or the app unless a NAT
gateway forwards their outbound traffic. Each NAT gateway costs about $33/month* plus data charges,
even when idle, which is more than the servers in dev.

## Options
- **A. `none`.** Free. Servers must live in public subnets (they get public IPs, but their firewall
  only accepts the load balancer).
- **B. `single`.** One NAT shared by all AZs (~$33/month*). If its AZ fails, private servers in the
  other AZs lose outbound access, though they keep serving requests.
- **C. `per_az`.** One NAT per AZ (~$33/month* each). Losing an AZ affects only that AZ.
- **D. VPC endpoints** for each AWS service instead of NAT (SSM, ECR, S3). About $7/month* per
  interface endpoint per AZ, and they don't help with GitHub or package mirrors.

## Decision
Dev: A. Prod: C, with B documented as the cheaper choice in `prod.tfvars`.

## Consequences
- Dev servers have public IPs. The security group (`app` only accepts the `alb` group) is the
  control that keeps them private in practice; checkov and the unit tests guard it.
- Chapter 09 pulls images from ECR; a team running at scale would add ECR/S3 endpoints to cut NAT
  data charges.
