# Chapter 07 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.7.0`: describe a server in files and build it anywhere |
| **Block added** | Picture: the **Blueprint office** · Plain words: write down what to build, then a tool builds it · Real term: **Infrastructure as Code (Terraform)** |
| **Where it lives** | Top of the [course map](../../COURSE_MAP.md) · `chapter-07-terraform/` |

## You-do checklist

1. `make tools` shows `ok` for terraform and docker.
2. `make local` → type `yes` → see two PASS lines.
3. `make check` → see `Stage 2 checks: GREEN`.
4. Follow [ACCOUNT_SETUP.md](../stage-3-ship/aws/ACCOUNT_SETUP.md), then `make state`.
5. `make ship CLOUD=aws` → `yes` → two PASS lines from your cloud server.
6. (Stage 4) `export TF_VAR_alert_email=...` → `make harden` → confirm the email subscription.
7. `make down CLOUD=aws ENV=dev` (and `ENV=prod`) → `Destroy complete!`

## Checkpoints

| Stage | Command | Green result |
|---|---|---|
| 1 | `make local` | `PASS: /health answered` and `PASS: /predict answered` |
| 2 | `make check` | `4 passed, 0 failed` and `Stage 2 checks: GREEN` |
| 3 | `make ship CLOUD=aws` | `Apply complete!` then two `PASS` lines |
| 4 | `make harden` | Three alarms listed in `alarm_names`, all in state **OK** in CloudWatch |

## Stuck? cards

| Error | Fix |
|---|---|
| `Cannot connect to the Docker daemon` | Start Docker Desktop and wait for it to say *running*. |
| `Unable to locate credentials` | New terminal: `export AWS_PROFILE=zero2ai-tf`; expired: `aws login --profile zero2ai`. |

## Recall question (opens Chapter 08)

*Your server has a public IP and sits in the default network. What happens to your users if that
one server breaks, and what would you add so they never notice?*

## Tiny next step (under 5 minutes)

Run `make check` and read one test in `stage-2-cloud-ready/modules/app-server/tests/`. Change
`http_tokens == "required"` to `"optional"` in the test, run it, watch it fail, then put it back.
