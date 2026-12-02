# ADR 0001: Build our own VPC across two or three Availability Zones

**Status:** Accepted · **Chapter:** 08 (Chapter 10 builds its cluster network the same way)

## Context
Chapter 07 used the account's default VPC: every subnet public, every server reachable if a
firewall rule slips. One server in one data center is a single point of failure.

## Options
- **A. Keep the default VPC.** Zero work; no private subnets; shared with anything else in the account.
- **B. Our own VPC, public + private subnets in each AZ.** A little more Terraform; a clear street
  (public) and vault (private) split; survives losing a data center.

## Decision
B, as a reusable `network` module. `/16` per environment (dev `10.80.0.0/16`, prod `10.81.0.0/16`)
so environments never overlap. Public subnets `10.x.0-2.0/24`, private `10.x.100-102.0/24`.
The VPC's default security group is locked to no rules.

## Consequences
- Load balancers need at least two AZs, so `az_count` is 2 or 3.
- Private servers need a way out to the internet (ADR 0002).
