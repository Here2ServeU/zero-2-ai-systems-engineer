# Chapter 08 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.8.0`: one server failing doesn't take the API down |
| **Block added** | Picture: the **Neighborhood and the Front Door** · Plain words: a private network, and a door that shares visitors across several tellers and replaces sick ones · Real terms: **VPC, subnets, Application Load Balancer, Auto Scaling group** |
| **Where it lives** | Around the bank on the [course map](../../COURSE_MAP.md) · `chapter-08-cloud/` |

## You-do checklist
1. `make local` → see two PASS lines on port 8080.
2. `make chaos-local` → `PASS: no visitor noticed anything`.
3. `make check` → `Stage 2 checks: GREEN`.
4. `make ship CLOUD=aws` → `yes` → two PASS lines from the load balancer.
5. `make chaos` → `PASS` while a server is terminated.
6. (Stage 4) `make harden` → three alarms OK; `make chaos` again.
7. `make down CLOUD=aws ENV=prod` and `ENV=dev`.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make chaos-local` | `PASS: no visitor noticed anything` |
| 2 | `make check` | `5 passed` (network) + `4 passed` (web tier) + `Stage 2 checks: GREEN` |
| 3 | `make chaos` | `failed: 0` and a new instance in the ASG a few minutes later |
| 4 | `make harden` | 3 AZs in `azs`, `nat_gateway_count = 3`, three alarms OK |

## Stuck? cards
| Error | Fix |
|---|---|
| `No state bucket. Run 'make state' in chapter-07-terraform first.` | `cd ../chapter-07-terraform && make state`, then come back. |
| Targets stay *unhealthy* | Read `/var/log/zero2ai-bootstrap.log` on a server through Session Manager ([runbook](runbook.md)). |

## Recall question (opens Chapter 09)
*Every server in this chapter builds its own copy of the app from Git when it boots. Name two
problems that causes, and what you'd use instead.*

## Tiny next step (under 5 minutes)
Open `stage-2-cloud-ready/modules/web-tier/tests/web_tier.tftest.hcl`, find `rejects_bad_capacity`,
and change `min_size = 3` to `min_size = 1`. Run `make check`. The test now fails: it *expected*
Terraform to refuse, and it didn't. Put it back. That's how a test protects a rule.
