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
> | Platform ALB (shared by Grafana + every Phase 3 app) | ~$0.025/hour | One per environment, while the platform exists |
> | Phase 2A NLB | ~$0.025/hour | Only while a chapter's Phase 2A is running |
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

**Chapters 10–12** use the four stages (build it locally → make it cloud-ready → ship it →
harden it) with the same `make` commands in every chapter; this platform is for **Stages 3 and 4**
(`make build ship test`, then `make harden`). **Chapters 13–18** still use three phases while they
move to the four stages; this platform is for their Phases 2 and 3:

| Phase | What you do | Tested how |
|---|---|---|
| **1 — Build it on your laptop** | Learn the idea, then pack it into a container. No AWS. | curl on your laptop |
| **2A — Promote it: plain YAML** | `kubectl apply` plain YAML, same as your laptop. Image comes from ECR. | port-forward + curl (like local), then a public load balancer |
| **2B — Promote it: Helm** | `helm upgrade --install` the shared chart with the chapter's `cloud/phase2b-helm/values.yaml`. | port-forward + curl + `helm test` |
| **3 — Run it like a Fortune 500 company** | Same release, plus `cloud/phase3-production/values.yaml`: autoscaling, disruption budget, zone spreading, network policy, hardened security, a port on the platform ALB, monitoring/alerts, managed secrets. | platform ALB + `helm test` + checking each safety net |

## What's where

Chapter 10 is **self-contained**: everything the platform needs is in this folder. Chapters
11–18 only add their own `cloud/` files and reuse what's here.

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
│   ├── urls.sh / status.sh                 # every ALB address / what's running
│   ├── check-tools.sh / put-llm-secret.sh / validate-chart.sh
│   ├── lib.sh                              # shared helpers every chapter's cloud/*.sh sources
│   └── local-up.sh / local-test.sh / local-down.sh   # Chapter 10, Stage 1 (kind/Docker Desktop/minikube)
└── stage-3-ship/aws/cloud.sh   # Chapter 10's Stage 3-4 deploy script (Chapters 11, 12 have their own)

chapter-11-monitoring/, chapter-12-aiops/    # four stages: Makefile + stage-*/ + docs/

