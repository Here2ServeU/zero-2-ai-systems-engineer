# Chapter 14: The Test Kitchen (Progressive Delivery)

4 stages · the first two are free, on your laptop

> **Core idea:** Serve a few guests first.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** What must a new model do before it serves customers? *(Pass every gate, and beat the champion.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 14** in the book. Block **8 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.14.0`. Ships the fraud API from [Chapter 11](../chapter-11-monitoring), judged by its SLO, on the [Chapter 10](../chapter-10-kubernetes) platform.

## The story

You wouldn't serve a brand-new recipe to all 100 guests at once. You'd give it to a few tables,
watch their faces, and only then serve everyone. If they frown, only a few people had the bad
dish, and the old recipe is still on the stove.

Releasing software safely works the same way:

1. **Canary**: the new version serves a small share of customers first (10%, then 25%, 50%, 100%).
2. **Analysis**: at every step, check the numbers that matter (errors, speed) for the new
   version only, using the promise you already made (Chapter 11's SLO).
3. **Automatic rollback**: one bad reading and everyone goes back to the old version.
4. **Blue/green**: the other classic. Run the new version (green) next to the old one (blue), test
   green with no customers on it, switch everyone at once, and switch back in one move if needed.

Chapter 13 produced a better model. This chapter is how that better model (or any change) reaches
customers without betting the whole bank on it.

```text
              helm upgrade (new recipe)
                       │
                       ▼
   stable v1 ████████████████████ 100%      Prometheus, canary pods only, every 30 s:
   canary v2 ██ 25% ──▶ check ──┬── errors ≤ 1% and p95 ≤ 0.3 s → next step (50%, 75%, 100%)
                                ├── worse                        → ABORT: 100% back to v1
                                └── no data                      → PAUSE: a human decides
```

**Your station:** try new recipes on a few guests. It's block 8 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Give** the new version to 10%
2. **Check** the numbers
3. **Go on,** or go back

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** (the Chapter 10 platform) |
| 4. Harden it | **Needs an account that may cost money** |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

A new version of the fraud API goes out. It answers 1 in 5 customers with an error. Only the
10% of customers it was tried on ever see it; the kitchen notices at the first check and sends
everyone back to the old version. Nobody was paged.

```text
$ make bad
[ 10% canary] serving the new version to 10% of customers
  10% check 1: FAIL  errors 22.4% > 1.0%
[  0% canary] ROLLED BACK: everyone is on the stable version again
{"decision": "rolled_back", "failed_at": 10}
```

*(Shape of the output. Your request counts and percentages will differ from run to run.)*

```text
THE FRAUD-CHECK BANK                     blocks built: 8 of 12
  [07] [08] [09] [10] [11] [12] [13] .... built
  [14 Test kitchen]  <-- you are here (lit)
  [15 Control room] ..................... next
```

---

## New words

| Word | Plain words |
|---|---|
| **Canary** | The new version, given to a small share of customers first. |
| **Analysis** | An automatic check of the canary's numbers at each step. |
| **Abort / rollback** | Stop the release; customers go back to the stable version. |

<details>
<summary>More words, for later in this chapter</summary>

- **Progressive delivery**: releasing in small, checked steps instead of all at once.
- **Blue/green**: two full copies (old = blue, new = green); traffic switches between them at once.
- **Argo Rollouts**: a Kubernetes controller that runs canary and blue/green releases with analysis.
- **Rollout**: Argo's replacement for a Deployment that knows how to release in steps.
- **Feature flag**: an on/off switch in the code for one feature, flipped without a release.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** the whole release loop on your laptop: two versions, a router that splits customers, a
Prometheus, and a conductor that moves traffic step by step and stops on bad news. Free.

### SEE IT

```text
$ make good
[ 10% canary] serving the new version to 10% of customers
  10% check 1: PASS  46 requests, errors 0.0%, p95 0.012s
[ 25% canary] serving the new version to 25% of customers
  25% check 1: PASS  118 requests, errors 0.0%, p95 0.011s
[ 50% canary] serving the new version to 50% of customers
  50% check 1: PASS  231 requests, errors 0.0%, p95 0.013s
[100% canary] PROMOTED: the new version serves everyone
{"decision": "promoted", "steps": [10, 25, 50, 100]}
```

*(Shape of the output; your counts will differ.)*

### UNDERSTAND IT

| Piece | Job |
|---|---|
| `stage-1-local/docker-compose.yml` | stable v1 and canary v2 (Chapter 11's app), nginx router, Prometheus, a stream of customers |
| `app/kitchen/router.py` | writes the nginx config: `split_clients` sends N% of requests to the canary |
| `app/kitchen/prom.py` | asks Prometheus about `role="canary"` only: requests, errors, p95 |
| `app/kitchen/analysis.py` | pass / fail / **inconclusive** (too few requests: don't guess) |
| `app/kitchen/conductor.py` | the loop: set weight → wait → judge → next step, or roll back |

This is the loop Argo Rollouts runs for you in Stage 4, written out so you can read every decision.

### BUILD IT

**Do it by hand first.** These are the commands `make local` and `make good` run:

```bash
cd chapter-14-deployment
# 1. A router config that sends everyone to stable (0% canary).
(cd app && python3 -c "from kitchen import router; print(router.render(0), end='')") > stage-1-local/router/nginx.conf
# 2. Start both versions, the router, Prometheus and the customers.
docker compose -f stage-1-local/docker-compose.yml up -d --build
# 3. Who answers? The X-Kitchen header says. (All "stable" for now.)
curl -s -D - -o /dev/null -X POST localhost:8014/predict -H 'Content-Type: application/json' \
  -d '{"amount":42,"hour":14,"is_weekend":0,"amount_vs_avg":1,"is_large_txn":0,"is_late_night":0,"merch_txn_ct":12}' | grep -i x-kitchen
# 4. Move 10% to the canary by hand, and make nginx re-read its config.
(cd app && python3 -c "from kitchen import router; print(router.render(10), end='')") > stage-1-local/router/nginx.conf
docker compose -f stage-1-local/docker-compose.yml exec -T router nginx -s reload
# 5. Ask Prometheus the conductor's first question yourself (wait a minute first):
curl -s 'localhost:9014/api/v1/query' --data-urlencode \
  'query=sum(increase(http_requests_total{role="canary",route="/predict",status=~"5.."}[1m])) or vector(0)'
# 6. Now let the conductor do steps 4-5 for every step, and judge.
cd app && PROMETHEUS_URL=http://localhost:9014 ROUTER_CONF=../stage-1-local/router/nginx.conf \
  RELOAD_CMD="docker compose -f ../stage-1-local/docker-compose.yml exec -T router nginx -s reload" \
  python3 -m kitchen.conductor canary
```

Next time, `make local`, `make good`, `make bad`, `make slow` and `make bluegreen` do all of this for you.

**Guess first:** 1 in 5 answers from the new version will be an error. At which step will it stop?

**You do:**
1. `make bad` (v2 fails 20% of calls): at which step does it stop? How many customers saw it?
2. `make slow` (v2 takes 400 ms): which check fails now?
3. `make bluegreen GREEN_ERROR_RATE=0.2`: green passes its own test, gets 100%, then is switched
   back. Why did the test with no customers not catch it? (Hint: 1 request vs hundreds.)
4. `make split` after each run: who is serving now?

### CHECK IT

**Green result:** `make good` ends with `"decision": "promoted"` and `make bad` with
`"decision": "rolled_back", "failed_at": 10`.

### Stuck?

| You see | Fix |
|---|---|
| `INCONCLUSIVE only 0 requests` | Prometheus needs ~30 s of numbers after `make local`. Is `customers` running? `docker compose -f stage-1-local/docker-compose.yml ps` |
| `Can't see the numbers ... Rolled back to be safe` | Prometheus isn't on :9014. Start the stack with `make local`. |
| Port 8014/9014 in use | Change the left-hand port in `stage-1-local/docker-compose.yml` (and `PROMETHEUS_URL`). |

### REMEMBER IT

*Why does the conductor PAUSE, instead of promoting, when it has too little data?*

---

## Stage 2 — Make it cloud-ready

**Goal:** the same loop described as Kubernetes files: the shared chart for the pods' recipe, an
Argo **Rollout** for the steps, and an **AnalysisTemplate** with the same thresholds, all checked
without a cluster.

### SEE IT

```text
$ make check
23 passed ... TOTAL 92%
[OK] fraud-live renders with: stage-2-cloud-ready/values.yaml
[OK] fraud-live renders with: ... stage-4-harden/values.yaml
[OK] Stage 2/3 Rollout: chart recipe, role labels, a human promotes
[OK] Stage 4 Rollout: background analysis from the first step
[OK] Analysis thresholds match the laptop conductor (errors <= 1%, p95 <= 0.3 s)
[OK] docker-compose.yml is valid
Stage 2 checks: GREEN
```

### UNDERSTAND IT

- **The chart makes the recipe, the Rollout cooks.** `stage-2-cloud-ready/values.yaml` sets
  `replicaCount: 0`: the chart's Deployment is only the pod template. `stage-2-cloud-ready/rollout.yaml`
  points at it with `workloadRef` and runs 4 pods. `helm upgrade` changes the recipe; the Rollout
  notices and starts a canary. Why this design: [ADR 0001](docs/adr/0001-argo-rollouts-with-workloadref.md).
- **Pods wear a badge.** The Rollout labels pods `role=stable` or `role=canary`;
  `serviceMonitor.podTargetLabels: ["role"]` (new in shared chart 1.2.0) copies it onto every
  metric, so Prometheus can answer "how is the canary doing?"
- **One set of numbers.** `stage-2-cloud-ready/check_rollouts.py` fails `make check` if the
  AnalysisTemplate's thresholds ever differ from `app/kitchen/analysis.py`'s.
  ([ADR 0002](docs/adr/0002-analysis-thresholds-from-the-slo.md))

### BUILD IT

**Do it by hand first.** The main commands `make check` runs:

```bash
cd chapter-14-deployment
python3 -m venv .venv && .venv/bin/pip install -r app/requirements-dev.txt
(cd app && ../.venv/bin/ruff check . && ../.venv/bin/pytest)
helm template fraud-live ../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f stage-2-cloud-ready/values.yaml --set image.repository=example/metrics-api --set image.tag=check \
  | kubeconform -strict -summary -ignore-missing-schemas
.venv/bin/python stage-2-cloud-ready/check_rollouts.py \
  stage-2-cloud-ready/rollout.yaml stage-4-harden/rollout.yaml stage-4-harden/analysis-template.yaml
```

Next time, `make check` does all of this for you.

**You do:** change `max_error_ratio` in `app/kitchen/analysis.py` to `0.05` and run `make check`.
What stops you? Put it back.

### CHECK IT

**Green result:** `Stage 2 checks: GREEN`.

### REMEMBER IT

*`helm upgrade` says "deployed" after 5 seconds. Is the new version serving customers yet?*

---

## Stage 3 — Ship it

**Goal:** Argo Rollouts on EKS. A new version goes to 1 of 4 pods (25% of customers), then
**waits for you** at each step.

### BUILD IT (AWS, the main path)

The Chapter 10 platform must be up (`cd ../chapter-10-kubernetes && make platform-up`). Install
the kubectl plugin: [Argo Rollouts kubectl plugin](https://argo-rollouts.readthedocs.io/en/stable/installation/#kubectl-plugin-installation).
The fraud API image is Chapter 11's `metrics-api` (`make ship` builds it if it's missing).

**Do it by hand first.** These are the commands `make ship`, `make release` and `make promote` run:

```bash
aws eks update-kubeconfig --name zero2ai-eks-dev --region us-east-1
# 1. The controller: two copies, pinned chart version.
helm upgrade --install argo-rollouts argo-rollouts --repo https://argoproj.github.io/argo-helm \
  --version 2.43.12 -n argo-rollouts --create-namespace -f stage-3-ship/aws/rollouts-values.yaml --wait
# 2. The recipe (0 copies) and a door on the platform ALB, port 8014, your IP only.
IMAGE=$(cat ../.zero2ai/dev/metrics-api.image)          # written by Chapter 11's make build
CHART=../chapter-10-kubernetes/helm/zero2ai-app
helm upgrade --install fraud-live $CHART -n zero2ai \
  -f stage-2-cloud-ready/values.yaml -f stage-3-ship/aws/values.yaml \
  --set image.repository=${IMAGE%:*} --set image.tag=${IMAGE##*:} \
  --set "ingress.allowedCidrs[0]=$(curl -s https://checkip.amazonaws.com)/32" --set env.APP_VERSION=v1 --wait
# 3. The Rollout takes over the pods.
kubectl -n zero2ai apply -f stage-2-cloud-ready/rollout.yaml
kubectl argo rollouts -n zero2ai status fraud-live
# 4. A new version = a new recipe. Helm is done in seconds; the Rollout pauses at 25%.
helm upgrade fraud-live $CHART -n zero2ai --reuse-values --set env.APP_VERSION=v2 --wait
kubectl argo rollouts -n zero2ai get rollout fraud-live
# 5. You looked, it's fine: next step. (Twice more, then it finishes by itself.)
kubectl argo rollouts -n zero2ai promote fraud-live
```

Next time, `make ship`, `make traffic`, `make release VERSION=v2`, `make watch` and `make promote`
do all of this for you.

**You do:** `make release VERSION=v3 BROKEN=bad`, then look at the error rate in Grafana (Chapter
11's dashboard, or Prometheus: `sum by (role) (rate(http_requests_total{service="fraud-live",status=~"5.."}[1m]))`).
You're the analysis now: `make abort`. Then `make undo` to put the recipe back.

### BUILD IT (Azure or Google Cloud alternative)

Argo Rollouts is plain Kubernetes: same controller, same files. Only the registry and (in
Stage 4) the Prometheus address change:
[stage-3-ship/azure/README.md](stage-3-ship/azure/README.md) ·
[stage-3-ship/gcp/README.md](stage-3-ship/gcp/README.md).

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Release controller | Argo Rollouts | same | same |
| Traffic split | pod count behind the ALB | pod count, or exact % via NGINX/SMI | pod count, or exact % via Gateway API |
| Analysis numbers | in-cluster Prometheus | in-cluster or Azure Monitor managed Prometheus | Google Managed Prometheus |
| Managed alternative | CodeDeploy (ECS, Lambda) | Container Apps revisions | Cloud Deploy canary |

### CHECK IT

**Green result:** after `make release`, `make watch` shows `Paused` at step 1 with one canary pod;
`make promote` moves it on, and it ends `Healthy` with all pods on v2.

### Stuck?

| You see | Fix |
|---|---|
| `unknown command "argo"` | Install the kubectl plugin (link above). |
| Release never starts | The recipe didn't change. `helm get values fraud-live -n zero2ai`. |
| ALB address doesn't answer | First time takes 2–4 minutes; your IP may have changed (re-run `make ship`). |

### REMEMBER IT

*With 4 pods, what's the smallest share of customers a canary can get here? How would you get 1%?*

---

## Stage 4 — Harden it

**Goal:** no human at each step. Prometheus judges the canary the whole way, one bad reading
aborts, and the fleet stays safe while it happens.

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Reliable** | Background analysis from step 1 (errors ≤ 1%, p95 ≤ 0.3 s, canary pods only); `failureLimit: 1` → abort; no data 4× → pause | `stage-4-harden/analysis-template.yaml`, `rollout.yaml` |
| **Reliable** | `progressDeadlineAbort`: a canary whose pods never get ready is aborted after 10 minutes | `stage-4-harden/rollout.yaml` |
| **Highly available** | `maxUnavailable: 0`; PDB `minAvailable: 2`; pods spread across zones; controller runs 2 copies | `stage-4-harden/values.yaml`, `rollouts-values.yaml` |
| **Secure** | NetworkPolicy (ALB, namespace, Prometheus only); door limited to your IP; no Argo dashboard to expose | `stage-4-harden/values.yaml` |
| **Observable** | Every release = an AnalysisRun with each reading; controller metrics in Prometheus | `kubectl get analysisrun`, [runbook](docs/runbook.md) |
| **Cost-efficient** | Canary adds 1 pod (`maxSurge: 1`), not a second fleet | [cost](docs/cost.md) |

### BUILD IT

**Do it by hand first.** `make harden` runs (same terminal as Stage 3):

```bash
helm upgrade fraud-live $CHART -n zero2ai -f stage-2-cloud-ready/values.yaml -f stage-3-ship/aws/values.yaml \
  -f stage-4-harden/values.yaml --set image.repository=${IMAGE%:*} --set image.tag=${IMAGE##*:} \
  --set "ingress.allowedCidrs[0]=$(curl -s https://checkip.amazonaws.com)/32" \
  --set "networkPolicy.allowCidrs[0]=$(aws ec2 describe-vpcs --vpc-ids $(aws eks describe-cluster --name zero2ai-eks-dev --query cluster.resourcesVpcConfig.vpcId --output text) --query 'Vpcs[0].CidrBlock' --output text)" \
  --set env.APP_VERSION=v1 --wait
kubectl -n zero2ai apply -f stage-4-harden/analysis-template.yaml
kubectl -n zero2ai apply -f stage-4-harden/rollout.yaml
```

Next time, `make harden` does this for you. Then:

```bash
make traffic                            # customers for 10 minutes: analysis needs numbers
make release VERSION=v2                 # healthy: 25% → 50% → 75% → 100% with no human
make release VERSION=v3 BROKEN=bad      # 20% errors: Degraded (aborted) after the first readings
kubectl -n zero2ai get analysisrun      # the evidence: error-ratio Failed
make undo                               # recipe back to v2
```

**You do:** `make release VERSION=v4` **without** `make traffic` first (wait 10 minutes for the old
traffic to end). What happens, and why is that the right behaviour?

### CHECK IT

**Green result:** the healthy release reaches `Healthy` by itself, and the broken one ends
`Degraded` with an AnalysisRun whose `error-ratio` metric `Failed`, while customers stayed on v2.

### Clean up

```bash
make down
make down-controller
cd ../chapter-10-kubernetes && make platform-down
```

### Stuck?

| You see | Fix |
|---|---|
| Release pauses with `Inconclusive` | No traffic. `make traffic`, then `make promote` once you've seen healthy numbers. |
| AnalysisRun `Error`: `connection refused` | Prometheus address: `kubectl -n monitoring get svc kube-prometheus-stack-prometheus`. |
| Pods stuck `Pending` mid-release | The extra canary pod doesn't fit; the Cluster Autoscaler adds a node in 2–3 minutes. |

### REMEMBER IT

*Name the three outcomes of an analysis reading and what the Rollout does after each.*

---

## Break it, then fix it

Ship a bad version:

```bash
make bad
make split
```

**You should see** `ROLLED BACK`, and `"failed_at": 10`. Only the first 10% of guests saw it. `make split` shows that everyone
is back on the old version, and nobody had to wake up.

## Lab

**Your job:** make it yours.

1. **A feature flag.** Add `NEW_RULES_ENABLED` to Chapter 11's app: when off, `/predict` ignores a
   new rule. Ship it off, then turn it on for the canary only (`--set env.NEW_RULES_ENABLED=true`).
   What's the difference between a flag and a canary?
2. **Compare with stable.** Change the analysis to fail when the canary's error ratio is more than
   2× stable's. When is that better than a fixed 1%?
3. **Blue/green in the cloud.** Rewrite `stage-4-harden/rollout.yaml` with `strategy.blueGreen`
   (`activeService`, `previewService`, `prePromotionAnalysis`). What extra Service do you need?

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make bad` | `ROLLED BACK` with `"failed_at": 10` |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make release` | Rollout `Paused` at 25%, `make promote` moves it on |
| 4 | `make release VERSION=v3 BROKEN=bad` | Rollout `Degraded`, AnalysisRun `Failed` on `error-ratio` |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `INCONCLUSIVE only 0 requests` (laptop) | Prometheus needs ~30 s of numbers after `make local`; the `customers` container must be running. |
| `kubectl argo rollouts: unknown command` | Install the kubectl plugin (link in README Stage 3). |
| Stage 4 release pauses instead of finishing | No traffic: `make traffic`, then `make promote` once you've seen healthy numbers. |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Too few people tried the new version. Should the robot promote it?
2. What's the good part of starting with 10%?

<details><summary>Answers</summary>

1. No. It pauses. No news isn't good news.
2. If it's bad, 90% of customers never see it.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "I give a new recipe to a few tables first because..."

## What you just learned

- **Progressive delivery**: canary steps, blue/green switches, and why both keep the old version warm.
- **Automated analysis** with SLO numbers, and why "no data" must mean **pause**, not promote.
- **Argo Rollouts** with `workloadRef`: keep your Helm chart, add a release brain.
- Labelling pods by role and copying the label into metrics, so you can measure **only the canary**.

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) · [cost](docs/cost.md)

## Your win

**A bad release reaches a few people, then goes away by itself.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 15: The Control Room (Dashboards)](../chapter-15-dashboards/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
