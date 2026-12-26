# Chapter 11: The Health Monitor (Observability)

4 stages · the first two are free, on your laptop

> **Core idea:** Make a promise you can measure.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** Which check decides if a copy gets visitors? *(Readiness.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 11** in the book. Block **5 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.11.0`. Adds vital signs to the fraud API from [Chapter 09](../chapter-09-cicd) and runs on the [Chapter 10](../chapter-10-kubernetes) platform.

## The story

Kubernetes (Chapter 10) restarts a teller who **stops answering**. But a teller can answer
*slowly*, or *wrongly*, and Kubernetes won't notice. Your customers will.

A hospital monitor shows a few **vital signs** (pulse, blood pressure) and beeps when one leaves
a safe range. A service has four vital signs, called the **golden signals**:

| Signal | Question | Metric in this chapter |
|---|---|---|
| Traffic | How many customers? | `http_requests_total` |
| Errors | How many got an error? | `http_requests_total{status=~"5.."}` |
| Latency | How long did they wait? | `http_request_duration_seconds` |
| Saturation | How full is the teller? | CPU and memory from Kubernetes |

Then you make a **promise** you can measure: *"99.5% of fraud checks succeed, and 99.5% answer in
under 300 ms."* That's an **SLO**. The 0.5% you're allowed to miss is your **error budget**. The
alarm doesn't fire on "CPU is high"; it fires when you're **burning the budget too fast**.

```text
 fraud-api ──/metrics──▶ Prometheus ──rules──▶ SLIs (error %, slow %) ──▶ burn-rate alerts ──▶ Alertmanager
     │                        └──────────────▶ Grafana dashboard
     └──traces (OTLP)──▶ Jaeger (one request, step by step)
```

**Your station:** listen to its pulse. It's block 5 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Watch** four vital signs
2. **Promise** a number: 99.5% succeed
3. **Break** it, and wait for the alarm

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** (the Chapter 10 platform) |
| 4. Harden it | **Needs an account that may cost money** |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

You break the app on purpose. Within three minutes an alarm, written as a promise to your
customers, starts firing, with a link to the page that says what to do:

```text
$ make drill
==> Drill: making 20% of /predict calls fail (CHAOS_ERROR_RATE=0.2)
$ make alerts-cloud
  firing   FraudApiErrorBudgetFastBurn
$ make undrill
[OK] Rolled back. The alert resolves once the 5-minute window is clean again.
```

And a dashboard that shows the four golden signals against the promise:

```text
 Copies up: 2 | Requests/s: 4.1 | Errors (5m): 0.0% | Error budget left: 100%
 [Traffic by status]   [Error ratio vs. SLO ----- 7.2% page line]
 [Latency p50/p95/p99 ----- 300 ms line]   [Share slower than 300 ms]
```

```text
THE FRAUD-CHECK BANK                     blocks built: 5 of 12
  [07] [08] [09] [10] ................... built
  [11 Health monitor]  <-- you are here (lit)
  [12 Night guard] ...................... next
```

---

## New words

| Word | Plain words |
|---|---|
| **Metric / counter / histogram** | A number over time / one that only goes up / one that sorts values into buckets (for latency). |
| **SLI / SLO / error budget** | The measurement / the promise / what you may miss. |
| **Burn rate** | How fast the budget is being used (1× = exactly on budget for the month). |

<details>
<summary>More words, for later in this chapter</summary>

- **Observability**: being able to tell what's happening inside from what it reports outside.
- **Prometheus / PromQL / scrape**: the metrics database / its query language / reading `/metrics`.
- **Grafana**: draws charts and dashboards from Prometheus.
- **Trace / span**: the story of one request / one step in it. **OpenTelemetry (OTel)** is the standard.
- **ServiceMonitor / PrometheusRule**: Kubernetes objects that tell Prometheus what to scrape / which rules to run.
- **Cardinality**: how many different label combinations a metric has. Too many crashes Prometheus.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** the fraud API reporting its vital signs, a monitor collecting them, a dashboard, a
trace viewer, and an alarm you can make fire. Free.

### SEE IT

```text
$ make local
PASS: /health answered
PASS: /predict answered
  Metrics:     http://localhost:8000/metrics
  Prometheus:  http://localhost:9090
  Grafana:     http://localhost:3000   (Dashboards > Zero2AI > Fraud API: golden signals & SLO)
  Jaeger:      http://localhost:16686
```

### UNDERSTAND IT

What changed in the app (`app/`, Chapter 09's app plus three files):

| File | What it adds |
|---|---|
| `fraud_api/metrics.py` | The counters and histogram; `/metrics` adds up every gunicorn worker (multiprocess mode, [ADR 0003](docs/adr/0003-multiprocess-metrics-and-label-cardinality.md)) |
| `fraud_api/api.py` | Every request is counted by route **template** and status, and timed; predictions counted by label |
| `fraud_api/tracing.py` | OpenTelemetry traces, only when `OTEL_EXPORTER_OTLP_ENDPOINT` is set |
| `gunicorn.conf.py` | Clears and cleans up the multiprocess metric files |

`stage-1-local/docker-compose.yml` runs five containers: the app, Prometheus (scraping every 5 s
and running the SLO rules), Grafana (dashboard provisioned from a file), Jaeger, and a `traffic`
container that sends two requests every half second.

### BUILD IT

**Do it by hand first.** These are the commands `make local` runs:

```bash
cd chapter-11-monitoring
python3 stage-2-cloud-ready/render_rules.py > stage-1-local/rules.generated.yaml   # SLO rules for the laptop Prometheus
docker compose -f stage-1-local/docker-compose.yml up -d --build                  # app, Prometheus, Grafana, Jaeger, traffic
WAIT_SECONDS=120 bash ../chapter-07-terraform/tests/smoke.sh http://localhost:8000
curl -s localhost:8000/metrics | grep '^http_requests_total'                      # the app's own numbers
```

Next time, `make local` does this for you (`make tools` checks your tools first).

**You should see** lines like
`http_requests_total{method="POST",route="/predict",status="200"} 412.0`.

**We do: read the dashboard.** Open Grafana → *Dashboards → Zero2AI → Fraud API: golden signals &
SLO*. Find the red line on *Error ratio vs. SLO* (7.2%: the page threshold) and on *Latency*
(300 ms: the promise).

**We do: follow one request.** Open Jaeger → Service **fraud-api** → *Find Traces*. Click one:
`POST /predict` with two child steps, `validate` and `model.predict`, each with its own time.

**Guess first:** 1 in 5 calls will fail. How long until the alarm fires?

**You do: break it, watch it, fix it.**

By hand, a drill is just the same app restarted with a practice knob turned up:
`CHAOS_ERROR_RATE=0.2 docker compose -f stage-1-local/docker-compose.yml up -d metrics-api`
(`make fix` sets it back to 0). The alerts are in Prometheus at http://localhost:9090/alerts.

```bash
make break        # 20% of /predict calls now fail
make alerts       # after ~1 minute: pending; after ~3: firing FraudApiErrorBudgetFastBurn
make fix
make slow         # now every call takes 400 ms → FraudApiLatencyBudgetFastBurn
make fix
```

### CHECK IT

**Green result:** `make alerts` shows `firing   FraudApiErrorBudgetFastBurn` during `make break`,
and nothing after `make fix` (give it 5 minutes).

### Stuck?

| You see | Fix |
|---|---|
| Grafana says *No data* | Prometheus → **Status → Targets** must show `metrics-api` UP. Wait 30 s. |
| Port 3000 / 9090 already in use | Another chapter's stack is running: `docker ps`, then stop it (`make local-down` there). |

### REMEMBER IT

*Why does the alarm fire on "errors are using up the budget fast" rather than on "CPU above 80%"?*

---

## Stage 2 — Make it cloud-ready

**Goal:** prove the alarms are right **before** they reach a cluster, and package everything for
the shared chart.

### SEE IT

```text
$ make check
30 passed ...  TOTAL 98%
No known vulnerabilities found
  SUCCESS: 12 rules found
Unit Testing:  stage-2-cloud-ready/tests/slo-rules.test.yaml
  SUCCESS
[OK] chart renders with: stage-2-cloud-ready/values.yaml ...
[OK] docker-compose.yml is valid
Stage 2 checks: GREEN
```

### UNDERSTAND IT

**One source of truth for the rules.** `stage-2-cloud-ready/slo-rules.yaml` is Helm values for
the shared chart (`prometheusRule.groups`). `render_rules.py` turns it into the laptop rule file
(and a Google Managed Prometheus `Rules` resource), so the laptop, the tests and the cloud all run
the same rules.

**Alarms have unit tests.** `stage-2-cloud-ready/tests/slo-rules.test.yaml` feeds made-up traffic
into the rules with `promtool`:

| Scenario | Expected |
|---|---|
| Healthy hour | nothing fires |
| ~9% errors | fast-burn **page** at 10 minutes |
| 10% of calls slower than 300 ms | latency **page**, no error page |
| 4% errors for an hour | slow-burn **ticket**, no page |
| No copies at all | `FraudApiDown` |

Read [ADR 0002](docs/adr/0002-slo-and-burn-rate-alerts.md) for the burn-rate numbers.

**Cloud-ready values.** `stage-2-cloud-ready/values.yaml` adds a **ServiceMonitor** (Prometheus
finds the app by itself) on the main port, and the release is named `metrics-api`, so the
Prometheus job label is `metrics-api`, the same as on your laptop.

### BUILD IT

Install `promtool` (it comes with Prometheus: `brew install prometheus`) and `helm`.

**Do it by hand first.** The main commands `make check` runs:

```bash
python3 -m venv .venv && .venv/bin/pip install -r app/requirements-dev.txt pyyaml
(cd app && ../.venv/bin/ruff check . && ../.venv/bin/pytest && ../.venv/bin/pip-audit -r requirements.txt)
promtool check rules stage-1-local/rules.generated.yaml               # do the rules parse?
promtool test rules stage-2-cloud-ready/tests/slo-rules.test.yaml     # do they fire when they should?
helm template metrics-api ../chapter-10-kubernetes/helm/zero2ai-app -f stage-2-cloud-ready/values.yaml \
  --set image.repository=example/metrics-api --set image.tag=check | kubeconform -strict -summary -ignore-missing-schemas
```

Next time, `make check` does all of this for you (and renders every stage's values).

**You do:** change `0.005` to `0.01` (a 99% SLO) in **one** alert in `slo-rules.yaml`, run
`make rules check`, and read which scenario now fails and why. Put it back.

### CHECK IT

**Green result:** `Stage 2 checks: GREEN`.

### Stuck?

| You see | Fix |
|---|---|
| `rules.generated.yaml is out of date` | `make rules` (you edited `slo-rules.yaml`). |
| promtool: `expected ... but got ...` | The rule changed meaning. Read the scenario's comment; fix the rule or, if the change was intended, the test. |

### REMEMBER IT

*Why test an alert rule with made-up data instead of waiting for a real outage?*

---

## Stage 3 — Ship it

**Goal:** the same app, rules and dashboard in the cloud, with the platform's Prometheus and
Grafana doing the watching.

### UNDERSTAND IT

The Chapter 10 platform already runs **kube-prometheus-stack** (Prometheus, Alertmanager, Grafana)
in the `monitoring` namespace. One Helm release adds:

```text
metrics-api release (zero2ai namespace)
  Deployment + Service          the app (same chart as Chapter 10)
  ServiceMonitor                "scrape my /metrics every 15 s"      → Prometheus
  PrometheusRule                the SLIs and SLO alerts              → Prometheus → Alertmanager
  ConfigMap (grafana_dashboard) the dashboard                        → Grafana
  Ingress                       a door on the platform ALB, :8011, your IP only
```

### BUILD IT (AWS, the main path)

Build the platform first if it isn't running (`cd ../chapter-10-kubernetes && make platform-up`).

**Do it by hand first.** The main commands behind `make build`, `make ship` and `make test`
(`stage-3-ship/aws/cloud.sh`):

```bash
aws eks update-kubeconfig --name zero2ai-eks-dev --region us-east-1
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
IMAGE=$ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/metrics-api:$(git rev-parse --short HEAD)
aws ecr get-login-password | docker login --username AWS --password-stdin "${IMAGE%%/*}"
docker build --platform linux/amd64 -t "$IMAGE" app && docker push "$IMAGE"
helm upgrade --install metrics-api ../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f stage-2-cloud-ready/values.yaml -f stage-3-ship/aws/values.yaml -f stage-2-cloud-ready/slo-rules.yaml \
  --set-file grafanaDashboard.json=stage-2-cloud-ready/dashboard.json \
  --set image.repository="${IMAGE%:*}" --set image.tag="${IMAGE##*:}" \
  --set "ingress.allowedCidrs[0]=$(curl -s https://checkip.amazonaws.com)/32" --wait --atomic
helm test metrics-api -n zero2ai --logs
kubectl -n zero2ai get servicemonitor,prometheusrule metrics-api      # how Prometheus finds the app and its rules
```

Next time, `make build ship test` does all of this for you (and asks Prometheus whether it's
really scraping the app).

**You should see** `Prometheus is collecting metrics-api`, then the rule names
(`sli:predict_errors:ratio_rate5m`, ..., `FraudApiDown`).

**Look around (we do it together):** `cd ../chapter-10-kubernetes && make urls`, then open:

- **Grafana** (`:3000`, user `admin`; password from `make urls`) → *Dashboards → Fraud API:
  golden signals & SLO*. Same dashboard as your laptop.
- **Prometheus** (`:9090`, your IP only) → **Status → Targets** → `serviceMonitor/zero2ai/metrics-api`.
- **Alertmanager** (`:9093`) → where firing alerts go.

### BUILD IT (Azure or Google Cloud alternative)

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Prometheus | kube-prometheus-stack (platform) | Azure Monitor managed Prometheus | Managed Service for Prometheus |
| Scrape config | `ServiceMonitor` | `ServiceMonitor` (`azmonitoring.coreos.com`) | `PodMonitoring` |
| SLO rules | `PrometheusRule` | Prometheus rule groups | `Rules` (`render_rules.py --gmp`) |
| Dashboards | Grafana in cluster | Azure Managed Grafana | Cloud Monitoring / Grafana |
| Traces | ADOT → X-Ray | Application Insights | Cloud Trace |

Steps: [stage-3-ship/azure/README.md](stage-3-ship/azure/README.md) ·
[stage-3-ship/gcp/README.md](stage-3-ship/gcp/README.md).

### CHECK IT

**Green result:** `make test` ends with `Stage 3 checks passed`, and the dashboard shows data.

### Stuck?

| You see | Fix |
|---|---|
| `Prometheus has no 'up{job="metrics-api"}' yet` | **Status → Targets** in Prometheus. If the target is missing, check the ServiceMonitor exists: `kubectl -n zero2ai get servicemonitor`. |
| Dashboard missing in Grafana | `kubectl -n zero2ai get configmap -l grafana_dashboard`; the sidecar takes up to a minute. |

### REMEMBER IT

*How does Prometheus find a new app in the cluster without anyone editing its config?*

---

## Stage 4 — Harden it

**Goal:** the monitored app survives load and failures, and you prove the alarm reaches a human.

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Reliable** | HPA 2–6 copies; PDB; zone spread; more CPU/memory per copy | `stage-4-harden/values.yaml` |
| **Secure** | NetworkPolicy: load balancer, this namespace, and **Prometheus on the main port** only | chart + `make harden` |
| **Observable** | SLO burn-rate alerts with runbooks; a drill proves they fire | `slo-rules.yaml`, `make drill` |
| **Cost-efficient** | Bounded labels (route templates); 15 s scrape interval; 2-day retention in dev | [ADR 0003](docs/adr/0003-multiprocess-metrics-and-label-cardinality.md), [cost](docs/cost.md) |
| **Safe change** | `--atomic` releases; `helm rollback` is step 2 of every page | `cloud.sh`, [runbook](docs/runbook.md) |

### BUILD IT

By hand, `make harden` is Stage 3's `helm upgrade` with `-f stage-4-harden/values.yaml` and
`--set "networkPolicy.allowCidrs[0]=<the VPC range>"` added. `make drill` is
`helm upgrade metrics-api ... --reuse-values --set env.CHAOS_ERROR_RATE=0.2` plus a `curl` loop
in a pod; `make undrill` is `helm rollback metrics-api -n zero2ai`.

```bash
make harden
make drill            # 20% failures + 6 minutes of steady traffic, in the cloud
make alerts-cloud     # pending after ~1 minute, firing after ~3
make undrill          # helm rollback
```

**You do: follow the runbook.** While the drill runs, open
[docs/runbook.md#fraudapierrorbudgetfastburn](docs/runbook.md#fraudapierrorbudgetfastburn) and do
steps 1–3 for real. Which step would have fixed it fastest?

**Route alerts to a person (at work).** Alertmanager can send to email, Slack, PagerDuty or
Opsgenie. With kube-prometheus-stack you add an `AlertmanagerConfig` that routes
`severity="critical"` to the pager and `severity="warning"` to a ticket queue. The course keeps
alerts in the Alertmanager UI so you don't need any account.

### CHECK IT

**Green result:** `make alerts-cloud` shows `firing FraudApiErrorBudgetFastBurn` during the drill
and nothing about 5 minutes after `make undrill`.

### Clean up

```bash
make down
cd ../chapter-10-kubernetes && make platform-down     # when you're done for the day
make local-down                                       # Stage 1 containers
```

### Stuck?

| You see | Fix |
|---|---|
| Alert stays *pending* | `for: 2m` needs the condition true for 2 minutes in a row. Check the traffic pod is running: `kubectl -n zero2ai get pod ch11-traffic`. |
| Prometheus target DOWN after `make harden` | NetworkPolicy blocking the scrape: the chart allows the `monitoring` namespace on the main port when the ServiceMonitor is on. `kubectl -n zero2ai describe networkpolicy metrics-api`. |

### REMEMBER IT

*What's the difference between a page and a ticket, and which windows decide which one you get?*

---

## Break it, then fix it

This chapter's lab *is* the break. If you haven't yet, do it now:

```bash
make break
make alerts      # wait about 3 minutes, and run it again
```

**You should see** `firing   FraudApiErrorBudgetFastBurn`. The app still answers most calls. A simple "is it up?" check would
say all is well. Now fix it: `make fix`. Give it 5 minutes, and the alarm goes quiet.

## Lab

**Your job:** make it yours.

1. **Add a business SLO.** Write a rule that alerts when more than 30% of predictions are `FRAUD`
   for 15 minutes (a sign the model or the data changed: Chapter 13's topic). Add a promtool test.
2. **Cardinality attack.** Why would `route=request.path` be dangerous? Prove the test catches it.
3. **Trace a slow call.** `make slow`, then find the slowest trace in Jaeger. Which span is slow?

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make break` then `make alerts` | `firing FraudApiErrorBudgetFastBurn` within ~3 minutes |
| 2 | `make check` | `30 passed`, promtool `SUCCESS`, `Stage 2 checks: GREEN` |
| 3 | `make test` | `Prometheus is collecting metrics-api` and the rules listed |
| 4 | `make drill` then `make alerts-cloud` | `firing FraudApiErrorBudgetFastBurn` |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| Grafana panels say *No data* | Prometheus **Status → Targets**: `metrics-api` must be UP. Wait 30 s after `make local`. |
| `rules.generated.yaml is out of date` | You edited `slo-rules.yaml`. Run `make rules`. |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Why not sound the alarm when the CPU is busy?
2. Why test an alarm with made-up numbers?

<details><summary>Answers</summary>

1. A busy CPU may hurt nobody. The alarm is for customers who get errors.
2. So you know it works before a real outage.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "An error budget is..."

## What you just learned

- The **four golden signals**, exposed as **Prometheus** metrics, correct under multi-process
  **gunicorn**, with bounded labels.
- **Traces** with **OpenTelemetry**, viewed in **Jaeger**.
- **SLIs, SLOs, error budgets** and **multi-window burn-rate alerts**, unit-tested with `promtool`.
- **ServiceMonitor**, **PrometheusRule** and **dashboards as code** on the shared platform, and the
  managed-Prometheus equivalents on Azure and Google Cloud.

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) · [cost](docs/cost.md)

## Your win

**The alarm rings before your customers call.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 12: The Night Guard (AIOps)](../chapter-12-aiops/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