chapter-NN-*/cloud/   (Chapters 13-18, until they move to four stages)
├── README.md                      # Phase 2 guide
├── PRODUCTION.md                  # Phase 3 guide
├── phase2a-yaml/*.yaml            # Phase 2A: plain Kubernetes YAML
├── phase2b-helm/values.yaml       # Phase 2B: Helm values
├── phase3-production/values.yaml  # Phase 3: production values (+ values-prod.yaml for ENV=prod)
├── deploy.sh                      # build | 2a | 2b | 3
├── test.sh                        # 2a | 2b | 3
└── down.sh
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

## Step 1 — Tools (once)

You need: **AWS CLI** (logged in, Chapter 07), **Terraform**, **kubectl**, **Helm 3**, **Docker**,
**git**, **curl**. Check them all at once from the top of the repo:

```bash
bash chapter-10-kubernetes/scripts/check-tools.sh
```

> **Windows:** run every script in **Git Bash**. **Apple Silicon Mac:** nothing special — the
> scripts build images for `linux/amd64`, which is what the EKS nodes run.

## Step 2 — Build the platform (~20 minutes)

```bash
bash chapter-10-kubernetes/scripts/platform-up.sh dev
```

It runs, in order:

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

| Chapter | Phase 2 / Phase 3 guides | Image | What Phase 3 adds |
|---|---|---|---|
| 10 Kubernetes | [Stage 3](README.md#stage-3--ship-it) · [Stage 4](README.md#stage-4--harden-it) | fraud-api (Chapter 09's app) | HPA, PDB, zone spread, NetworkPolicy, ALB, signed images only (Kyverno) |
| 11 Monitoring | [Stage 3](../chapter-11-monitoring/README.md#stage-3--ship-it) · [Stage 4](../chapter-11-monitoring/README.md#stage-4--harden-it) | metrics-api | ServiceMonitor, SLO burn-rate alerts, dashboard as code, alert drill |
| 12 AIOps | [Stage 3](../chapter-12-aiops/README.md#stage-3--ship-it) · [Stage 4](../chapter-12-aiops/README.md#stage-4--harden-it) | aiops | guard reads real Prometheus metrics and scales the app inside guardrails (RBAC, cooldown, kill switch) |
| 13 Retraining | [Stage 3](../chapter-13-retraining/README.md#stage-3--ship-it) · [Stage 4](../chapter-13-retraining/README.md#stage-4--harden-it) | retrain, mlflow | MLflow (no public entrance) with model files in S3 via Pod Identity, weekly retrain; Stage 4: registry on RDS, human approval |
| 14 Safe releases | [Stage 3](../chapter-14-deployment/README.md#stage-3--ship-it) · [Stage 4](../chapter-14-deployment/README.md#stage-4--harden-it) | metrics-api (Chapter 11's) | Argo Rollouts canary on :8014; Stage 4: Prometheus analysis, automatic abort |
| 15 Dashboards | [Stage 3](../chapter-15-dashboards/README.md#stage-3--ship-it) · [Stage 4](../chapter-15-dashboards/README.md#stage-4--harden-it) | none (ConfigMaps) | Control room + cost dashboards as code; Stage 4: control-room alerts, OpenCost |
| 16 LLM | [Phase 2](../chapter-16-llm/cloud/README.md) · [Phase 3](../chapter-16-llm/cloud/PRODUCTION.md) | llm-api | keys from AWS Secrets Manager (External Secrets) |
| 17 RAG | [Phase 2](../chapter-17-rag/cloud/README.md) · [Phase 3](../chapter-17-rag/cloud/PRODUCTION.md) | rag-api | index built per pod by an init container, model baked into the image |
| 18 Production LLM | [Phase 2](../chapter-18-prodllm/cloud/README.md) · [Phase 3](../chapter-18-prodllm/cloud/PRODUCTION.md) | prod-llm | everything above: ALB, HPA, PDB, secrets, metrics, cost/error alerts |

Each Phase 3 app gets its own port on the platform ALB (Step 4): Chapter **NN** answers at
`http://<platform-alb>:80NN` (10 → `:8010`, 14 → `:8014`, 18 → `:8018`).

Chapters 10–15 (four stages):

```bash
cd chapter-10-kubernetes          # or chapter-11 ... chapter-15 (each README lists its own targets)
make build ship test              # Stage 3
make harden                       # Stage 4 (see each README for its checks and drills)
make down                         # remove this chapter's app (keeps the cluster)
```

Chapters 16–18 (three phases, until they move over):

```bash
cd chapter-16-llm/cloud
bash deploy.sh build    # build the image, push to ECR
bash deploy.sh 2a && bash test.sh 2a    # Phase 2A: plain YAML
bash deploy.sh 2b && bash test.sh 2b    # Phase 2B: Helm
bash deploy.sh 3  && bash test.sh 3     # Phase 3: production
bash down.sh            # remove this chapter's app (keeps the cluster)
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
| `http://<alb>:8010` … `:8018` | Chapter 10 … 18's app (Chapters 10–12: `make ship`; 13–18: `deploy.sh 3`) | Chapters 10–12: your IP only; 13–18: anyone (set `ingress.allowedCidrs` to limit) |

**In the browser:** open the landing page and click.

**From the command line:**

```bash
bash chapter-10-kubernetes/scripts/urls.sh                       # every address, plus ready-made curl commands
ALB=$(terraform -chdir=chapter-10-kubernetes/terraform/eks-addons output -raw platform_alb_hostname)
curl -i http://$ALB/                                # landing page (HTTP 200)
curl -s http://$ALB:3000/api/health                 # Grafana
curl -s http://$ALB:8010/health                     # Chapter 10, after its Phase 3
terraform -chdir=chapter-10-kubernetes/terraform/eks-addons output -raw grafana_admin_password
kubectl get nodes                                   # the cluster's own API (not through the ALB)
bash chapter-10-kubernetes/scripts/status.sh                     # nodes, releases, apps, load balancers
```

**How it works.** Every Ingress with the annotation `alb.ingress.kubernetes.io/group.name: zero2ai`
is merged by the AWS Load Balancer Controller into the **same** ALB. The Helm chart does this by
default (`ingress.groupName: zero2ai`), and each chapter's `cloud/phase3-production/values.yaml` picks its port with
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

## If something breaks

- **`Cluster zero2ai-eks-dev not found`** → Run `platform-up.sh dev` first, or set the same `ENV`
  you built.
- **`No image recorded for 'fraud-api'`** → Run `bash deploy.sh build` in that chapter first.
- **`docker push` says `denied` / `no basic auth credentials`** → Your ECR login expired (12
  hours). `deploy.sh build` logs in again; just rerun it.
- **Pods `ImagePullBackOff` with `exec format error` in logs** → The image was built for ARM.
  Use `deploy.sh build`; it always builds `linux/amd64`.
- **Browser says "can't reach" right after `platform-up.sh`** → A new ALB needs 1–3 minutes
  before its DNS name works. Wait and reload; `nslookup <alb-hostname>` should return addresses.
- **Prometheus on `:9090` times out but Grafana works** → Your public IP changed since
  `platform-up.sh`. Rerun it (it updates `alb_admin_cidrs`), or use port-forward.
- **Ingress has no address after 5 minutes** → `kubectl -n zero2ai describe ingress <name>` and
  `kubectl -n kube-system logs deploy/aws-load-balancer-controller`. Usually a missing subnet tag
  or IAM permission; both come from Terraform, so re-run `platform-up.sh`.
- **`terraform destroy` hangs on the VPC or subnets** → A load balancer still exists. Run
  `platform-down.sh` (it deletes apps first), or delete `k8s-*` load balancers in the EC2 console.
- **`Error: Kubernetes cluster unreachable` in eks-addons** → Your AWS login expired or kubectl
  isn't configured. `aws sts get-caller-identity`, then re-run.

## Where to next

Start with [Chapter 10, Stage 3](README.md#stage-3--ship-it).
