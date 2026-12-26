# Chapter 07: The Blueprint Office (Terraform)

4 stages · the first two are free, on your laptop

> **Core idea:** Write it down once. Build it the same way every time.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** What does `-p 5000:5000` do? *(It joins a window on your computer to a window in the box.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 07** in the book. Block **1 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.7.0`.

## The story

Before anyone builds a bank, an architect draws a **blueprint**. Builders follow it exactly. If
the bank burns down, the same blueprint builds the same bank again.

**Terraform** is a blueprint tool for computers. You write down what you want ("one small
Linux server, in Virginia, that runs my fraud API"), and Terraform builds it. Writing your setup
down in files like this is called **Infrastructure as Code**.

Why a file instead of clicking buttons on a website?

- **It repeats exactly.** Same file tomorrow, same result.
- **It shows what exists.** Anyone can read the file.
- **It cleans up.** One command deletes everything the file built.

You will learn it in four stages, the same four stages every chapter from now on uses:

| Stage | Question | Where | Cost |
|---|---|---|---|
| 1. Build it locally | Can Terraform build my app at all? | Docker on your laptop | Free |
| 2. Make it cloud-ready | Is my blueprint safe, tested, reusable? | Your laptop | Free |
| 3. Ship it | Does it build a real server? | **AWS** (Azure or Google Cloud as alternatives) | Cents per hour* |
| 4. Harden it | Would a company trust it? | AWS | Cents per hour* |

Numbers marked `*` are estimates written down when this chapter was built. See
[docs/cost.md](docs/cost.md).

**Your station:** draw the blueprint. It's block 1 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Preview** with `terraform plan`
2. **Build** with `terraform apply`
3. **Clean up** with `terraform destroy`

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** · Easier with a helper the first time |
| 4. Harden it | **Needs an account that may cost money** |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

Your fraud API from Chapter 06, running on a real server in AWS. You didn't click anything to
build it. You wrote a file, and one command built it:

```text
$ make ship CLOUD=aws
...
Apply complete! Resources: 7 added, 0 changed, 0 destroyed.

Outputs:
api_url       = "http://54.xx.xx.xx"
shell_command = "aws ssm start-session --target i-0abc... --region us-east-1"

PASS: /health answered
PASS: /predict answered: {"confidence":0.95,"label":"LEGIT",...}
```

`54.xx.xx.xx` stands for your own server's address. Then one more command deletes all of it, so
nothing keeps charging you.

```text
THE FRAUD-CHECK BANK                     blocks built: 1 of 12
  [07 Blueprint office]  <-- you are here (lit)
  [08 Neighborhood + front door] ........ next
  [09 Robot inspector] .................. later
```

---

## New words

| Word | Plain words |
|---|---|
| **Terraform** | The tool that reads those files and builds what they describe. **OpenTofu** is its open-source twin and works with the same files. |
| **Resource** | One thing Terraform builds (a container, a server, a firewall). |
| **State** | Terraform's notebook of what it has built, so it knows what to change or delete. |

<details>
<summary>More words, for later in this chapter</summary>

- **Infrastructure as Code (IaC)**: describing servers and settings in files instead of clicking.
- **Provider**: a plugin that lets Terraform talk to one platform (Docker, AWS, Azure, Google Cloud).
- **Variable**: a setting you can change without editing the blueprint.
- **Module**: a reusable blueprint, like a standard floor plan you use in many buildings.
- **Plan / Apply / Destroy**: preview the changes / make them / delete everything.
- **EC2 instance**: one rented server in AWS.
- **IAM role**: a badge a server wears that says what it is allowed to do.
- **SSM Session Manager**: a way to open a shell on an AWS server without SSH or keys.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

## Money and safety: read this before Stage 3

Stages 1 and 2 cost nothing. Stages 3 and 4 use a real cloud account.

- If you follow this guide and finish with `make down`, it should cost **cents**, covered by new
  account credits.
- A server you forget keeps charging, about $11 a month* for Stage 3. **Always finish with
  `make down`.**
- Budgets **email** you. They don't stop spending. Only `make down` does.
- Never paste passwords, MFA codes, or keys into chat, screenshots, or GitHub. This chapter never
  creates an access key at all.

---

## Stage 1 — Build it locally

**Goal:** Terraform builds and runs your fraud API on your laptop. Free. No cloud account.

### SEE IT

```text
$ make local
...
Apply complete! Resources: 2 added, 0 changed, 0 destroyed.
api_url = "http://localhost:5000"
PASS: /health answered
PASS: /predict answered: {"confidence":0.95,"label":"LEGIT",...}
```

### UNDERSTAND IT

In Chapter 06 you typed `docker build` and `docker run` yourself. Now you write a blueprint, and
Terraform types them for you. Your laptop's Docker is the "cloud" for this stage.

```text
 stage-1-local/main.tf  ──terraform apply──▶  Docker on your laptop
   (the blueprint)                              ├─ image: zero2ai-fraud-api:ch07-local
                                                └─ container on port 5000  ◀── curl
```

### BUILD IT

**1. Install the tools** (once).

| Tool | Mac | Windows (use WSL for `make`) | Check |
|---|---|---|---|
| Terraform 1.10+ | `brew tap hashicorp/tap && brew install hashicorp/tap/terraform` | `winget install Hashicorp.Terraform` | `terraform -version` |
| Docker | Docker Desktop (Chapter 06) | Docker Desktop (Chapter 06) | `docker info` |
| make | already installed | inside WSL: `sudo apt install make` | `make --version` |

> Prefer OpenTofu? Install it and add `TF=tofu` to every make command, e.g. `make local TF=tofu`.

Close and reopen your terminal, then:

```bash
cd chapter-07-terraform
make tools
```

**You should see** `ok` next to `terraform`, `docker`, and `curl`. Lines that say `later` are
for Stages 2–4.

**2. Read the blueprint before you run it.** Open `stage-1-local/main.tf`. It has four parts:

```hcl
terraform {
  required_providers {
    docker = { source = "kreuzwerker/docker", version = "~> 3.0" }
  }
}
```

"Use the Docker provider, version 3." A **provider** is the plugin that talks to one platform.

```hcl
resource "docker_image" "fraud_api" {
  name = "zero2ai-fraud-api:${var.image_tag}"
  build { context = abspath("${path.module}/${var.app_source_dir}") }
}
```

A **resource** creates something. This one runs `docker build` on the Chapter 06 folder.
`var.image_tag` is a **variable**: a setting from `variables.tf` that you can change without
editing this file.

```hcl
resource "docker_container" "fraud_api" {
  image = docker_image.fraud_api.image_id
  ports {
    internal = 5000
    external = var.host_port
  }
}
```

This one runs the container. `docker_image.fraud_api.image_id` means "the image the block above
built". Terraform sees that link and builds the image first.

`outputs.tf` prints the URL when Terraform finishes.

**Guess first:** how many things will the plan add?

**3. Do it by hand first.** These are the commands `make local` runs (plus `plan`, so you can
preview before you build):

```bash
cd stage-1-local
terraform init      # downloads the Docker provider (once per folder)
terraform plan      # preview: "Plan: 2 to add, 0 to change, 0 to destroy."
terraform apply     # type yes
cd ..
bash tests/smoke.sh http://localhost:5000      # does the API answer?
```

Next time, `make local` does all of this for you (and `make local-down` runs `terraform destroy`).

**You do:** change `image_tag` without touching `main.tf`:

```bash
cd stage-1-local && terraform apply -var="image_tag=v2" && cd ..
```

Read the plan first. Does Terraform replace the container or update it? (It replaces it: a
container can't change its image while running.) Then open `http://localhost:5000/info`.

### CHECK IT

```bash
make local
```

**Green result:** `PASS: /health answered` and `PASS: /predict answered`.

When you're done: `make local-down` and type `yes`.

### Stuck?

| You see | Fix |
|---|---|
| `Cannot connect to the Docker daemon` | Open Docker Desktop and wait until it says it's running. |
| `port is already allocated` | Chapter 06's container is still running: `docker ps`, then `docker stop <name>`. Or use `terraform apply -var="host_port=5050"`. |

### REMEMBER IT

*Which command shows what Terraform **would** do without changing anything?* (`terraform plan`)

---

## Stage 2 — Make it cloud-ready

**Goal:** turn the idea into a blueprint a company would accept: reusable, safe by default,
tested, and scanned. Still free.

### SEE IT

```text
$ make check
== validate stage-3-ship/aws
Success! The configuration is valid.
...
tests/app_server.tftest.hcl... pass
  run "secure_defaults"... pass
  run "user_data_runs_the_requested_version"... pass
  run "rejects_bad_names"... pass
  run "rejects_empty_allow_list"... pass
Success! 4 passed, 0 failed.
Passed checks: 95, Failed checks: 0, Skipped checks: 8
Stage 2 checks: GREEN
```

### UNDERSTAND IT

A blueprint for one house is fine. A company builds hundreds, so it uses a **standard floor
plan** (a **module**) and changes only the address and size (the **variables**).

"Cloud-ready" means four things:

| Rule | How this chapter does it |
|---|---|
| Reusable | `stage-2-cloud-ready/modules/app-server/`: one server blueprint used by dev and prod |
| Safe by default | No SSH port. Encrypted disk. IMDSv2 required. Port 80 open only to IPs you list. |
| Checked before it runs | Variables refuse bad input (`validation` blocks); unit tests with a fake AWS |
| Scanned | `checkov` looks for security mistakes; `tflint` looks for typos and bad habits |

```text
stage-2-cloud-ready/modules/app-server/
  main.tf         the server, its firewall, its IAM role (badge)
  variables.tf    the settings, each with a description and a check
  outputs.tf      what it tells you afterwards (IP, ID)
  templates/user_data.sh.tftpl   first-boot script: install Docker, fetch app, run it
  tests/app_server.tftest.hcl    unit tests against a mock AWS (free)
```

### BUILD IT

**1. Install the checkers** (optional but recommended):

```bash
pip install checkov                 # security scanner
brew install tflint                 # Mac. Windows/WSL: see github.com/terraform-linters/tflint
```

`make check` skips a checker that isn't installed and tells you.

**2. Read the module.** Open `modules/app-server/main.tf` and find these safe defaults:

- `aws_vpc_security_group_ingress_rule "http"`: one rule per address in `allowed_http_cidrs`,
  port 80 only. There is no rule for port 22 (SSH).
- `aws_iam_role_policy_attachment "ssm"`: the server's badge allows **only** Systems Manager,
  so you can open a shell without SSH ([ADR 0003](docs/adr/0003-ssm-instead-of-ssh.md)).
- `metadata_options { http_tokens = "required" }`: blocks a well-known way of stealing a
  server's credentials.
- `root_block_device { encrypted = true }`.
- `precondition`: refuses to build if nobody is allowed to reach the server.

**3. Read one test.** Open `modules/app-server/tests/app_server.tftest.hcl`. `mock_provider "aws"`
is a fake AWS that answers instantly and costs nothing. Each `run` block plans the module and
checks something, for example that the disk is encrypted.

**4. Do it by hand first.** These are the main commands `make check` runs:

```bash
terraform fmt -recursive -check -diff .                       # is every file formatted?
cd stage-2-cloud-ready/modules/app-server
terraform init -backend=false && terraform validate           # does the code make sense? (make: every folder)
terraform test                                                # the unit tests, against a fake AWS
cd ../../..
CFG="$PWD/stage-2-cloud-ready/.tflint.hcl"
tflint --init --config "$CFG" && (cd stage-3-ship/aws && tflint --config "$CFG")   # the spell-checker
checkov -d . --framework terraform --quiet --compact          # the security scanner
```

Next time, `make check` does all of this for you, in every Terraform folder of the chapter.

**You do:** prove a test protects you. In `modules/app-server/main.tf`, change
`http_tokens = "required"` to `"optional"`. Run `make check`. The `secure_defaults` test fails
and checkov complains. Put it back and run `make check` again.

**5. (Optional) Rehearse on a fake AWS.** LocalStack runs an imitation of AWS in Docker, so you
can practise `apply` and `destroy` with the real Stage 3 stack for free:

```bash
pip install terraform-local          # gives you the `tflocal` command
make rehearse                        # type yes
make rehearse-down
```

The fake server never actually runs your app; this is practice for the commands. If LocalStack
asks for an auth token, create a free account at localstack.cloud and
`export LOCALSTACK_AUTH_TOKEN=...`, or skip this step: it's optional.

### CHECK IT

```bash
make check
```

**Green result:** `4 passed, 0 failed` and `Stage 2 checks: GREEN`.

### Stuck?

| You see | Fix |
|---|---|
| `Unsupported Terraform Core version` | You have Terraform older than 1.10. Upgrade it (`brew upgrade hashicorp/tap/terraform`). |
| `mock_provider` is not expected here | `terraform test` with mocks needs Terraform 1.7+ (OpenTofu 1.8+). Upgrade. |

### REMEMBER IT

*Name two safe defaults the module gives every server without you asking.*

---

## Stage 3 — Ship it

**Goal:** the same blueprint builds a real server in the cloud, and the API answers from it.

### SEE IT

The block at the top of this page: `Apply complete!` and two `PASS` lines from a server in AWS.

### UNDERSTAND IT

```text
 your laptop                                   AWS us-east-1
 ┌──────────────────────┐   terraform apply    ┌──────────────────────────────────────┐
 │ stage-3-ship/aws     │ ───────────────────▶ │ default VPC                          │
 │   uses Stage 2 module│                      │  ┌─ security group: 80 from YOUR IP ─┐ │
 └──────────┬───────────┘                      │  │ EC2 t3.micro                       │ │
            │ state                            │  │  docker: fraud API on port 80      │ │
            ▼                                  │  │  IAM role: SSM only                │ │
 ┌──────────────────────┐                      │  └────────────────────────────────────┘ │
 │ S3: zero2ai-tfstate- │ ◀── locked while ─── └──────────────────────────────────────┘
 │ <account>-<region>   │     anyone applies         ▲  curl from your laptop only
 └──────────────────────┘
```

Two new ideas:

- **Remote state.** Terraform's notebook moves from your laptop into an S3 bucket, encrypted
  and versioned, with a lock so two people (or you and the Chapter 09 robot) never apply at once
  ([ADR 0002](docs/adr/0002-state-in-s3-with-native-locking.md)).
- **First boot.** The server runs `templates/user_data.sh.tftpl` once: it installs Docker, fetches
  the course repo, builds the Chapter 06 image, and runs it on port 80
  ([ADR 0005](docs/adr/0005-build-on-the-server-from-git.md)).

### BUILD IT (AWS, the main path)

**1. Set up your account safely.** Follow **[ACCOUNT_SETUP.md](stage-3-ship/aws/ACCOUNT_SETUP.md)**
(45–60 minutes*, once). You'll finish with `aws sts get-caller-identity` showing
`user/zero2ai-admin`, and **no access keys** on your laptop.

In every new terminal:

```bash
export AWS_PROFILE=zero2ai-tf
```

**2. Create the state bucket** (once per account):

```bash
make state          # type yes
```

By hand, that's: `cd stage-3-ship/aws/bootstrap-state && terraform init && terraform apply && cd -`.

**You should see** `state_bucket = "zero2ai-tfstate-123456789012-us-east-1"` (your own account
number).

**3. Ship it. Do it by hand first.** These are the commands `make ship CLOUD=aws` runs:

```bash
MY_IP=$(curl -s https://checkip.amazonaws.com)                       # only you may reach the server
BUCKET=$(terraform -chdir=stage-3-ship/aws/bootstrap-state output -raw state_bucket)
printf 'bucket = "%s"\nkey = "ch07/dev/terraform.tfstate"\nregion = "us-east-1"\nuse_lockfile = true\nencrypt = true\n' \
  "$BUCKET" > stage-3-ship/aws/backend.hcl                          # where this environment's state lives
cd stage-3-ship/aws
terraform init -reconfigure -backend-config=backend.hcl
terraform apply -var-file=dev.tfvars -var="allowed_http_cidrs=[\"$MY_IP/32\"]"   # read the plan, type yes
cd ../..
WAIT_SECONDS=360 bash tests/smoke.sh "$(terraform -chdir=stage-3-ship/aws output -raw api_url)"
```

Next time, `make ship CLOUD=aws` does all of this for you (it prints each command as it runs).

What happened, step by step:

1. Looks up your public IP, so only you can reach the server.
2. Writes `stage-3-ship/aws/backend.hcl` (which bucket and key hold this environment's state).
3. `terraform init` with that backend, then `terraform apply -var-file=dev.tfvars`.
   **Read the plan.** You should see `7 to add`: the IAM role, its policy attachment, the
   instance profile, the security group, its two rules, and the server. Type `yes`.
4. Waits for the server's first boot (3–5 minutes*) and runs the smoke test.

**4. Look around** (we do it together):

- **Console → EC2 → Instances** (region **N. Virginia**): `zero2ai-ch07-dev`, *Running*. Open
  the **Tags** tab: `Project`, `Chapter`, `Environment`, `ManagedBy` were added to everything.
- **Console → S3 →** your state bucket → `ch07/dev/terraform.tfstate`. That's Terraform's notebook.
- **Open a shell without SSH.** Install the
  [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html),
  then copy the `shell_command` output:

  ```bash
  aws ssm start-session --target i-0abc123... --region us-east-1
  sudo docker ps
  sudo tail -n 5 /var/log/zero2ai-bootstrap.log
  exit
  ```

**You do:** change the server's size to `t3.small` in `stage-3-ship/aws/dev.tfvars`, run
`make ship CLOUD=aws`, and read the plan. Does Terraform rebuild the server or change it in place?
(In place: AWS stops it, resizes it, and starts it again.) Put it back to `t3.micro`.

**5. Delete it** (never skip this):

```bash
make down CLOUD=aws ENV=dev       # type yes
```

**You should see** `Destroy complete!`. Keep the state bucket: Chapters 08 and 09 use it.

### BUILD IT (Azure alternative)

Prerequisites: an Azure account, the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli),
and a budget set in **Cost Management → Budgets**.

```bash
az login
make ship CLOUD=azure          # builds stage-3-ship/azure
make down CLOUD=azure
```

### BUILD IT (Google Cloud alternative)

Prerequisites: a Google Cloud project with billing and a budget alert, the
[gcloud CLI](https://cloud.google.com/sdk/docs/install), and the Compute Engine API turned on.

```bash
gcloud auth application-default login
gcloud config set project YOUR_PROJECT_ID
gcloud services enable compute.googleapis.com
make ship CLOUD=gcp
make down CLOUD=gcp
```

### Swap table: the same idea in each cloud

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Server | EC2 instance `t3.micro` | Virtual Machine `Standard_B1s` | Compute Engine `e2-micro` |
| Firewall | Security group | Network Security Group | VPC firewall rule + network tag |
| First-boot script | `user_data` | `custom_data` | `metadata_startup_script` |
| Server's identity | IAM role + instance profile | Managed identity | Service account |
| Shell without SSH | SSM Session Manager | Azure Bastion / `az ssh vm` | IAP + OS Login |
| Remote state | S3 with `use_lockfile` | Storage Account (`backend "azurerm"`) | GCS bucket (`backend "gcs"`) |
| Budget | AWS Budgets | Cost Management budgets | Billing budgets |

The Azure and Google Cloud stacks keep state on your laptop in this chapter. To move it, add a
`backend "azurerm" {}` or `backend "gcs" {}` block and run `terraform init -migrate-state`.

### CHECK IT

```bash
make ship CLOUD=aws
```

**Green result:** `Apply complete!` then `PASS: /health answered` and `PASS: /predict answered`.

### Stuck?

| You see | Fix |
|---|---|
| `FAIL: .../health did not answer in 360s` | Open an SSM shell and read `/var/log/zero2ai-bootstrap.log` ([runbook](docs/runbook.md)). If your IP changed, run `make ship` again. |
| `No default VPC for this user` | Your account has no default network. Console → VPC → **Actions → Create default VPC**. |

### REMEMBER IT

*Where does Terraform keep its notebook in Stage 3, and why not on your laptop?*

---

## Stage 4 — Harden it

**Goal:** the production settings a company would insist on, applied to the **same** blueprint.

### SEE IT

```text
$ make harden
...
alarm_names = [
  "zero2ai-ch07-prod-system-check-recover",
  "zero2ai-ch07-prod-instance-check-reboot",
  "zero2ai-ch07-prod-cpu-high",
]
PASS: /health answered
```

And an email from AWS: *"AWS Notification – Subscription Confirmation"*.

### UNDERSTAND IT

Nothing new is copied. Stage 4 is `stage-4-harden/prod.tfvars` (different settings) plus one
new module, `stage-4-harden/modules/guardrails`, that Stage 3 switches on with
`enable_guardrails = true`.

| Quality | What changes in prod | Where |
|---|---|---|
| **Reliable** | AWS recovers the server onto new hardware if its hardware fails, and reboots it if the OS hangs | `guardrails/main.tf` alarms with EC2 actions |
| **Reliable** | The app version is pinned to a tag, so a rebuild gives the same server | `prod.tfvars` → `app_repo_ref` |
| **Secure** | Termination protection; no SSH; encrypted disk; only your IP on port 80 | `prod.tfvars`, Stage 2 module |
| **Secure** | Every accepted scanner finding is written down with a reason, not hidden | `#checkov:skip=...` comments |
| **Cost-efficient** | A monthly budget for this chapter's tags, emailing at 80% actual and 100% forecast | `guardrails` budget |
| **Observable** | 1-minute metrics; a CPU alarm; one email topic for every alarm | `guardrails` |
| **Highly available** | **Not yet, honestly.** One server in one data center is a single point of failure. Chapter 08 fixes this with a load balancer and servers in several zones. | — |

### BUILD IT

**Do it by hand first.** `make harden` is Stage 3's commands with the prod settings file and
its own state key:

```bash
export TF_VAR_alert_email="you@example.com"     # where alarms go; never commit it
BUCKET=$(terraform -chdir=stage-3-ship/aws/bootstrap-state output -raw state_bucket)
printf 'bucket = "%s"\nkey = "ch07/prod/terraform.tfstate"\nregion = "us-east-1"\nuse_lockfile = true\nencrypt = true\n' \
  "$BUCKET" > stage-3-ship/aws/backend.hcl                          # prod gets its own state file
cd stage-3-ship/aws
terraform init -reconfigure -backend-config=backend.hcl
terraform apply -var-file=../../stage-4-harden/prod.tfvars -var="allowed_http_cidrs=[\"$(curl -s https://checkip.amazonaws.com)/32\"]"
cd ../..
```

Next time, `make harden` does all of this for you (same as `make ship CLOUD=aws ENV=prod`).

1. Open the email from AWS and click **Confirm subscription**. No click, no alarm emails.
2. **Console → CloudWatch → Alarms**: three alarms. They show *Insufficient data* for a few
   minutes, then *OK*.
3. **Console → Billing → Budgets**: `zero2ai-ch07-prod-monthly`.

   The budget filters on the `Chapter` tag. AWS only counts a tag after you turn it on:
   **Billing → Cost allocation tags** → tick `Chapter` and `Project` → **Activate**. It takes up
   to 24 hours* to start counting.

**You do: test the self-healing.** Pretend the operating system hung, and watch AWS reboot the
server and the app come back by itself:

```bash
aws cloudwatch set-alarm-state \
  --alarm-name zero2ai-ch07-prod-instance-check-reboot \
  --state-value ALARM --state-reason "chaos test"
```

Within a minute you get an alarm email. The server reboots; `make smoke CLOUD=aws` passes again
after 1–3 minutes* (the container comes back because it runs with `--restart always`).

**Azure and Google Cloud:** the same ideas, different names.

| Stage 4 idea | Azure | Google Cloud |
|---|---|---|
| Auto-recover/reboot | VM auto-recovery is built in for host failures; Application Health extension + repair | `scheduling { automatic_restart = true }` (default) + health checks |
| Budget email | Cost Management budget with action group | Billing budget with email alerts |
| Delete protection | Resource lock (`azurerm_management_lock`, `CanNotDelete`) | `deletion_protection = true` on the instance |
| Metrics + alarms | Azure Monitor metric alerts | Cloud Monitoring alert policies |

### CHECK IT

**Green result:** three alarms in state **OK**, a confirmed email subscription, and
`make smoke CLOUD=aws` passing after your chaos test.

### Clean up (always)

```bash
make down CLOUD=aws ENV=prod      # switches off termination protection first, then destroys
make down CLOUD=aws ENV=dev       # if you didn't already
```

Leave the state bucket if you're continuing to Chapter 08. When you're done with the course:
`make down-state`.

### Stuck?

| You see | Fix |
|---|---|
| `OperationNotPermitted ... DisableApiTermination` on destroy | Use `make down ENV=prod`: it turns termination protection off before destroying. |
| No alarm emails | You didn't confirm the subscription. Check spam for the AWS email, or run `make harden` again to resend. |

### REMEMBER IT

*Your prod server's hardware fails at 3 a.m. Which alarm fires, and what does AWS do before you
wake up?*

---

## Break it, then fix it

Tests protect your rules. Break one, and see. In
`stage-2-cloud-ready/modules/app-server/tests/app_server.tftest.hcl`, change `http_tokens == "required"` to
`http_tokens == "optional"`. Then run:

```bash
make check
```

**You should see** a test fail, and the line that failed. The blueprint is still safe. The test no longer agrees with it. Put
`"required"` back, and run `make check` until it says `GREEN`.

## Lab

**Your job:** make it yours.

Run `make down` after each one.

1. **Add an output.** Add `output "private_ip"` to the module and the AWS stack. Hint:
   `aws_instance.this.private_ip`.
2. **Add a test.** In `app_server.tftest.hcl`, add a `run` that checks the instance profile is
   attached (`aws_instance.this.iam_instance_profile`).
3. **Pin the version.** After `v0.7.0` exists, set `app_repo_ref = "v0.7.0"` in `prod.tfvars`
   and replace the placeholder comment.
4. **Think it through.** You left the Stage 3 server running for a month. Use
   [docs/cost.md](docs/cost.md): what would it cost, and which safety net warns you first?

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make local` | `PASS: /health answered` and `PASS: /predict answered` |
| 2 | `make check` | `4 passed, 0 failed` and `Stage 2 checks: GREEN` |
| 3 | `make ship CLOUD=aws` | `Apply complete!` then two `PASS` lines |
| 4 | `make harden` | Three alarms listed in `alarm_names`, all in state **OK** in CloudWatch |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `Cannot connect to the Docker daemon` | Start Docker Desktop and wait for it to say *running*. |
| `Unable to locate credentials` | New terminal: `export AWS_PROFILE=zero2ai-tf`; expired: `aws login --profile zero2ai`. |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Which command shows what Terraform would do, without changing anything?
2. Name two safe defaults that every server gets.

<details><summary>Answers</summary>

1. `terraform plan`.
2. Any two: no SSH, IMDSv2, an encrypted disk, a role with few permissions.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "A blueprint is better than clicking because..."

## What you just learned

- **Infrastructure as Code** with **Terraform**: `provider`, `resource`, `variable`, `output`,
  and the four commands `init`, `plan`, `apply`, `destroy`.
- **Modules** make one blueprint serve many environments; **validation**, **tests**, and
  **scanners** catch mistakes before they cost money.
- **Remote state** in S3 with locking, and why it never lives only on a laptop.
- Secure defaults: no SSH (use **SSM**), **IMDSv2**, encrypted disks, least-privilege **IAM roles**,
  and **short-lived credentials** for people.
- Production guardrails: **budgets**, **self-healing alarms**, termination protection, pinned versions.
- The same blueprint idea on **Azure** and **Google Cloud**.

**Docs for this chapter:** [build-along sheet](docs/build-along.md) ·
[decisions (ADRs)](docs/adr/) · [runbook](docs/runbook.md) · [cost](docs/cost.md)

## Your win

**One file builds your server, and one command removes it.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 08: The Neighborhood and the Front Door (VPC + Load Balancer)](../chapter-08-cloud/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
