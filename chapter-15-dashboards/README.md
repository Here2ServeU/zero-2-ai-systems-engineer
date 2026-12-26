# Chapter 15: The Control Room (Dashboards)

4 stages · the first two are free, on your laptop

> **Core idea:** Every panel answers a question.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** Why start a new version with 10%? *(If it's bad, most customers never see it.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 15** in the book. Block **9 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.15.0`. Watches everything from [Chapter 11](../chapter-11-monitoring) to [Chapter 14](../chapter-14-deployment) on the [Chapter 10](../chapter-10-kubernetes) platform.

## The story

Chapter 11 gave the fraud API a health monitor. Since then the bank grew: a night guard
(Ch 12), a weather station that retrains the model (Ch 13), a test kitchen that releases new
versions carefully (Ch 14). Each has its own numbers in its own place. At 3 a.m. nobody has time
to visit six places.

A **control room** puts the answers to on-call questions on one screen, in the order you ask
them. Three rules make it trustworthy:

1. **Every panel answers a question.** If it can't say which one, it goes.
2. **Dashboards are code.** Reviewed, versioned, tested, rebuilt the same way every time.
3. **Show money next to health.** The cheapest moment to fix waste is when you can see it.

```text
 app/control_room/dashboards.py ──make dashboards──▶ stage-2-cloud-ready/dashboards/*.json
          │ tests: metric catalog, layout, SLO numbers      │
          │ promtool: every query parses                    ├── laptop: Grafana file provisioning (read-only)
          ▼                                                 └── cluster: ConfigMaps labelled grafana_dashboard=1
    pull request review                                          → the platform Grafana's sidecar loads them
```

**Your station:** put it all on one screen. It's block 9 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Ask** the questions you'd have at 3 a.m.
2. **Write** the screen as code
3. **Test** it before anyone needs it

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** (the Chapter 10 platform) |
| 4. Harden it | **Needs an account that may cost money** |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

Two screens. The **Control Room** answers, top to bottom: is the bank open, are customers
happy, what is the model deciding, is a release in progress, are the robots working, what's
firing. **Platform & Cost** answers: how full is the cluster, what does it cost per hour, and
what does **one thousand fraud checks** cost.

Neither was clicked together. Both are about 300 lines of Python, tested like any code, and
Grafana refuses to save changes made on screen.

```text
$ make check
12 passed ... TOTAL 99%
Wrote 35 queries to stage-4-harden/tests/dashboard-queries.plain.yaml
  SUCCESS: 35 rules found              <- every panel's PromQL parses
  SUCCESS                              <- the control room's own alerts pass their tests
[OK] kustomize renders stage-2-cloud-ready
[OK] kustomize renders stage-4-harden
Stage 2 checks: GREEN
```

`[PLACEHOLDER: screenshot of the Control Room in Grafana with live traffic, taken from your own make local]`

```text
THE FRAUD-CHECK BANK                     blocks built: 9 of 12
  [07] [08] [09] [10] [11] [12] [13] [14] built
  [15 Control room]  <-- you are here (lit)
  [16 Translator's desk] ................ next
```

---

## New words

| Word | Plain words |
|---|---|
| **Dashboards as code** | Dashboards written as files in Git and loaded by Grafana, not clicked. |
| **Golden signals** | Traffic, errors, latency, saturation (from Chapter 11). |
| **Unit cost** | What one unit of business work costs (here: 1,000 fraud checks). |

<details>
<summary>More words, for later in this chapter</summary>

- **Provisioning**: Grafana loading data sources and dashboards from files at start-up.
- **Template variable**: a picker at the top of a dashboard (data source, which app) that every panel uses.
- **Booked vs used**: CPU an app *requests* (and you pay for) vs CPU it actually *uses*.
- **OpenCost**: open-source tool that prices each pod from the real node prices.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** the Control Room on your laptop, loaded from files, refusing on-screen edits, and
turning red when the API breaks. Free.

### SEE IT

Open http://localhost:3015 after `make local`. It opens on **Zero2AI Control Room**. The first
row is six numbers: copies up, fraud checks per second, errors, p95 answer time, share flagged as
fraud, alerts firing. `make break` turns **Errors (5 min)** orange, then red, within a few minutes.

### UNDERSTAND IT

| File | Job |
|---|---|
| `app/control_room/grafana.py` | a tiny builder: panels, rows, variables → Grafana's JSON |
| `app/control_room/dashboards.py` | the two dashboards, written as on-call questions |
| `app/control_room/catalog.py` | every metric the course produces, and who produces it |
| `app/control_room/build.py` | writes the JSON (and a file that lets promtool check every query) |
| `stage-1-local/grafana/provisioning/` | Grafana loads the JSON from disk, `allowUiUpdates: false` |

Why Python and not clicking? [ADR 0001](docs/adr/0001-dashboards-as-code-in-python.md).

### BUILD IT

**Do it by hand first.** These are the commands `make dashboards` and `make local` run:

```bash
cd chapter-15-dashboards
# 1. Python → JSON. Open the result: this is what Grafana would have saved if you'd clicked.
(cd app && python3 -m control_room.build ../stage-2-cloud-ready/dashboards)
# 2. A random Grafana admin password in .env (git ignores it).
printf 'GRAFANA_ADMIN_PASSWORD=%s\n' "$(python3 -c 'import secrets; print(secrets.token_urlsafe(18))')" > stage-1-local/.env
# 3. Fraud API + Prometheus (with Chapter 11's SLO rules) + Grafana + customers.
docker compose -f stage-1-local/docker-compose.yml up -d --build
# 4. Did Grafana load both dashboards from the files?
curl -s 'localhost:3015/api/search?tag=zero2ai' | python3 -m json.tool
```

Next time, `make dashboards`, `make local`, `make break` and `make fix` do all of this for you.

**Guess first:** you change a title in Grafana, and press Save. What happens?

**You do:**
1. Change any panel's title in Grafana and press **Save**. What happens, and why is that good?
2. Add a panel in code: in `dashboards.py`, add to the `model` row
   `stat("Fraud decisions (1 h)", q('sum(increase(fraud_predictions_total{job=~"$job",label="FRAUD"}[1h]))'))`.
   Run `make dashboards`, then `docker compose -f stage-1-local/docker-compose.yml restart grafana`.
3. Now break it on purpose: misspell the metric (`fraud_prediction_total`) and run `make check`.
   Which test catches it before anyone sees "No data"?

### CHECK IT

**Green result:** the Control Room shows live numbers in the first three rows, Grafana won't
save on-screen edits, and `make break` turns the error panel red.

### Stuck?

| You see | Fix |
|---|---|
| `GRAFANA_ADMIN_PASSWORD ... run make local first` | Run `make local`: it writes `stage-1-local/.env`. |
| Panels say "No data" for a minute | Prometheus needs a few scrapes; rates need 5 minutes for the 5-minute panels. |
| **Releases** and **Robots** rows are empty | Expected on a laptop: they read Argo Rollouts and Kubernetes (Stage 3). |
| Port 3015/9015/8015 in use | Change the left-hand port in `stage-1-local/docker-compose.yml`. |

### REMEMBER IT

*A colleague "fixed" a panel in Grafana's UI last week. Today it's back to the old version. Why,
and what should they have done?*

---

## Stage 2 — Make it cloud-ready

**Goal:** the dashboards packed for Kubernetes (labelled ConfigMaps), and checks that catch a
broken dashboard before it reaches anyone.

### UNDERSTAND IT

Four kinds of check run on every change (`make check`, and in CI):

| Check | Catches |
|---|---|
| `test_committed_json_is_up_to_date` | edited the Python, forgot `make dashboards` |
| `test_every_metric_is_one_the_course_produces` | typos and metrics nobody emits ("No data" forever) |
| `promtool check rules` on every query | PromQL syntax errors (`promtool` has no "check this query", so each query becomes a recording rule) |
| layout + SLO tests | panels overlapping or off-screen; thresholds that drifted from Chapter 11's SLO |

`stage-2-cloud-ready/kustomization.yaml` turns each JSON file into a ConfigMap labelled
`grafana_dashboard: "1"`. The platform's Grafana (Chapter 10, `kube-prometheus-stack`) runs a
sidecar that loads every ConfigMap with that label, in any namespace.

### BUILD IT

**Do it by hand first.** The main commands `make check` runs:

```bash
cd chapter-15-dashboards
python3 -m venv .venv && .venv/bin/pip install -r app/requirements-dev.txt
(cd app && ../.venv/bin/ruff check . && ../.venv/bin/pytest)
(cd app && ../.venv/bin/python -m control_room.build --promql-check /tmp/queries.yaml) && promtool check rules /tmp/queries.yaml
kubectl kustomize stage-2-cloud-ready | head -20     # the ConfigMaps that will be applied
```

Next time, `make check` does all of this (plus the alert-rule tests for Stage 4) for you.

### CHECK IT

**Green result:** `Stage 2 checks: GREEN`.

### REMEMBER IT

*Why turn each dashboard query into a "recording rule" just to check it?*

---

## Stage 3 — Ship it

**Goal:** the same two dashboards in the platform's Grafana, read-only, watching the real cluster.

### BUILD IT (AWS, the main path)

The Chapter 10 platform must be up. If no fraud API is running, `make ship` deploys Chapter 11's.

**Do it by hand first.** These are the commands `make ship` and `make test` run:

```bash
aws eks update-kubeconfig --name zero2ai-eks-dev --region us-east-1
# 1. The dashboards, as labelled ConfigMaps in namespace zero2ai.
kubectl apply -k stage-2-cloud-ready
kubectl -n zero2ai get configmap -l grafana_dashboard=1
# 2. Did Grafana's sidecar load them? Ask Grafana's API through a tunnel.
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3015:80 &
PASS=$(kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d)
curl -s -u "admin:$PASS" 'localhost:3015/api/search?tag=chapter-15' | python3 -m json.tool
kill %1
```

Next time, `make ship` and `make test` do this for you. `make grafana` opens the tunnel for your
browser (or use the platform ALB on port 3000).

**You do:** with Chapter 14's `fraud-live` running a release (`make release` there), pick
`fraud-live` in the **Fraud API** picker and watch the **Releases** row: stable vs canary traffic
and errors, side by side.

### BUILD IT (Azure or Google Cloud alternative)

[stage-3-ship/azure/README.md](stage-3-ship/azure/README.md) ·
[stage-3-ship/gcp/README.md](stage-3-ship/gcp/README.md).

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Grafana | kube-prometheus-stack (sidecar) | Azure Managed Grafana (Entra ID sign-in) or the same stack | the same stack, or Cloud Monitoring dashboards |
| Prometheus | in-cluster | Azure Monitor managed Prometheus | Google Managed Prometheus |
| Bill data | Cost Explorer (tag `Project=zero2ai`) | Cost Management exports | Billing export to BigQuery |

### CHECK IT

**Green result:** `make test` lists `zero2ai-control-room` and `zero2ai-platform-cost` and prints
`[OK] Read-only`.

### Stuck?

| You see | Fix |
|---|---|
| `Grafana hasn't loaded the dashboards` | `kubectl -n monitoring logs deploy/kube-prometheus-stack-grafana -c grafana-sc-dashboard --tail=20` |
| Data source picker is empty | Grafana's data source isn't called "prometheus"-type? Pick it once; the choice stays in the URL. |

### REMEMBER IT

*What does the sidecar look for, and why does that let every chapter ship its own dashboards?*

---

## Stage 4 — Harden it

**Goal:** alerts for what only the control room sees, real prices next to the estimate, and a
control room that tells you when it goes blind.

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Reliable** | `ReleaseAborted` (a Rollout went Degraded), `ClusterCpuNearlyFull` (>85% booked for 15 min) | `stage-4-harden/control-room-rules.yaml` |
| **Observable** | `ControlRoomBlind`: no fraud API is scraped, so the screens would lie by showing nothing | same, unit-tested in `stage-4-harden/tests/` |
| **Cost-efficient** | OpenCost prices every node from its real instance type; the dashboard puts it next to the estimate; unit cost per 1,000 checks | `opencost-values.yaml`, [ADR 0002](docs/adr/0002-cost-estimate-then-opencost.md) |
| **Secure** | Dashboards read-only and versioned in Git; OpenCost's UI only through a tunnel; the platform's Grafana stays behind your IPs + password | `cloud.sh`, Chapter 10's ALB |
| **Highly available** | Dashboards are ConfigMaps: a new Grafana pod reloads them in seconds (no database to restore) | the sidecar |

### BUILD IT

**Do it by hand first.** `make harden` runs:

```bash
# 1. Dashboards + the control room's own alerts (one kustomization).
kubectl apply -k stage-4-harden
# 2. OpenCost, pinned, reading the platform's Prometheus.
helm upgrade --install opencost opencost --repo https://opencost.github.io/opencost-helm-chart \
  --version 2.5.35 -n opencost --create-namespace -f stage-4-harden/opencost-values.yaml \
  --set opencost.exporter.defaultClusterId=zero2ai-eks-dev --wait
```

Next time, `make harden` does this for you. Wait about 10 minutes, then open **Platform & Cost**.

**You do:**
1. Compare **Cluster nodes, per hour** (estimate) with **Nodes per hour, list price** (OpenCost).
   How far off was the practice price for your region?
2. Read **Booked but idle CPU**. Which app books the most CPU it doesn't use? Lower its
   `resources.requests` in its chapter's values, redeploy, and watch **Cost per 1,000 fraud checks**.
3. Trigger `ReleaseAborted` on purpose: in Chapter 14, `make release VERSION=v9 BROKEN=bad` (Stage 4
   there). Find the alert in Prometheus → Alerts, then follow its runbook link.

### CHECK IT

**Green result:** the three control-room alerts appear in Prometheus → Alerts (inactive), and the
**Real prices (OpenCost)** row shows numbers.

### Clean up

```bash
make down
cd ../chapter-11-monitoring && make down        # if make ship started it
cd ../chapter-10-kubernetes && make platform-down
```

### Stuck?

| You see | Fix |
|---|---|
| OpenCost row empty after 15 minutes | `kubectl -n opencost logs deploy/opencost --tail=50` (can it reach Prometheus?) |
| `ReleaseAborted` never fires | It needs Argo Rollouts' metrics: is Chapter 14's controller installed with its ServiceMonitor? |

### REMEMBER IT

*Why is "you pay for what you book, not what you use" the most useful sentence on the cost dashboard?*

---

## Break it, then fix it

Misspell one name. In `app/control_room/dashboards.py`, find the first `fraud_predictions_total`, and change it to
`fraud_prediction_total`. Then run the tests:

```bash
cd app && ../.venv/bin/pytest; cd ..
```

*(No `.venv` yet? Run `make check` once. It makes one.)* **You should see** this among the failures:

```text
FAILED tests/test_dashboards.py::test_every_metric_is_one_the_course_produces[control-room]
```

Grafana wouldn't complain. It would show "No data" at 3 a.m. The test complains now. Put the `s` back.

## Lab

**Your job:** make it yours.

1. **A third screen.** Build a "Model health" dashboard from Chapter 13's numbers: last retrain
   decision, champion version, drift per feature. What metrics would the retrain job need to
   expose (hint: a Pushgateway, or the job writing to MLflow and an exporter reading it)?
2. **Annotations.** Mark every release on the time-series panels (Grafana annotations from
   `changes(fraud_model_info[1m]) > 0`). Does the error spike line up with a release?
3. **Budget burn-down.** Add a panel for Chapter 11's 30-day error budget left, and a stat that
   turns red when this week's spend would run out before month-end.

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make local` | the Control Room shows copies up, fraud checks per second and decisions by label |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make test` | both dashboard UIDs listed, `[OK] Read-only` |
| 4 | `make harden` | `ReleaseAborted`, `ClusterCpuNearlyFull`, `ControlRoomBlind` in Prometheus → Alerts |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `GRAFANA_ADMIN_PASSWORD ... run make local first` | Run `make local`: it writes `stage-1-local/.env`. |
| `committed JSON is up to date` test fails | You edited the Python: run `make dashboards`. |
| `metrics nobody produces (typo?)` | Fix the metric name, or add a real metric to `catalog.py` with who produces it. |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Someone fixes a panel by clicking, and it's gone the next day. Why?
2. Why show the cost next to the health?

<details><summary>Answers</summary>

1. The screen is built from the code. Change the code instead.
2. You fix waste when you can see it.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "Every panel on a screen should..."

## What you just learned

- **Dashboards as code**: generated, reviewed, tested (metric catalog, PromQL syntax, layout), and
  loaded read-only.
- Designing screens around **on-call questions**, with SLO thresholds from one source.
- **Grafana provisioning** on a laptop and the **sidecar pattern** on Kubernetes.
- **Cost visibility**: booked vs used, unit cost, and checking an estimate against **OpenCost**.
- Alerting on the **monitoring itself** (`ControlRoomBlind`).

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) · [cost](docs/cost.md)

## Your win

**One screen answers your 3 a.m. questions.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 16: The Translator's Desk (LLM Gateway)](../chapter-16-llm/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
