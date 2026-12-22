# The Cloud Platform (Chapters 10–18): Terraform → EKS → Helm

> Shared by every chapter from Chapter 10 on. Build it **once** per environment, run any
> chapter's cloud track on it, then **destroy it** when you stop for the day.

**Labels:** Needs an account that may cost money · Needs the internet · Easier with a helper the first time

---

> ### Money first
>
> While the platform exists you pay for it, even when nothing is happening:
>
> | Piece | Roughly | Notes |
> |---|---|---|
> | EKS control plane | $0.10/hour (~$73/month) | One per environment |
> | 2 × t3.medium nodes (dev, Spot) | ~$0.03/hour | prod uses 3 × t3.large On-Demand |
> | 2 × m7i-flex.large nodes (AWS **Free plan**, any env) | ~$0.19/hour | Paid from your credits; see below |
> | Platform ALB (shared by Grafana + every chapter's app) | ~$0.025/hour | One per environment, while the platform exists |
> | NAT gateway (qa/prod only) | ~$0.045/hour | dev has none |
>
> A 3-hour dev session costs about **$0.50–$1**. A forgotten prod platform costs **$250+/month**.
> **Always finish with `platform-down.sh`.** Get permission first if the account isn't yours.

## The big idea (in plain words)

On your laptop, Kubernetes was a toy kitchen. In the cloud it's a real restaurant. Three tools
build and run it:

- **Terraform** builds the building: the network, the Kubernetes cluster (**EKS**), the image
  shelves (**ECR**), and the permissions. You learned it in Chapters 07–08. Chapter 10 uses the same
  layout and `dev` / `qa` / `prod` files, with its **own** state bucket, so it needs nothing from Chapter 08.
- **EKS** (Elastic Kubernetes Service) is Kubernetes that AWS runs for you. Same `kubectl`
  commands as your laptop.
- **An ALB** (Application Load Balancer) is the platform's **front door**: one public address
  that reaches Grafana, Prometheus and every chapter's app, from your browser or with `curl`.
- **Helm** is Kubernetes' **package manager**. A **chart** is a folder of YAML **templates** with
  blanks; a **values** file fills in the blanks. One command installs, upgrades, or rolls back
  an app.

**Every chapter from 10 to 18** uses the four stages (build it locally → make it cloud-ready →
ship it → harden it) with the same kind of `make` commands; this platform is for **Stages 3 and 4**
(`make build ship test`, then `make harden`). Each stage's README section starts with **Do it by
hand first**: the real `docker`, `helm`, `kubectl` and `terraform` commands behind each target.

## What's where

Chapter 10 is **self-contained**: everything the platform needs is in this folder. Chapters
11–18 add their own `stage-*/` folders and reuse the chart, `scripts/lib.sh` and the platform.

```text
chapter-10-kubernetes/
├── PLATFORM.md          # this guide
├── Makefile, README.md  # Chapter 10's four stages (stage-1-local/ ... stage-4-harden/, docs/)
├── terraform/
│   ├── backend/         # Chapter 10's OWN S3 state bucket + DynamoDB lock (no Chapter 08 needed)
│   ├── modules/
│   │   ├── vpc/         # the same network brick as Chapter 08 (+ optional private subnets & NAT)
│   │   ├── eks/         # cluster, node group, core add-ons, admin access
│   │   ├── ecr/         # one image registry per chapter app
│   │   └── pod-identity-role/  # AWS permissions for one pod, no access keys
│   ├── eks/             # stack: network + cluster + ECR + IAM   (environments/dev|qa|prod)
│   └── eks-addons/      # stack: Helm-installed cluster software + the platform ALB (platform-alb.tf)
├── helm/zero2ai-app/    # ONE chart every chapter installs with its own values
├── scripts/
│   ├── platform-up.sh / platform-down.sh   # build / destroy the whole platform
│   ├── delete-vpc.sh                       # last resort: delete a leftover VPC and everything in it
│   ├── urls.sh / status.sh                 # every ALB address / what's running
│   ├── check-tools.sh / check-aws-permissions.sh   # tools installed? AWS login allowed?
│   ├── put-llm-secret.sh / validate-chart.sh
│   ├── lib.sh                              # shared helpers every chapter's stage-3-ship/aws/cloud.sh sources
│   └── local-up.sh / local-test.sh / local-down.sh   # Chapter 10, Stage 1 (kind/Docker Desktop/minikube)
└── stage-3-ship/aws/cloud.sh   # Chapter 10's Stage 3-4 deploy script (every chapter has its own)

chapter-NN-*/   (Chapters 11-18)
├── Makefile, README.md            # the chapter's four stages and its make targets
├── app/                           # the chapter's code and tests (when it has an app)
├── stage-1-local/ stage-2-cloud-ready/ stage-3-ship/{aws,azure,gcp}/ stage-4-harden/
└── docs/                          # build-along sheet, ADRs, runbook, cost
```

### dev vs qa vs prod (same code, different settings files)

| Setting | dev | qa | prod |
|---|---|---|---|
| Nodes | 2 × t3.medium **Spot**, public subnets | 2 × t3.medium Spot, **private** subnets + NAT | 3 × t3.large **On-Demand**, private, **3 AZs** |
| Control-plane logs | off | api, audit, authenticator (7 days) | all (30 days) |
| Secrets encrypted with KMS | no | yes | yes |
| ECR tags | can be overwritten | can be overwritten | **immutable** |
| Prometheus | 2 days, no disk | 3 days | 15 days on a 20 GB disk |
| Load balancer controller / Alertmanager | 1 copy | 1 copy | 2 copies |

> **On AWS's Free plan** (Chapter 07 picks it), AWS only launches *Free Tier* instance types, and
> t3.medium isn't one. `platform-up.sh` asks AWS which plan your account is on. On the Free plan it
> adds `environments/free-plan.tfvars`, so the nodes are **m7i-flex.large On-Demand** (2 vCPU,
> 8 GiB) in every environment, paid from your credits. You don't do anything.

## Step 1 — Tools (once)

You need: **AWS CLI** (logged in, Chapter 07), **Terraform**, **kubectl**, **Helm 3**, **Docker**,
**git**, **curl**. Check them all at once from the top of the repo:

```bash
bash chapter-10-kubernetes/scripts/check-tools.sh
```

**Your AWS login needs `AdministratorAccess`**: use the `zero2ai-admin` user from
[Chapter 07's account setup](../chapter-07-terraform/stage-3-ship/aws/ACCOUNT_SETUP.md). An older
IAM user with hand-picked policies usually lacks a few of the permissions the platform needs. Check
yours (free, about 10 seconds, changes nothing):

```bash
bash chapter-10-kubernetes/scripts/check-aws-permissions.sh dev     # or: make check-aws
```

**You should see:** `[OK] Your AWS login may do everything the dev platform needs`. If it lists
missing permissions instead, it also writes them as a ready-to-attach policy in
`.zero2ai/dev/missing-aws-permissions.json` and prints the two commands to attach it.

> **Windows:** run every script in **Git Bash**. **Apple Silicon Mac:** nothing special — the
> scripts build images for `linux/amd64`, which is what the EKS nodes run.

## Step 2 — Build the platform (~20 minutes)

```bash
bash chapter-10-kubernetes/scripts/platform-up.sh dev
```

It runs, in order:

0. Checks your **AWS permissions** (`check-aws-permissions.sh`, from Step 1). If one is missing, it
   stops here, before anything is built or billed. It also asks AWS whether your account is on the
   **Free** or **Paid** plan, and says which nodes you'll get.
1. Checks Chapter 10's **state backend** (`terraform/backend`) exists, and creates it the first time
   (bucket `zero2ai-eks-tfstate-<account>`, lock table `zero2ai-eks-terraform-locks`).
2. `terraform apply` in `chapter-10-kubernetes/terraform/eks` with `environments/dev.tfvars`
   → VPC, EKS cluster, node group, ECR repositories, IAM roles, MLflow bucket, LLM secret envelope.
3. `terraform apply` in `chapter-10-kubernetes/terraform/eks-addons`
   → Helm installs the AWS Load Balancer Controller, metrics-server, Cluster Autoscaler,
   External Secrets, and Prometheus + Grafana. Then it builds the **platform ALB** (see below).
4. Points `kubectl` at the cluster and prints every URL (`urls.sh`).

Terraform shows each plan and waits for you to type `yes` (set `AUTO_APPROVE=1` to skip that).

**What you should see at the end:** `kubectl get nodes` lists 2 nodes `Ready`, then a list of
addresses starting with `http://k8s-zero2ai-....us-east-1.elb.amazonaws.com`.

Prefer doing it by hand? It's the Chapter 08 routine (backend once, then each stack):

```bash
cd chapter-10-kubernetes/terraform/eks
terraform init -reconfigure -backend-config=environments/dev.tfbackend \
  -backend-config="bucket=$(terraform -chdir=../backend output -raw state_bucket)"
terraform plan  -var-file=environments/dev.tfvars
terraform apply -var-file=environments/dev.tfvars
$(terraform output -raw configure_kubectl)
cd ../eks-addons
# same init / plan / apply with this folder's environments/dev.* files
```

## Step 3 — Do the chapters

| Chapter | Stage 3 / Stage 4 guides | Image | What Stage 4 adds |
|---|---|---|---|
| 10 Kubernetes | [Stage 3](README.md#stage-3--ship-it) · [Stage 4](README.md#stage-4--harden-it) | fraud-api (Chapter 09's app) | HPA, PDB, zone spread, NetworkPolicy, ALB, signed images only (Kyverno) |
| 11 Monitoring | [Stage 3](../chapter-11-monitoring/README.md#stage-3--ship-it) · [Stage 4](../chapter-11-monitoring/README.md#stage-4--harden-it) | metrics-api | ServiceMonitor, SLO burn-rate alerts, dashboard as code, alert drill |
| 12 AIOps | [Stage 3](../chapter-12-aiops/README.md#stage-3--ship-it) · [Stage 4](../chapter-12-aiops/README.md#stage-4--harden-it) | aiops | guard reads real Prometheus metrics and scales the app inside guardrails (RBAC, cooldown, kill switch) |
| 13 Retraining | [Stage 3](../chapter-13-retraining/README.md#stage-3--ship-it) · [Stage 4](../chapter-13-retraining/README.md#stage-4--harden-it) | retrain, mlflow | MLflow (no public entrance) with model files in S3 via Pod Identity, weekly retrain; Stage 4: registry on RDS, human approval |
| 14 Safe releases | [Stage 3](../chapter-14-deployment/README.md#stage-3--ship-it) · [Stage 4](../chapter-14-deployment/README.md#stage-4--harden-it) | metrics-api (Chapter 11's) | Argo Rollouts canary on :8014; Stage 4: Prometheus analysis, automatic abort |
| 15 Dashboards | [Stage 3](../chapter-15-dashboards/README.md#stage-3--ship-it) · [Stage 4](../chapter-15-dashboards/README.md#stage-4--harden-it) | none (ConfigMaps) | Control room + cost dashboards as code; Stage 4: control-room alerts, OpenCost |
| 16 LLM gateway | [Stage 3](../chapter-16-llm/README.md#stage-3--ship-it) · [Stage 4](../chapter-16-llm/README.md#stage-4--harden-it) | llm-api | no public entrance; provider key from Secrets Manager; HA, NetworkPolicy, error/latency/spend alerts |
| 17 RAG | [Stage 3](../chapter-17-rag/README.md#stage-3--ship-it) · [Stage 4](../chapter-17-rag/README.md#stage-4--harden-it) | rag-api | index inside the image, no key, no public entrance; HA, gateway-error and refusal alerts |
| 18 Capstone | [Stage 3](../chapter-18-prodllm/README.md#stage-3--ship-it) · [Stage 4](../chapter-18-prodllm/README.md#stage-4--harden-it) | prod-llm | the public front door on :8018: keys, budgets, guardrails; Stage 4: Valkey (ElastiCache), Argo canary, SLO alerts, dashboard |

Apps with a public entrance get their own port on the platform ALB (Step 4), your IP only:
Chapter **NN** answers at `http://<platform-alb>:80NN` (10 → `:8010`, 11 → `:8011`, 14 → `:8014`,
18 → `:8018`). Chapters 12, 13, 15, 16 and 17 have no public entrance on purpose.

Every chapter:

```bash
cd chapter-10-kubernetes          # or any chapter up to 18 (make help lists its targets)
make build ship test              # Stage 3
make harden                       # Stage 4 (see each README for its checks and drills)
make down                         # remove this chapter's app (keeps the cluster)
```

Use another environment by prefixing `ENV=qa` or `ENV=prod`, e.g. `make ship ENV=prod`.

## Step 4 — Reach the cluster: the platform ALB

The add-ons stack builds **one** internet-facing **Application Load Balancer** for the whole
cluster ([`eks-addons/platform-alb.tf`](terraform/eks-addons/platform-alb.tf)).
Every service gets its own **port** on it, so you never need `port-forward` to look around:

| Address | What's there | Who can open it |
|---|---|---|
| `http://<alb>/` | Landing page with a link to everything below | `alb_allowed_cidrs` (default: anyone) |
| `http://<alb>:3000` | Grafana (user `admin`) | `alb_allowed_cidrs` |
| `http://<alb>:9090` | Prometheus | **your IP only** (no login, so `platform-up.sh` locks it to you) |
| `http://<alb>:9093` | Alertmanager | your IP only |
| `http://<alb>:8010`, `:8011`, `:8014`, `:8018` | Chapters 10, 11, 14 and 18's apps (`make ship` in each) | your IP only (`ingress.allowedCidrs`, set by `make ship`) |

**In the browser:** open the landing page and click.

**From the command line:**

```bash
bash chapter-10-kubernetes/scripts/urls.sh                       # every address, plus ready-made curl commands
ALB=$(terraform -chdir=chapter-10-kubernetes/terraform/eks-addons output -raw platform_alb_hostname)
curl -i http://$ALB/                                # landing page (HTTP 200)
curl -s http://$ALB:3000/api/health                 # Grafana
curl -s http://$ALB:8010/health                     # Chapter 10, after its make ship
terraform -chdir=chapter-10-kubernetes/terraform/eks-addons output -raw grafana_admin_password
kubectl get nodes                                   # the cluster's own API (not through the ALB)
bash chapter-10-kubernetes/scripts/status.sh                     # nodes, releases, apps, load balancers
```

**How it works.** Every Ingress with the annotation `alb.ingress.kubernetes.io/group.name: zero2ai`
is merged by the AWS Load Balancer Controller into the **same** ALB. The Helm chart does this by
default (`ingress.groupName: zero2ai`), and each chapter's `stage-3-ship/aws/values.yaml` picks its port with
`ingress.port: 80NN`. One ALB instead of one per chapter: cheaper, and one address to remember.

**Settings** (in `eks-addons/environments/<env>.tfvars`):

- `alb_allowed_cidrs` — who may open the landing page and Grafana. In prod, use your office/VPN ranges.
- `alb_admin_cidrs` — who may open Prometheus/Alertmanager. `platform-up.sh` sets it to your
  current public IP; if your IP changes, rerun `platform-up.sh`. Empty = not exposed.
- Want HTTPS? With your own domain and an ACM certificate, set `ingress.host` and
  `ingress.certificateArn` in a chapter's values (host-based routing on 443).

Port-forward still works exactly like on your laptop if you prefer it:

```bash
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80   # http://localhost:3000
```

## Step 5 — Destroy (every time you stop)

```bash
bash chapter-10-kubernetes/scripts/platform-down.sh dev
```

It removes every app first, then destroys the add-ons (which deletes the platform ALB; the script
waits until AWS confirms it's gone), then the cluster and network. The tiny state backend stays for next time.

## Clean up a leftover VPC

AWS allows **5 VPCs per region**, and the default VPC counts as one. Chapter 08 builds a VPC for each
environment, and so does this platform. A VPC left behind by an interrupted or failed destroy
still counts, so sooner or later `terraform apply` stops with:

```text
Error: creating EC2 VPC: ... VpcLimitExceeded: The maximum number of VPCs has been reached.
```

And you can't delete a VPC while anything is still inside it. The console and `terraform destroy`
say:

```text
DependencyViolation: The vpc 'vpc-0abc123def4567890' has dependencies and cannot be deleted.
```

**1. Try the normal way first.** It deletes everything Terraform built, in the right order: `make down`
in the chapter that built the VPC, or `bash chapter-10-kubernetes/scripts/platform-down.sh <env>`
for this platform. Run it twice if the first run fails; a load balancer can take a few minutes to let go.

**2. Find the leftovers.** List every VPC in the course region:

```bash
aws ec2 describe-vpcs --region us-east-1 \
  --query 'Vpcs[].[VpcId,IsDefault,CidrBlock,Tags[?Key==`Name`]|[0].Value]' --output table
```

The course's VPCs are named `zero2ai-ch08-<env>-vpc` (Chapter 08) and `zero2ai-eks-<env>-vpc` (this
platform). **Never delete** the VPC whose `IsDefault` is `True` (Chapter 07 uses it). Leave alone any
VPC you don't recognise, too: if the account is shared, it may be someone else's.

**3. If it's a platform VPC, delete what's inside it with its own command first.** The script below
refuses to start while the VPC still holds an EKS cluster (its node group would start new servers as
fast as the script stops them) or a database (the script never deletes data):

| Still in the VPC | Delete it with |
|---|---|
| EKS cluster `zero2ai-eks-<env>` | `bash chapter-10-kubernetes/scripts/platform-down.sh <env>` |
| RDS database (Chapter 13, Stage 4) | `make down-db` in `chapter-13-retraining` |
| ElastiCache / Valkey (Chapter 18, Stage 4) | `make down-redis` in `chapter-18-prodllm` |

**4. Delete the VPC and everything in it** with
[`scripts/delete-vpc.sh`](scripts/delete-vpc.sh). Run it from the top of the repo (Git Bash on Windows):

```bash
AWS_REGION=us-east-1 VPC=vpc-0abc123def4567890 bash chapter-10-kubernetes/scripts/delete-vpc.sh
```

First it checks, and stops without deleting anything, if the VPC isn't in that region, is the
default VPC, or still holds something from step 3. Then it shows the VPC's name and range and asks
you to type its ID again. After that it deletes, in this order: Auto Scaling groups (Chapter 08's
servers; otherwise they replace every server it stops), servers, load balancers, NAT gateways and
their Elastic IPs (both cost money), VPC endpoints. Then it waits 2 minutes and deletes the network
interfaces nothing uses any more. After that come the internet gateway, subnets, route tables,
network ACLs, security groups, and last the VPC itself.

**You should see:** `Deleted vpc-0abc123def4567890` after about 3–5 minutes (longer with Auto Scaling
groups). Run step 2 again: the VPC is gone from the list.

If it says `Couldn't check for ...`, your login may not look at that service: check that service's
console page for anything in the VPC before you type the ID.

If it ends with `Something is still in vpc-...` instead, it prints a table of what's still connected
to the VPC. The **Description** column names the owner (for example a load balancer or a database).
Something may simply have been shutting down: wait a few minutes and run the same command again; it
only deletes what's left. If the same items stay, delete them in the console, then run it again.

Terraform notices what the script deleted the next time it runs, and builds new ones. Nothing else to fix.

## If something breaks

- **`AWS permissions missing; nothing was built`** → Your login can't do everything the platform
  needs. Use `zero2ai-admin` (Chapter 07), or attach the policy the check wrote to
  `.zero2ai/<env>/missing-aws-permissions.json` (it prints the commands). If AWS answers
  `LimitExceeded`, the user already has the maximum of 10 managed policies or 2,048 bytes of inline policy:
  attach the policy to one of the user's groups instead (`aws iam attach-group-policy`).
- **`AccessDeniedException ... is not authorized to perform: <action>`** during `terraform apply`
  → Same cause, found the slow way. Run `check-aws-permissions.sh <env>`, fix what it lists, and
  re-run `platform-up.sh`; Terraform continues from where it stopped. (The check is skipped if your
  login may not use the IAM policy simulator; `SKIP_AWS_PERMISSION_CHECK=1` skips it on purpose.)
- **`AsgInstanceLaunchFailures ... The specified instance type is not eligible for Free Tier`**
  (node group `CREATE_FAILED`, about 15 minutes in) → Your account is on AWS's Free plan, and the
  nodes were built without `free-plan.tfvars`. Get the latest course files (`git pull`), then re-run
  `platform-up.sh dev`. It should print `[OK] AWS Free plan: the nodes will be m7i-flex.large`.
  Terraform replaces the failed node group and keeps everything else. If it prints "Couldn't tell
  whether your AWS account is on the Free or Paid plan" instead, your AWS CLI is older than 2.32:
  update it (Chapter 07, Part E1), or run `export AWS_ACCOUNT_PLAN=FREE` and re-run.
- **`Cluster zero2ai-eks-dev not found`** → Run `platform-up.sh dev` first, or set the same `ENV`
  you built.
- **`No image recorded for 'fraud-api'`** → Run `make build` in that chapter first.
- **`docker push` says `denied` / `no basic auth credentials`** → Your ECR login expired (12
  hours). `make build` logs in again; just rerun it.
- **Pods `ImagePullBackOff` with `exec format error` in logs** → The image was built for ARM.
  Use `make build`; it always builds `linux/amd64`.
- **Browser says "can't reach" right after `platform-up.sh`** → A new ALB needs 1–3 minutes
  before its DNS name works. Wait and reload; `nslookup <alb-hostname>` should return addresses.
- **Prometheus on `:9090` times out but Grafana works** → Your public IP changed since
  `platform-up.sh`. Rerun it (it updates `alb_admin_cidrs`), or use port-forward.
- **Ingress has no address after 5 minutes** → `kubectl -n zero2ai describe ingress <name>` and
  `kubectl -n kube-system logs deploy/aws-load-balancer-controller`. Usually a missing subnet tag
  or IAM permission; both come from Terraform, so re-run `platform-up.sh`.
- **`terraform destroy` hangs on the VPC or subnets** → A load balancer still exists. Run
  `platform-down.sh` (it deletes apps first), or delete `k8s-*` load balancers in the EC2 console.
  Still stuck, or it ends with `DependencyViolation`? Use `delete-vpc.sh`: see
  [Clean up a leftover VPC](#clean-up-a-leftover-vpc).
- **`VpcLimitExceeded: The maximum number of VPCs has been reached`** → Old VPCs (from Chapter 08 or
  earlier platforms) use up the region's 5. Delete the leftovers:
  [Clean up a leftover VPC](#clean-up-a-leftover-vpc).
- **`Error: Kubernetes cluster unreachable` in eks-addons** → Your AWS login expired or kubectl
  isn't configured. `aws sts get-caller-identity`, then re-run.

## Where to next

Start with [Chapter 10, Stage 3](README.md#stage-3--ship-it).
