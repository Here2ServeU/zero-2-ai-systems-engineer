# ADR 0002: Estimate cost from CPU bookings first; OpenCost for real prices in Stage 4

**Status:** Accepted · **Chapter:** 15

## Decision
The Platform & Cost dashboard estimates cost as **(share of booked CPU) × (nodes × one node
price)**, with the price as a dashboard variable (practice value `0.0416`* USD/hour for t3.medium
in us-east-1). Stage 4 installs **OpenCost** (CNCF), which prices each node from its real instance
type and the public price list; a dashboard row shows its numbers next to the estimate.

## Why
- The estimate needs nothing new installed and teaches the idea: **you pay for what you book,
  not what you use**. "Booked but idle CPU" is the number to shrink.
- The **unit cost** (cost per 1,000 fraud checks) is what a business can act on: it connects
  infrastructure spend to the product.
- OpenCost answers "how wrong was the estimate?" and handles mixed node types and Spot.

## Consequences
- Both leave out the control plane, load balancers, NAT, storage and data transfer. The cloud bill
  (Cost Explorer, filtered by tag `Project=zero2ai`) stays the source of truth; the dashboard says so.
- OpenCost adds two small pods and some Prometheus series (watch "The cost of watching").

\* Practice number; check the AWS Pricing Calculator for your region.
