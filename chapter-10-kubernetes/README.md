# Chapter 10: The Apartment Building (Kubernetes)

4 stages · the first two are free, on your laptop

> **Core idea:** Say how many you want. Kubernetes keeps the promise.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** Name three things the robot checks. *(Style, tests, leaked keys, and more.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 10** in the book. Block **4 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.10.0`. Runs its own copy of the app from [Chapter 09](../chapter-09-cicd) (in `app/`, so this chapter works on its own), and builds the **cloud platform** Chapters 11–18 run on ([PLATFORM.md](PLATFORM.md)).

## The story

In Chapter 08 each teller had a whole **house** (a server). Moving in a new teller took minutes,
and most of each house stood empty.

An **apartment building** fits many tellers in a few buildings. A **building manager** keeps a
promise you write down, like *"always keep 2 tellers on duty"*. If one gets sick, the manager
replaces them. If the line gets long, the manager calls in more. That manager is **Kubernetes**.

You describe what you want in short files:

- a **Deployment**: *how many copies*, and how to check each one is alive and ready;
- a **Service**: *one front desk* that sends each visitor to a healthy copy.

Then **Helm** packs those files into a reusable **chart** with settings (**values**) for each stage.

```text
                    Service (front desk)  ──▶  only Ready copies get visitors
                          │
     ┌────────────────────┼────────────────────┐
  [pod 1]  zone a      [pod 2]  zone b      [pod 3]  zone a     ← Deployment keeps N running
     ▲ startup / readiness (/ready) / liveness (/health) checks on every copy
```

**Your station:** run many copies. It's block 4 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Ask** for 2 copies
2. **Delete** one, and watch it come back
3. **Scale** up, then back down

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** · Easier with a helper the first time |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** (~$0.16/hour* while the platform exists) |
| 4. Harden it | **Needs an account that may cost money** |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

Many copies of your fraud API, spread across data centers, scaling with traffic, healing
themselves, and refusing to run any image your robot inspector didn't sign:

```text
$ make test4
==> Through the platform load balancer: http://k8s-zero2ai-xxxx.us-east-1.elb.amazonaws.com:8010
GET .../health   {"status":"healthy", ...}
POST .../predict {"label":"LEGIT","confidence":0.8, ...}
==> Safety nets
horizontalpodautoscaler.autoscaling/fraud-api   Deployment/fraud-api   cpu: 4%/70%   2   6   2
poddisruptionbudget.policy/fraud-api            1               N/A     1
networkpolicy.networking.k8s.io/fraud-api       app.kubernetes.io/instance=fraud-api,...
==> Signature policy: an unsigned image must be refused
[OK] Unsigned image refused (as it should be)
[OK] Stage 4 checks passed
```

```text
THE FRAUD-CHECK BANK                     blocks built: 4 of 12
  [07 Blueprint office] [08 Neighborhood + front door] [09 Robot inspector] ... built
  [10 Apartment building]  <-- you are here (lit)
  [11 Health monitor] ................... next
```

---

## New words

| Word | Plain words |
|---|---|
| **Kubernetes (k8s)** | The building manager that runs many copies and replaces sick ones. |
| **Pod** | One running copy. **Replica**: one of the copies you asked for. |
| **Deployment** | "always keep N copies running". **Service**: the front desk. |

<details>
<summary>More words, for later in this chapter</summary>

- **Cluster / node**: the whole building / one machine in it.
- **Probes**: startup ("finished starting?"), readiness ("ready for visitors?"), liveness ("still alive?").
- **kind**: Kubernetes in Docker, a free practice cluster on your laptop.
- **Helm / chart / values / release**: package manager / package / settings / one installed copy.
- **EKS / AKS / GKE**: managed Kubernetes on AWS / Azure / Google Cloud.
- **HPA, PDB, NetworkPolicy, topology spread**: autoscaler, disruption budget, pod firewall, "spread across zones".
- **Admission policy (Kyverno)**: a guard at the building door that checks every new pod.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** two self-healing copies of Chapter 09's app on your laptop. Free.

### SEE IT

```text
$ make local-test
==> GET /health   {"status":"healthy",...}
==> GET /ready    {"model_version":"v1.0.0","status":"ready"}
==> POST /predict {"label":"LEGIT",...}
[OK] All checks passed.
```

### UNDERSTAND IT

Open `stage-1-local/deployment.yaml`:

| Line | Meaning |
|---|---|
| `replicas: 2` | Always keep 2 copies (pods) running |
| `image: zero2ai-fraud-api:ch10-local` | Chapter 09's app, built on your laptop |
| `imagePullPolicy: IfNotPresent` | Use the local image; never try to download it |
| `startupProbe` on `/health` | Give the model up to 2 minutes to train before judging the copy |
| `readinessProbe` on `/ready` | The Service only sends visitors to copies that answer this |
| `livenessProbe` on `/health` | A copy that stops answering is replaced |
| `runAsNonRoot`, `drop: ["ALL"]` | The copy runs as user 10001 with no extra Linux powers |

`stage-1-local/service.yaml` is the front desk: port 80 in, port 8000 on a Ready copy.

### BUILD IT

**1. A practice cluster.** Pick one:

- **kind** (recommended: three nodes in two pretend zones): install it
  (`brew install kind`, or see kind.sigs.k8s.io), then `make cluster`.
- **Docker Desktop**: Settings → Kubernetes → Enable Kubernetes (cluster type **kubeadm**).

```bash
cd chapter-10-kubernetes
make tools
kubectl get nodes          # every node: Ready
```

**2. Deploy. Do it by hand first.** These are the main commands `make local`
(`scripts/local-up.sh`) and `make local-test` run:

```bash
docker build -t zero2ai-fraud-api:ch10-local app                        # this chapter's app
kind load docker-image zero2ai-fraud-api:ch10-local --name zero2ai       # copy it into the cluster (kind)
kubectl apply -f stage-1-local/deployment.yaml -f stage-1-local/service.yaml
kubectl rollout status deployment/zero2ai-fraud-api --timeout=180s       # wait for 2 Ready copies
kubectl port-forward service/zero2ai-fraud-svc 8080:80 &                 # a tunnel to the Service
curl -s localhost:8080/ready; kill %1
```

On Docker Desktop the image is already visible to the cluster, so skip `kind load` (the script
works out which you have). Next time, `make local` and `make local-test` do all of this for you.

**Guess first:** we delete one of two copies. How many will be Ready in a minute?

**We do: the self-healing trick.**

```bash
make heal
```

It deletes a copy on purpose, shows the replacement appearing, and waits until 2 are Ready again.

**You do: scale.** `kubectl scale deployment zero2ai-fraud-api --replicas=5`, watch
`kubectl get pods -o wide` (which nodes did they land on?), then scale back to 2.

### CHECK IT

**Green result:** `[OK] All checks passed.` Then `make local-down`.

### Stuck?

| You see | Fix |
|---|---|
| `ErrImagePull` / `ImagePullBackOff` | The cluster can't see your laptop's image. `make local` loads it into kind/minikube; check `kubectl config current-context` isn't an EKS cluster. |
| Pods `0/1 READY` for a while | The model trains at start-up; `/ready` answers after 10–20 s. Longer: `kubectl logs deploy/zero2ai-fraud-api`. |
| `make: *** No rule to make target 'local-up'` (or `local`, `local-test` …) | You're in the wrong folder. Run `cd chapter-10-kubernetes`, then try again; `make help` lists this chapter's commands. Still failing? Your copy is older than the `local-up` shortcut: run `git pull`, or use `make local`, which does the same thing. On Windows, run `make` from WSL (Ubuntu) or Git Bash, not PowerShell or Command Prompt. |

### REMEMBER IT

*Which probe decides whether a copy gets visitors, and which decides whether it gets replaced?*

---

## Stage 2 — Make it cloud-ready

**Goal:** the same app as a **Helm release** of the shared chart, checked for every stage, and
installed on your laptop exactly the way it will be installed in the cloud.

### SEE IT

```text
$ make check
==> Linting chart ... 1 chart(s) linted, 0 chart(s) failed
Summary: 6 resources found ... Valid: 6, Invalid: 0
[OK] rendered: stage-2-cloud-ready/values.yaml
[OK] rendered: stage-2-cloud-ready/values.yaml stage-3-ship/aws/values.yaml
[OK] rendered: ... stage-4-harden/values.yaml
[OK] Stage 4 deployment: /ready readiness, user 10001, zone spread
Stage 2 checks: GREEN
```

### UNDERSTAND IT

`helm/zero2ai-app/` is **one chart for every chapter** ([ADR 0002](docs/adr/0002-one-shared-helm-chart.md)).
Each stage adds one values file on top of the last:

```text
helm/zero2ai-app/values.yaml        chart defaults: secure (non-root, read-only disk, no extra powers)
  + stage-2-cloud-ready/values.yaml   this app: port 8000, /ready, user 10001, requests/limits
  + stage-3-ship/aws/values.yaml      cloud: a door on the platform load balancer, port 8010
  + stage-4-harden/values.yaml        production: HPA, PDB, zone spread, NetworkPolicy
  + stage-4-harden/values-prod.yaml   prod only: 3–10 copies, minAvailable 2
```

Helm merges them in order; later files win. `make check` renders every combination offline and
validates the result against the Kubernetes schema (`kubeconform`).

### BUILD IT

Install `helm` (`brew install helm`) and, optionally, `kubeconform`.

**Do it by hand first.** The main commands `make check` and `make local-helm` run:

```bash
CHART=helm/zero2ai-app
helm lint $CHART -f stage-2-cloud-ready/values.yaml --set image.repository=example/fraud-api --set image.tag=check
helm template fraud-api $CHART -f stage-2-cloud-ready/values.yaml \
  --set image.repository=example/fraud-api --set image.tag=check \
  | kubeconform -strict -summary -ignore-missing-schemas          # every object matches Kubernetes' schema
helm upgrade --install fraud-api $CHART -f stage-2-cloud-ready/values.yaml \
  -f stage-2-cloud-ready/values-local.yaml --wait                 # the SAME chart, on your laptop
helm test fraud-api --logs
helm history fraud-api                                            # revision 1
```

Next time, `make check` and `make local-helm` do all of this for you (`make check` renders every
stage's values, not just Stage 2's).

**We do: roll back.** Change `replicaCount: 2` to `3` in `stage-2-cloud-ready/values.yaml`,
`make local-helm` again (revision 2), then `helm rollback fraud-api 1` and watch it return to 2
copies. Put the file back.

**You do: zone spread on your laptop.** With the kind cluster from `make cluster`, run
`helm upgrade fraud-api helm/zero2ai-app -f stage-2-cloud-ready/values.yaml -f stage-2-cloud-ready/values-local.yaml --set topologySpread.enabled=true --set replicaCount=4`
and `kubectl get pods -o wide`. Two copies land in `zone-a`, two in `zone-b`.

### CHECK IT

**Green result:** `Stage 2 checks: GREEN`, and `helm test fraud-api` shows `Phase: Succeeded`.
Then `make local-helm-down`.

### Stuck?

| You see | Fix |
|---|---|
| `image.repository is required` | You ran `helm template` without `--set image.repository=...`; `make check` sets a dummy one. |
| `helm test` pod fails | `kubectl logs fraud-api-test`; usually the app isn't Ready yet: run it again. |

### REMEMBER IT

*Why does each stage add a values file instead of copying and editing the previous one?*

---

## Stage 3 — Ship it

**Goal:** the same chart and values on a real cloud cluster, reachable from your browser.

### UNDERSTAND IT

```text
 your laptop ── make platform-up ──▶ Terraform: VPC, EKS, ECR, IAM (terraform/eks)
                                      Helm: LB controller, metrics, autoscaler, Prometheus (terraform/eks-addons)
             ── make build ────────▶ docker build app/ (linux/amd64) → ECR
             ── make ship ─────────▶ helm upgrade --install fraud-api  (Stage 2 + Stage 3 values)
                                      ingress joins the platform ALB on :8010, your IP only
```

The platform is **shared** by Chapters 10–18: build it once per session, destroy it after.
[PLATFORM.md](PLATFORM.md) explains every piece and every address.

### BUILD IT (AWS, the main path)

You need Chapter 07's AWS login (`export AWS_PROFILE=zero2ai-tf`) plus `kubectl`, `helm`, and
`terraform` (`bash scripts/check-tools.sh` checks them all).

**Do it by hand first.** These are the main commands the four targets run (`make platform-up`
is `scripts/platform-up.sh`; the others are `stage-3-ship/aws/cloud.sh`):

```bash
# make platform-up: the state bucket, then two Terraform stacks (~20 minutes*; read each plan)
terraform -chdir=terraform/backend init && terraform -chdir=terraform/backend apply
BUCKET=$(terraform -chdir=terraform/backend output -raw state_bucket)
for stack in eks eks-addons; do
  terraform -chdir=terraform/$stack init -reconfigure -backend-config=environments/dev.tfbackend -backend-config="bucket=$BUCKET"
  terraform -chdir=terraform/$stack apply -var-file=environments/dev.tfvars
done
aws eks update-kubeconfig --name zero2ai-eks-dev --region us-east-1
# make build: an x86 image (the nodes are x86, even if your laptop isn't), pushed to ECR
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
IMAGE=$ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/fraud-api:$(git rev-parse --short HEAD)
aws ecr get-login-password | docker login --username AWS --password-stdin "${IMAGE%%/*}"
docker build --platform linux/amd64 -t "$IMAGE" app && docker push "$IMAGE"
# make ship: the chart, a door on the platform ALB (:8010) for your IP only; --atomic undoes a failure
helm upgrade --install fraud-api helm/zero2ai-app -n zero2ai --create-namespace \
  -f stage-2-cloud-ready/values.yaml -f stage-3-ship/aws/values.yaml \
  --set image.repository="${IMAGE%:*}" --set image.tag="${IMAGE##*:}" \
  --set "ingress.allowedCidrs[0]=$(curl -s https://checkip.amazonaws.com)/32" --wait --atomic
# make test: inside the cluster, then through the load balancer
helm test fraud-api -n zero2ai --logs
curl -s "http://$(kubectl -n zero2ai get ingress fraud-api -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'):8010/health"
```

Next time, `make platform-up`, `make build`, `make ship` and `make test` do all of this for you
(with checks and waits around each step).

**You should see** `[OK] Stage 3 checks passed: http://k8s-zero2ai-....elb.amazonaws.com:8010/health`.
Open that address in your browser. `make urls` lists every platform address (Grafana too).

**Look around (we do it together):**

```bash
kubectl -n zero2ai get pods -o wide
kubectl get nodes -L topology.kubernetes.io/zone
helm history fraud-api -n zero2ai
```

**You do:** watch a node disappear. `kubectl drain <node> --ignore-daemonsets
--delete-emptydir-data`, watch `kubectl -n zero2ai get pods -w` (copies move), then
`kubectl uncordon <node>`. Did `make test` keep passing? (Without a PDB, it may not. That's Stage 4.)

### BUILD IT (Azure alternative)

`stage-3-ship/azure/` builds an **AKS** cluster (Azure CNI overlay with network policy, Workload
Identity on) and an **Azure Container Registry** the nodes may pull from.

```bash
az login
make ship CLOUD=azure       # terraform apply → az aks get-credentials → build/push to ACR → helm → tests
make down CLOUD=azure       # helm uninstall + terraform destroy
```

### BUILD IT (Google Cloud alternative)

`stage-3-ship/gcp/` builds a regional **GKE Autopilot** cluster and an **Artifact Registry**.

```bash
gcloud auth login && gcloud auth application-default login
gcloud services enable container.googleapis.com artifactregistry.googleapis.com
make ship CLOUD=gcp
make down CLOUD=gcp
```

### Swap table

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Managed Kubernetes | EKS + managed node group (Spot in dev) | AKS + system node pool | GKE Autopilot (no nodes to manage) |
| Image registry | ECR, per environment | ACR (Basic) | Artifact Registry |
| Nodes may pull images | Node role: ECR read-only | `AcrPull` on the kubelet identity | `artifactregistry.reader` on the node account |
| Pod gets cloud permissions | EKS Pod Identity | Workload Identity | Workload Identity Federation for GKE |
| Public entrance | AWS LB Controller → shared ALB, port per chapter | `Service type: LoadBalancer` or App Gateway for Containers | GKE Gateway / Ingress → Google LB |
| Pod firewall | NetworkPolicy (VPC CNI) | Azure network policy | Dataplane V2 (always on) |

### CHECK IT

**Green result:** `make test` passes, and `/health` opens in your browser on port 8010.

### Stuck?

| You see | Fix |
|---|---|
| `Cluster zero2ai-eks-dev not found` | `make platform-up` first, with the same `ENV`. |
| `No image recorded for 'fraud-api'` | `make build` first. |
| `VpcLimitExceeded: The maximum number of VPCs has been reached` | Old VPCs (Chapter 08, earlier platforms) use up the region's 5. Delete the leftovers with `scripts/delete-vpc.sh`: [Clean up a leftover VPC](PLATFORM.md#clean-up-a-leftover-vpc). |

### REMEMBER IT

*What does the platform load balancer do with port 8010, and who is allowed to use it?*

---

## Stage 4 — Harden it

**Goal:** the version a bank would run: survives busy hours, node upgrades and a lost data
center, and runs only images your robot inspector signed.

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Reliable** | HPA: 2–6 copies at 70% CPU (3–10 in prod); more CPU/memory per copy | `stage-4-harden/values.yaml` |
| **Highly available** | PDB keeps ≥1 copy (≥2 in prod) during node upgrades; copies spread across zones and nodes | same |
| **Secure: network** | NetworkPolicy: only the load balancer (VPC range) and this namespace may connect | same + `make harden` sets the VPC range |
| **Secure: supply chain** | Kyverno refuses any `fraud-api` image not signed by `ch09-release-aws.yml` on `main`, and pins pods to the verified digest | `stage-4-harden/policies/`, [ADR 0004](docs/adr/0004-verify-signatures-at-admission.md) |
| **Safe change** | `--atomic`: a failed upgrade rolls itself back; every change is a Helm revision | `cloud.sh` |
| **Cost-efficient** | Spot nodes in dev, autoscaling down when quiet, one shared ALB, platform destroyed after each session | `terraform/eks/environments/`, PLATFORM.md |

### BUILD IT

**1. Use the image your robot signed.** From Chapter 09's last release run summary (or
**ECR → zero2ai/fraud-api**), copy the image:

```bash
export SIGNED_IMAGE=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai/fraud-api:sha-YOUR_COMMIT
make harden
```

`123456789012` and `sha-YOUR_COMMIT` stand for your own account and tag.

**2. Make signatures mandatory:**

```bash
make harden-policy      # installs Kyverno 3.9.2 and the policy for YOUR repository
make test4
```

By hand, `make harden` is Stage 3's `helm upgrade` with `-f stage-4-harden/values.yaml` added, your
signed image, and `--set "networkPolicy.allowCidrs[0]=<the VPC range>"`. `make harden-policy` is:

```bash
helm upgrade --install kyverno kyverno --repo https://kyverno.github.io/kyverno/ --version 3.9.2 \
  -n kyverno --create-namespace -f stage-4-harden/kyverno-values.yaml --wait
sed "s#__GITHUB_REPOSITORY__#<you>/<repo>#g" stage-4-harden/policies/require-signed-images.yaml | kubectl apply -f -
kubectl wait --for=condition=Ready clusterpolicy/require-signed-fraud-api --timeout=2m
```

**You should see** the safety nets listed, copies on nodes in different zones, and
`[OK] Unsigned image refused (as it should be)`: the image `make build` pushed by hand is turned
away at the door.

**We do: watch autoscaling.** In one terminal `kubectl -n zero2ai get hpa fraud-api -w`. In another:

```bash
kubectl -n zero2ai run load --rm -it --image=curlimages/curl:8.11.1 --restart=Never -- \
  sh -c 'while true; do curl -s -o /dev/null -X POST http://fraud-api/predict -H "Content-Type: application/json" \
  -d "{\"amount\":950,\"hour\":3,\"is_weekend\":0,\"amount_vs_avg\":2.8,\"is_large_txn\":1,\"is_late_night\":1,\"merch_txn_ct\":4}"; done'
```

CPU climbs past 70% and `REPLICAS` grows. Ctrl+C; about 5 minutes later it shrinks again.

> The load pod is in the `zero2ai` namespace, so the NetworkPolicy lets it in. Try the same from
> `-n default`: it times out. That's the pod firewall working.

**You do: drain a node again.** Same as Stage 3. With the PDB, at least one copy always keeps
serving, and `make test4` passes throughout.

**Azure and Google Cloud hardening:**

| Stage 4 idea | Azure (AKS) | Google Cloud (GKE) |
|---|---|---|
| Zones | `zones = ["1","2","3"]` | Regional cluster (already) |
| API access | `api_allowed_cidrs` → authorized IP ranges | `api_allowed_cidrs` → master authorized networks |
| SLA | `sku_tier = "Standard"` | Regional Autopilot has an SLA |
| Signed images only | Kyverno (same policy, ACR reference) or Azure Policy + Ratify | Kyverno or **Binary Authorization** |

### CHECK IT

**Green result:** `make test4` ends with `Stage 4 checks passed`.

### Clean up (always)

```bash
make down              # removes the app and Kyverno
make platform-down     # destroys the cluster, nodes, load balancer and network
```

### Stuck?

| You see | Fix |
|---|---|
| `... denied the request: ... image signature` | The policy works. Use `SIGNED_IMAGE` from Chapter 09's release; see the [runbook](docs/runbook.md). |
| HPA shows `<unknown>/70%` | metrics-server needs a minute after pods start (`kubectl top pods -n zero2ai`). |
| `make platform-down` ends with `DependencyViolation` on the VPC | A load balancer was still shutting down. Run `make platform-down` again. Still there? Delete it with `scripts/delete-vpc.sh`: [Clean up a leftover VPC](PLATFORM.md#clean-up-a-leftover-vpc). |

### REMEMBER IT

*Name the four Stage 4 safety nets that let a node upgrade happen in the middle of the day
without customers noticing.*

---

## Break it, then fix it

Take away a safety net. In `stage-4-harden/values.yaml`, under `topologySpread:`, change `enabled: true` to
`enabled: false`. Then run:

```bash
make check
```

**You should see** `[ERROR] Stage 4 deployment is missing a safety net`. Without that line, every copy could land in one
building. Put `true` back, and run it until it says `GREEN`.

## Lab

**Your job:** make it yours.

1. **Break the readiness probe.** Set `probes.readinessPath: /nope` in a copy of the Stage 2
   values and `make local-helm`. What does `kubectl get pods` show? Why does Helm's `--wait` time out?
2. **Resource limits.** Lower `resources.limits.memory` to `128Mi`. What happens, and what does
   `kubectl describe pod` call it? (`OOMKilled`.)
3. **Explain to a friend** why `make harden-policy` refuses the image from `make build` but
   accepts the one from Chapter 09's release, even though they're built from the same code.

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make local-test` | `[OK] All checks passed.` |
| 2 | `make check` | four `[OK] rendered` lines and `Stage 2 checks: GREEN` |
| 3 | `make test` | `[OK] Stage 3 checks passed: http://...:8010/health` |
| 4 | `make test4` | `Unsigned image refused (as it should be)` and `Stage 4 checks passed` |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `ImagePullBackOff` on your laptop | `make local` again: it loads the image into kind/minikube. |
| `Cluster zero2ai-eks-dev not found` | `make platform-up` first (and keep the same `ENV`). |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Which check decides if a copy gets visitors?
2. Why add a small values file for each stage, instead of copying the big one?

<details><summary>Answers</summary>

1. Readiness. Liveness decides if it gets replaced.
2. You see only what changed, and one fix reaches every stage.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "Kubernetes is like a building manager because..."

## What you just learned

- **Deployments**, **Services**, and the three **probes**; self-healing and scaling.
- **Helm**: one chart, layered values per stage, `helm test`, `helm rollback`, `--atomic`.
- A shared **EKS platform** built with Terraform, and the same chart on **AKS** and **GKE**.
- Production safety nets: **HPA**, **PDB**, **topology spread**, **NetworkPolicy**, and
  **signature verification at admission**.

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) ·
[cost](docs/cost.md) · [platform guide](PLATFORM.md)

## Your win

**Your app heals itself.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 11: The Health Monitor (Observability)](../chapter-11-monitoring/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
