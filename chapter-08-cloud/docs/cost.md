# Chapter 08: What it costs

`*` = list prices for `us-east-1` written down when this chapter was built. Estimates, not a quote.

| Stage | What runs | Per hour* | Per month if forgotten* |
|---|---|---|---|
| 1 Local | 4 containers on your laptop | $0 | $0 |
| 2 Cloud-ready | Tests and scans | $0 | $0 |
| 3 Ship (dev) | ALB + 2 × `t3.micro`, 2 AZs, no NAT | ~$0.07 | ~$48 |
| 4 Harden (prod) | ALB + 3 × `t3.small`, 3 AZs, 3 NAT gateways, alarms, flow logs | ~$0.26 | ~$190 |

Dev breakdown (per month*): ALB $16.43 + usage · 2 servers $15.18 · 2 disks $1.60 ·
4 public IPv4 addresses (2 servers + 2 for the ALB) $14.60.

Prod breakdown (per month*): 3 NAT gateways $98.55 + data · their 3 IPs $10.95 · ALB $16.43 + its
3 IPs $10.95 · 3 `t3.small` $45.54 · disks $2.40 · detailed monitoring ~$6.30 · alarms ~$0.40.

**The NAT gateways are half the prod bill.** `nat_mode = "single"` saves ~$66/month* and accepts
that one AZ outage cuts outbound traffic (ADR 0002).

## Make it cost $0
1. `make down CLOUD=aws ENV=prod` then `make down CLOUD=aws ENV=dev`.
2. **EC2 → Load Balancers** and **VPC → NAT gateways** in us-east-1: both empty.
3. Keep the Chapter 07 state bucket for Chapter 09.

## Azure and Google Cloud*
- **Azure:** Standard Load Balancer (~$18/month* + rules) + 2 × `Standard_B1s` VMSS + 1 public IP.
- **Google Cloud:** global external Application Load Balancer (~$18/month* forwarding rule) +
  Cloud Armor policy (~$5/month* + per rule) + Cloud NAT (~$1/month* per VM + data) + 2 × `e2-small`.
