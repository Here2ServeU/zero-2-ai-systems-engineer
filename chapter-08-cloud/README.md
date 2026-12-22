# Chapter 08 — The Neighborhood and the Front Door (VPC + load balancer)

> Matches **Chapter 08** in the book. Block **2 of 12** on the [course map](../COURSE_MAP.md).
> Milestone tag: `v0.8.0`. Builds on [Chapter 07](../chapter-07-terraform) (same state bucket,
> same habits).

| Stage | Label |
|---|---|
| 1. Build it locally | **Runs free on your laptop** |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** |
| 4. Harden it | **Needs an account that may cost money** (the NAT gateways are not cheap: read [cost](docs/cost.md)) |

---

## The finished thing

You terminate a running server on purpose, in the middle of steady traffic, and nobody notices:

```text
$ make chaos
>>> terminating i-0abc...
----
requests: 600   ok: 600   failed: 0
PASS: no visitor noticed anything
>>> The Auto Scaling group is starting a replacement.
```

```text
THE FRAUD-CHECK BANK                     blocks built: 2 of 12
  [07 Blueprint office] ................. built
  [08 Neighborhood + front door]  <-- you are here (lit)
  [09 Robot inspector] .................. next
```

## The big idea (in plain words)

In Chapter 07 your bank had **one teller** standing on a public street. If that teller got sick,
the bank closed.

A real bank has:

- a **neighborhood** with public streets and private back rooms (a **VPC** with **public** and
  **private subnets**),
- spread across **several buildings** in different parts of town, so one fire doesn't close it
  (**Availability Zones**),
- a **front door** that sends each visitor to a free teller, and stops sending them to a teller
  who isn't answering (a **load balancer**),
- a **manager** who hires a replacement whenever a teller leaves, and extra tellers when the line
  gets long (an **Auto Scaling group**).

```text
                   your laptop (only your IP is allowed in)
                                │
          ┌─────────────────────▼─────────────────────────────┐
          │ VPC 10.80.0.0/16                                  │
          │  public subnets   ┌─────── ALB (front door) ─────┐ │
          │  (street)         │  AZ a          AZ b          │ │
          │                   └──────┬──────────────┬────────┘ │
          │                          │ only the ALB │          │
          │  app subnets      ┌──────▼─────┐ ┌──────▼─────┐    │
          │  (vault in prod)  │ teller 1   │ │ teller 2   │    │
          │                   └────────────┘ └────────────┘    │
          │                   Auto Scaling group: replaces sick tellers
          └────────────────────────────────────────────────────┘
```

## New words (look up anything unfamiliar in the [GLOSSARY](../GLOSSARY.md))

- **VPC (Virtual Private Cloud)**: your own private network inside AWS.
- **Subnet**: a slice of the VPC's addresses in one Availability Zone. **Public** subnets have a
  road to the internet; **private** ones don't.
- **Availability Zone (AZ)**: a separate data center (or group of them) inside a region.
- **CIDR**: a way to write an address range, like `10.80.0.0/16` (65,536 addresses).
- **Internet gateway**: the road between a VPC and the internet.
- **NAT gateway**: a one-way door that lets private servers reach out without anyone reaching in.
- **Load balancer (ALB)**: the front door that shares requests across healthy servers.
- **Target group / health check**: the list of servers behind the ALB, and the `/health` call it
  uses to decide who is healthy.
- **Launch template**: the recipe for one new server.
- **Auto Scaling group (ASG)**: keeps the right number of healthy servers running.
- **Security group reference**: a firewall rule that says "allow *that group*" instead of "allow
  *these addresses*".

---

> **For Windows computer users:** this chapter uses `make`, which Windows does not include.
> The Makefiles run `bash`, so install `make` in one of these ways (option 1 is recommended):
>
> 1. **WSL (Ubuntu)**: open PowerShell **as Administrator** and run:
>    ```powershell
>    wsl --install          # restart your computer when it finishes, then open "Ubuntu"
>    ```
>    then, inside the Ubuntu window:
>    ```bash
>    sudo apt update && sudo apt install -y make
>    ```
> 2. **Git Bash**: install [Git for Windows](https://git-scm.com/download/win) (it includes Git Bash), then in PowerShell run
>    **one** of these:
>    ```powershell
>    winget install ezwinports.make     # Windows Package Manager (built in to Windows 10/11)
>    choco install make                 # if you use Chocolatey (run as Administrator)
>    scoop install make                 # if you use Scoop
>    ```
>    Close and reopen **Git Bash**, and run every `make` command from Git Bash (not PowerShell or Command Prompt).
>
> Check it worked: `make --version` should print a version number.

## Stage 1 — Build it locally

**Goal:** a front door and three tellers on your laptop. Kill one; nobody notices. Free.

### SEE IT

```text
$ make chaos-local
>>> stopping teller 3f2a9c81d0e4
----
requests: 100   ok: 100   failed: 0
different tellers that answered: 3
PASS: no visitor noticed anything
>>> replacing the lost teller (an Auto Scaling group does this for you in AWS)
>>> tellers running now: 3 of 3
```

### UNDERSTAND IT

| Laptop (Stage 1) | AWS (Stage 3) |
|---|---|
| `street` Docker network | public subnets |
| `vault` Docker network (`internal: true`) | private subnets |
| nginx `front-door` | Application Load Balancer |
| `fraud-api` × 3 (`replicas: 3`) | Auto Scaling group of servers |
| `proxy_next_upstream` (try another teller) | ALB health checks |
| you run `docker compose up --scale` | ASG replaces servers by itself |

Open `stage-1-local/docker-compose.yml`. The `fraud-api` service has **no `ports:`**. The only way
in is through `front-door`. Open `stage-1-local/nginx.conf`: `upstream tellers` lists the API, and
Docker's DNS answers with all three copies.

### BUILD IT

**Do it by hand first.** These are the commands `make local` runs:

```bash
cd chapter-08-cloud
docker compose -f stage-1-local/docker-compose.yml up -d --build    # front door + 3 tellers
WAIT_SECONDS=90 bash ../chapter-07-terraform/tests/smoke.sh http://localhost:8080
```

Next time, `make local` does this for you (`make tools` first checks you have everything,
`make local-down` stops it all).

**You should see** the image build, then two `PASS` lines from `http://localhost:8080`.

**We do:** watch the front door share the work. Run this five times:

```bash
curl -si localhost:8080/health | grep X-Teller
```

The address changes: three different tellers are answering.

**You do:** prove the vault is closed. Try to reach a teller directly:

```bash
docker compose -f stage-1-local/docker-compose.yml exec front-door wget -qO- http://fraud-api:5000/health   # works: the door is inside
curl -s --max-time 3 localhost:5000/health || echo "no direct way in"                                     # fails: good
```

### CHECK IT

```bash
make chaos-local
```

**Green result:** `failed: 0` and `PASS: no visitor noticed anything`. Then `make local-down`.

### Stuck?

| You see | Fix |
|---|---|
| `host not found in upstream "fraud-api:5000"` | nginx started before the tellers. Run `make local` again. |
| `Bind for 0.0.0.0:8080 failed: port is already allocated` | Something uses port 8080. Change `"8080:80"` to `"8081:80"` and use 8081. |

### REMEMBER IT

*Why does the `fraud-api` service have no `ports:` line?*

---

## Stage 2 — Make it cloud-ready

**Goal:** two reusable, tested modules: a `network` and a `web-tier`. Free.

### SEE IT

```text
$ make check
tests/network.tftest.hcl... pass       (5 runs)
tests/web_tier.tftest.hcl... pass      (4 runs)
docker-compose.yml: valid
Passed checks: 128, Failed checks: 0, Skipped checks: 10
Stage 2 checks: GREEN
```

### UNDERSTAND IT

```text
stage-2-cloud-ready/modules/
  network/     VPC, public + private subnets per AZ, NAT (none | single | per_az), flow logs
  web-tier/    ALB, target group, launch template, Auto Scaling group, IAM role, security groups
```

Each module has **switches** (variables) so the same code serves dev and prod:

| Switch | Dev | Prod (Stage 4) |
|---|---|---|
| `az_count` | 2 | 3 |
| `nat_mode` | `none` (free) | `per_az` |
| servers in | public subnets | private subnets |
| `cpu_target_percent` | off | 50 |
| `deletion_protection`, `flow_logs`, `detailed_monitoring` | off | on |

### BUILD IT

**1. Read `modules/network/main.tf`.** Find `cidrsubnet(var.cidr_block, 8, count.index)`. It
carves `/24` slices out of the `/16`: public `10.80.0.0/24`, `10.80.1.0/24`; private
`10.80.100.0/24`, `10.80.101.0/24`. Find `aws_default_security_group`: it locks the VPC's built-in
group to no rules at all.

**2. Read `modules/web-tier/main.tf`.** Find the firewall chain
([ADR 0004](docs/adr/0004-chained-security-groups.md)):

```hcl
resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  referenced_security_group_id = aws_security_group.alb.id   # only the front door
  from_port                    = 80
}
```

Then find `health_check_type = "ELB"`: the ASG replaces a server when the load balancer says it
failed `/health`, not just when the machine is off.

**3. Read the tests** in `modules/*/tests/`. `prod_has_one_nat_per_az` proves three NAT gateways
and three routes; `servers_only_trust_the_front_door` proves the firewall chain.

**4. Do it by hand first.** These are the main commands `make check` runs:

```bash
terraform fmt -recursive -check -diff .
(cd stage-2-cloud-ready/modules/network  && terraform init -backend=false && terraform test)
(cd stage-2-cloud-ready/modules/web-tier && terraform init -backend=false && terraform test)
docker compose -f stage-1-local/docker-compose.yml config -q          # is the Stage 1 file valid?
CFG="$PWD/stage-2-cloud-ready/.tflint.hcl"
tflint --init --config "$CFG" && (cd stage-3-ship/aws && tflint --config "$CFG")
checkov -d . --framework terraform --quiet --compact
```

Next time, `make check` does all of this for you, plus `terraform validate` in every folder.

**You do:** break the firewall chain. In `web-tier/main.tf`, replace
`referenced_security_group_id = aws_security_group.alb.id` in `app_from_alb` with
`cidr_ipv4 = "0.0.0.0/0"`. Run `make check`: the test fails. Put it back.

### CHECK IT

**Green result:** `5 passed` and `4 passed`, then `Stage 2 checks: GREEN`.

### Stuck?

| You see | Fix |
|---|---|
| `Error: Invalid function argument ... cidrsubnet` | Your `cidr_block` isn't a `/16`. Use something like `10.80.0.0/16`. |
| `Servers in private subnets need a NAT gateway` | You set `app_in_private_subnets = true` with `nat_mode = "none"`. Pick `single` or `per_az`. |

### REMEMBER IT

*What's the difference between a firewall rule that allows an address range and one that allows a
security group?*

---

## Stage 3 — Ship it

**Goal:** the network and front door in a real cloud, and the chaos test passing there.

### BUILD IT (AWS, the main path)

You need Chapter 07's setup: `export AWS_PROFILE=zero2ai-tf` and its state bucket
(`make state` in `chapter-07-terraform`, once).

**Do it by hand first.** These are the commands `make ship CLOUD=aws` runs:

```bash
BUCKET=$(terraform -chdir=../chapter-07-terraform/stage-3-ship/aws/bootstrap-state output -raw state_bucket)
printf 'bucket = "%s"\nkey = "ch08/dev/terraform.tfstate"\nregion = "us-east-1"\nuse_lockfile = true\nencrypt = true\n' \
  "$BUCKET" > stage-3-ship/aws/backend.hcl
cd stage-3-ship/aws
terraform init -reconfigure -backend-config=backend.hcl
terraform apply -var-file=dev.tfvars -var="allowed_http_cidrs=[\"$(curl -s https://checkip.amazonaws.com)/32\"]"
cd ../..
WAIT_SECONDS=600 bash ../chapter-07-terraform/tests/smoke.sh "$(terraform -chdir=stage-3-ship/aws output -raw api_url)"
```

Next time, `make ship CLOUD=aws` does all of this for you. What happened:

1. Writes `backend.hcl` (state at `ch08/dev/terraform.tfstate` in the Chapter 07 bucket).
2. Shows the plan. **Read it:** about 30 resources: the VPC, 4 subnets, route tables, the ALB, its
   listener and target group, a launch template, the ASG, 2 security groups, 4 rules, an IAM role.
   No `aws_nat_gateway` in dev. Type `yes`.
3. Waits for the servers to boot and pass `/health` (up to 10 minutes*), then runs the smoke test
   against the load balancer's address.

**Look around (we do it together):**

- **VPC → Your VPCs**: `zero2ai-ch08-dev-vpc`. **Subnets**: four, in two AZs.
- **EC2 → Load Balancers**: the ALB. **Target groups → Targets**: two *healthy* servers in two AZs.
- **EC2 → Auto Scaling groups → zero2ai-ch08-dev-asg → Activity**: the two launches.

**Then break it on purpose.** By hand, `make chaos` is: steady traffic in the background, then
terminate one healthy server:

```bash
URL=$(terraform -chdir=stage-3-ship/aws output -raw api_url)
ASG=$(terraform -chdir=stage-3-ship/aws output -raw asg_name)
bash tests/load-loop.sh "$URL" 120 &                       # a visitor every 0.2 s for 2 minutes
sleep 10
VICTIM=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$ASG" \
  --query 'AutoScalingGroups[0].Instances[?HealthStatus==`Healthy`].InstanceId | [0]' --output text)
aws ec2 terminate-instances --instance-ids "$VICTIM" >/dev/null
wait                                                       # read the failed: count
```

Next time, `make chaos` does this for you.

It sends a request every 0.2 seconds for 2 minutes, and terminates a healthy server after 10
seconds. **You should see** `failed: 0`. Then watch the replacement arrive in **Activity**
(a few minutes*).

**You do:** scale by hand. Set `desired_capacity = 3` in `stage-3-ship/aws/dev.tfvars`, run
`make ship CLOUD=aws`, and watch a third target join. Set it back to 2.

**Clean up:**

```bash
make down CLOUD=aws ENV=dev
```

### BUILD IT (Azure alternative)

`stage-3-ship/azure`: a Virtual Network, a Standard Load Balancer with an `/health` probe, and a
Virtual Machine Scale Set over two zones with automatic instance repair.

```bash
az login
make ship CLOUD=azure
make down CLOUD=azure
```

### BUILD IT (Google Cloud alternative)

`stage-3-ship/gcp`: a custom VPC, Cloud NAT, a regional managed instance group with autohealing,
and a global Application Load Balancer protected by a Cloud Armor allow list (your IP only).

```bash
gcloud services enable compute.googleapis.com
make ship CLOUD=gcp
make down CLOUD=gcp
```

### Swap table

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Private network | VPC + subnets per AZ | VNet + subnet (zone-redundant) | VPC (custom mode) + regional subnet |
| Front door | Application Load Balancer | Standard Load Balancer (+ App Gateway for layer 7) | Global external Application LB |
| "Only my IP" | ALB security group | NSG on the subnet | Cloud Armor policy |
| Tellers that replace themselves | Auto Scaling group + ELB health check | VM Scale Set + automatic instance repair | Regional MIG + autohealing |
| One-way door out | NAT gateway | LB outbound rule / NAT Gateway | Cloud NAT |
| Rolling replacement | Instance refresh | Rolling upgrade policy | MIG update policy |

### CHECK IT

**Green result:** two `PASS` lines from the load balancer and `failed: 0` from `make chaos`.

### Stuck?

| You see | Fix |
|---|---|
| `FAIL: .../health did not answer in 600s` | **Target groups → Targets**: if *unhealthy*, read the bootstrap log through Session Manager ([runbook](docs/runbook.md)). |
| `make chaos` shows a few failures | One or two can happen while the ALB notices (health check every 15s). More than that: check both targets were *healthy* before you started. |
| `VpcLimitExceeded: The maximum number of VPCs has been reached` | AWS allows 5 VPCs per region, and leftovers from earlier runs count. Delete them with `chapter-10-kubernetes/scripts/delete-vpc.sh`: [Clean up a leftover VPC](../chapter-10-kubernetes/PLATFORM.md#clean-up-a-leftover-vpc). |

### REMEMBER IT

*In dev, the servers have public IPs. Why can't anyone on the internet reach them?*

---

## Stage 4 — Harden it

**Goal:** the version a company would run: three AZs, servers out of reach, automatic scaling,
and alarms that tell you before customers do.

### UNDERSTAND IT

`stage-4-harden/prod.tfvars` flips the switches, and `stage-4-harden/modules/alarms` adds the
watching. Same Stage 3 stack.

| Quality | What changes | Where |
|---|---|---|
| **Highly available** | 3 AZs; one NAT per AZ; at least 3 servers (one per AZ) | `prod.tfvars` |
| **Reliable** | Autoscaling keeps CPU near 50% (3 to 6 servers); rolling instance refresh keeps half healthy during changes | `cpu_target_percent`, `instance_refresh` |
| **Secure** | Servers in private subnets with no public IP; flow logs of rejected connections; deletion protection on the ALB; HTTPS with TLS 1.2+/1.3 when you add a certificate | `prod.tfvars`, `network`, `web-tier` |
| **Observable** | Alarms on 5xx errors, p95 latency, and healthy server count, each linking to the [runbook](docs/runbook.md) | `alarms` module |
| **Cost-efficient** | Budget on `Chapter=08`; `nat_mode = "single"` documented as the cheaper trade-off | `alarms`, [ADR 0002](docs/adr/0002-nat-gateway-trade-off.md) |

### BUILD IT

**Do it by hand first.** `make harden` is Stage 3's commands with prod's settings file and its own
state key:

```bash
export TF_VAR_alert_email="you@example.com"
BUCKET=$(terraform -chdir=../chapter-07-terraform/stage-3-ship/aws/bootstrap-state output -raw state_bucket)
printf 'bucket = "%s"\nkey = "ch08/prod/terraform.tfstate"\nregion = "us-east-1"\nuse_lockfile = true\nencrypt = true\n' \
  "$BUCKET" > stage-3-ship/aws/backend.hcl
cd stage-3-ship/aws
terraform init -reconfigure -backend-config=backend.hcl
terraform apply -var-file=../../stage-4-harden/prod.tfvars -var="allowed_http_cidrs=[\"$(curl -s https://checkip.amazonaws.com)/32\"]"
cd ../..
```

Next time, `make harden` does this for you (same as `make ship CLOUD=aws ENV=prod`).

1. Confirm the SNS email subscription. While the first servers are still booting (up to 10
   minutes*), *healthy-hosts-low* may fire once and then clear. That's expected on a brand-new stack.
2. **Outputs:** `azs` lists three zones; `nat_gateway_count = 3`; three `alarm_names`.
3. **EC2 → Instances:** the prod servers have **no public IPv4 address**.
4. Run the chaos test against prod:

   ```bash
   make chaos ENV=prod
   ```

   With three servers across three AZs, losing one leaves two. **You should see** `failed: 0`,
   and the *healthy-hosts-low* alarm may fire and clear on its own as the ASG replaces the server.
   That's the alarm doing its job.

**You do: HTTPS (optional, needs a domain you own).** Request a public certificate in
**Certificate Manager** for e.g. `api.example.com`, validate it with DNS, put its ARN in
`certificate_arn` in `prod.tfvars`, and `make harden`. HTTP now redirects to HTTPS. Point a DNS
record at the ALB's name.

**Azure and Google Cloud hardening:** `zones = ["1","2","3"]` and more `instances` in Azure (add a
NAT Gateway and autoscale settings with `azurerm_monitor_autoscale_setting`); in Google Cloud, a
`google_compute_region_autoscaler` on the MIG, a managed SSL certificate on an HTTPS proxy, and
Cloud Monitoring alert policies on `loadbalancing.googleapis.com/https/request_count` by response code.

### CHECK IT

**Green result:** three AZs, no public IPs on prod servers, `failed: 0` from `make chaos ENV=prod`,
and three alarms back in **OK**.

### Clean up (always)

```bash
make down CLOUD=aws ENV=prod     # turns off deletion protection first
make down CLOUD=aws ENV=dev
```

### Stuck?

| You see | Fix |
|---|---|
| `DeletionProtection is enabled` on destroy | Use `make down ENV=prod`: it switches protection off first. |
| Prod servers never get healthy | Private servers need the NAT to download the app. Check `nat_gateway_count` is above 0 and **VPC → NAT gateways** shows *Available*. |
| `make down` ends with `DependencyViolation` on the VPC or a subnet | The load balancer or NAT gateway was still shutting down. Run `make down` again. Still there? Delete it with `chapter-10-kubernetes/scripts/delete-vpc.sh`: [Clean up a leftover VPC](../chapter-10-kubernetes/PLATFORM.md#clean-up-a-leftover-vpc). |

### REMEMBER IT

*Which costs more in prod: the servers or the NAT gateways? What do you give up by using one NAT?*

---

## Try it yourself

1. **Two kinds of 5xx.** Stop the container on every server (SSM: `sudo docker stop fraud-api`).
   Which metric rises: `HTTPCode_Target_5XX_Count` or `HTTPCode_ELB_5XX_Count`? Why?
2. **Single NAT.** Set `nat_mode = "single"` in `prod.tfvars`. What does `terraform plan` remove?
   What's the monthly saving in [docs/cost.md](docs/cost.md)?
3. **Count the IPs.** How many public IPv4 addresses does dev use? (Hint: servers and the ALB.)

## What you just learned

- Your own **VPC** with **public and private subnets** across **Availability Zones**.
- **NAT** as a one-way door, and its cost trade-off.
- A **load balancer** that only sends traffic to servers passing **health checks**.
- An **Auto Scaling group** that replaces sick servers and scales with load.
- **Chained security groups**: the internet → the front door → the servers, nothing else.
- Chaos testing: break it on purpose and measure that users didn't notice.

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) ·
[cost](docs/cost.md)

## Where to next

[Chapter 09 — The Robot Inspector](../chapter-09-cicd): a robot that tests, scans, signs, and
publishes every change, so your servers pull a checked image instead of building their own.
