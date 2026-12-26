# Chapter 12: The Night Guard (AIOps)

4 stages · the first two are free, on your laptop

> **Core idea:** A robot may take small steps. Big steps need a person.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** Why not sound the alarm when the CPU is busy? *(It may hurt nobody.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 12** in the book. Block **6 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.12.0`. Reads the numbers from [Chapter 11](../chapter-11-monitoring) and acts on the [Chapter 10](../chapter-10-kubernetes) platform.

## The story

Chapter 11 gave the bank a health monitor and alarms that wake a person. But many 3 a.m. fixes
are the same small step every time ("add a teller"), and the numbers often show trouble coming
before it arrives.

A good **night guard**:

1. **watches** the monitor (reads metrics from Prometheus);
2. **thinks** (is this unusual? is it climbing?);
3. **decides** what it's *allowed* to do (the rulebook);
4. **acts** small and reversible, or **proposes** and leaves it to a human;
5. **writes everything down** (an audit trail).

That's **AIOps**: using data and simple models to run operations. The hard part isn't the
detection; it's the **guardrails** that keep a robot from making an outage worse.

```text
 Prometheus ──▶ look (2 signals, last 15 min) ──▶ think (spike? trend?) ──▶ STABLE: done
                                                        │ WARNING
                                                        ▼
            rulebook: paused? report mode? cooldown? cap? approval line?
                   │ act                 │ propose / skip
                   ▼                     ▼
          +1 copy (HPA min or replicas)  JSON report + Kubernetes Event, nothing changed
```

**Your station:** hire a careful night guard. It's block 6 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Watch** the numbers
2. **Decide** with a rulebook
3. **Act** small, or ask a person

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** (the Chapter 10 platform) |
| 4. Harden it | **Needs an account that may cost money** |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

At 3 a.m. the line of customers keeps growing. The night guard notices the climb, adds **one**
teller, writes down what it did and why, and then waits ten minutes before it's allowed to do
anything else. If a human flips the switch, it only watches.

```text
$ make run
{
  "target": "zero2ai/metrics-api", "mode": "act",
  "signals": {"CPU %": [31.2, 38.5, 47.9, 58.1, 66.4], "Memory %": [41.0, 41.2, 41.3, 41.5, 41.6]},
  "status": "WARNING",
  "warnings": ["CPU % trend up: +8.8 per reading"],
  "decision": "act", "current": 2, "wanted": 3,
  "reason": "add 1 copy within all limits", "applied": true
}
==> What it wrote on metrics-api (Events)
Warning  AIOpsAct  deployment/metrics-api  WARNING: CPU % trend up: +8.8 per reading -> act: add 1 copy within all limits
```

```text
THE FRAUD-CHECK BANK                     blocks built: 6 of 12
  [07] [08] [09] [10] [11] .............. built
  [12 Night guard]  <-- you are here (lit)
  [13 Weather station] .................. next
```

---

## New words

| Word | Plain words |
|---|---|
| **AIOps** | Using data and models to spot and fix operational problems. |
| **Guardrail** | A rule that limits what the robot may do (cap, cooldown, approval line). |
| **Kill switch** | One human action that stops the robot acting. |

<details>
<summary>More words, for later in this chapter</summary>

- **Anomaly / z-score**: a reading far from normal / how many standard deviations away it is.
- **Trend (slope)**: how much the numbers change per reading, from a straight-line fit.
- **Auto-remediation**: a robot applying a fix by itself.
- **Blast radius**: how much damage one wrong action could do.
- **RBAC Role**: the exact list of things a pod may do in Kubernetes.
- **CronJob**: "run this on a schedule"; **`concurrencyPolicy: Forbid`**: never two at once.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** the guard's brain and rulebook on made-up numbers, then on **real** numbers from your
laptop Prometheus. Free.

### SEE IT

```text
$ make demo
=== A busy night: numbers keep climbing ===
Status: WARNING
  WARNING: CPU trend up: +6.9 per reading
  [report] propose: 2 -> 3 copies (report-only mode)
  [act   ] act: 2 -> 3 copies (add 1 copy within all limits)
  [paused] skip: paused by the kill switch (configmap aiops-control)
=== Busy, but already at 4 copies ===
  [act   ] propose: 4 -> 5 copies (5 copies is above 4: needs a human)
```

### UNDERSTAND IT

`app/aiops/` is five small files, each with one job:

| File | Job | Talks to |
|---|---|---|
| `engine.py` | spike (z-score) and trend (slope) → STABLE / WARNING | nothing (pure maths) |
| `guardrails.py` | the rulebook: act, propose, or skip, and why | nothing |
| `sources.py` | reads two signals from Prometheus | Prometheus |
| `kube.py` | reads/patches exactly one app, reads the kill switch, writes Events | Kubernetes API |
| `watcher.py` | one run: look → think → decide → act → one JSON line | all of the above |

The brain and the rulebook don't touch the network, so they're tested with made-up numbers.

### BUILD IT

**Guess first:** there are 4 copies, and it's busy. Will the guard add a fifth by itself?

**Do it by hand first.** These are the commands `make demo` runs:

```bash
cd chapter-12-aiops
python3 -m venv .venv && .venv/bin/pip install -r app/requirements-dev.txt   # a private toolbox
cd app && ../.venv/bin/python -m aiops.demo && cd ..                          # four made-up nights
```

Next time, `make demo` does this for you.

**We do: real numbers.** Start Chapter 11's laptop stack, then point the guard at it. On the
laptop it reads the app's own signals (requests per second and p95 latency), because there's no
Kubernetes to ask for CPU:

```bash
(cd ../chapter-11-monitoring && make local)
make watch-local
```

By hand, `make watch-local` is one run of the watcher, pointed at your laptop Prometheus:

```bash
cd app && PROMETHEUS_URL=http://localhost:9090 SIGNALS=app LOOKBACK_MINUTES=10 MODE=report \
  ../.venv/bin/python -m aiops.watcher | python3 -m json.tool; cd ..
```

**You should see** one JSON report with your real request rate. Outside a cluster the guard can
only propose (`"reason": "no Kubernetes access (Stage 1-3): report only"`).

**You do:** `cd ../chapter-11-monitoring && make slow`, wait 3 minutes, `make watch-local` again.
Which signal warns now? Then `make fix` there.

### CHECK IT

**Green result:** `make watch-local` prints a report with numbers in both signals.

### Stuck?

| You see | Fix |
|---|---|
| `No Prometheus on :9090` | Start Chapter 11's stack: `cd ../chapter-11-monitoring && make local`. |
| `"reason": "not enough data yet"` | Prometheus needs 3+ minutes of history. Wait, run again. |

### REMEMBER IT

*Why does a spike from an hour ago not trigger a warning?*

---

## Stage 2 — Make it cloud-ready

**Goal:** a tested, least-privilege container that's safe to give to a cluster.

### SEE IT

```text
$ make check
37 passed ... TOTAL 94%
No known vulnerabilities found
[OK] chart renders with: stage-2-cloud-ready/values.yaml
[OK] chart renders with: ... stage-4-harden/values.yaml
[OK] RBAC is limited to named objects, no wildcards
Stage 2 checks: GREEN
```

### UNDERSTAND IT

- **Tests with fakes.** `tests/test_watcher.py` gives the watcher a fake Prometheus and a fake
  Kubernetes, then checks every path: stable, act, HPA instead of replicas, cooldown read from the
  note it left last time, report mode, kill switch, missing target.
- **Runs once, then exits.** `stage-2-cloud-ready/values.yaml` makes it a **CronJob** (every 5
  minutes, `concurrencyPolicy: Forbid`, `backoffLimit: 0`), report-only. Why not a long-running
  service with leader election? [ADR 0003](docs/adr/0003-cronjob-not-leader-election.md).
- **No permissions until it needs them.** Stage 2 and 3 values give it **no** Kubernetes token.
  Stage 4 adds a Role naming exactly `metrics-api`, `aiops-control`, and `events: create`, and
  `make check` fails if a wildcard ever sneaks in.

### BUILD IT

**Do it by hand first.** The main commands `make check` and `make image` run:

```bash
(cd app && ../.venv/bin/ruff check . && ../.venv/bin/pytest && ../.venv/bin/pip-audit -r requirements.txt)
helm template aiops ../chapter-10-kubernetes/helm/zero2ai-app \
  -f stage-2-cloud-ready/values.yaml -f stage-4-harden/values.yaml \
  --set image.repository=example/aiops --set image.tag=check -s templates/rbac.yaml   # read the Role: named objects only
docker build -t zero2ai-aiops:ch12-local app && docker run --rm zero2ai-aiops:ch12-local
```

Next time, `make check` (every stage's render + the "no wildcards in RBAC" check) and
`make image` do this for you.

**You do:** in `app/tests/test_guardrails.py`, change `approval_above=4` in `ACT` to `10` and run
`make check`. Which test fails, and what promise did it protect? Put it back.

### CHECK IT

**Green result:** `Stage 2 checks: GREEN`.

### REMEMBER IT

*Name three guardrails and the kind of disaster each one prevents.*

---

## Stage 3 — Ship it

**Goal:** the guard in the cloud, watching the real `metrics-api`, **still report-only**.

### BUILD IT (AWS, the main path)

The Chapter 10 platform must be up (`cd ../chapter-10-kubernetes && make platform-up`).

**Do it by hand first.** The main commands behind `make build`, `make ship` and `make run`
(`stage-3-ship/aws/cloud.sh`):

```bash
aws eks update-kubeconfig --name zero2ai-eks-dev --region us-east-1
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
IMAGE=$ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/aiops:$(git rev-parse --short HEAD)
aws ecr get-login-password | docker login --username AWS --password-stdin "${IMAGE%%/*}"
docker build --platform linux/amd64 -t "$IMAGE" app && docker push "$IMAGE"
helm upgrade --install aiops ../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f stage-2-cloud-ready/values.yaml -f stage-3-ship/aws/values.yaml \
  --set image.repository="${IMAGE%:*}" --set image.tag="${IMAGE##*:}" --wait --atomic
kubectl -n zero2ai create job aiops-now --from=cronjob/aiops            # don't wait for the schedule
kubectl -n zero2ai wait --for=condition=complete job/aiops-now --timeout=3m
kubectl -n zero2ai logs job/aiops-now | python3 -m json.tool             # its one-line report
```

Next time, `make build`, `make ship` (which also deploys Chapter 11's `metrics-api` if it isn't
running) and `make run` do all of this for you.

**You should see** a report with `"mode": "report"` and real **CPU %** and **Memory %** readings
(from cAdvisor and kube-state-metrics), and **no** change to `metrics-api`.

**Earn trust first.** Leave it running a few hours in report mode and read what it *would* have
done: `kubectl -n zero2ai logs -l app.kubernetes.io/instance=aiops --tail=20`. Teams run new
automation this way for days before letting it act.

### BUILD IT (Azure or Google Cloud alternative)

The guard is a plain CronJob, so it runs unchanged on AKS or GKE; only the image registry and the
Prometheus endpoint change: [stage-3-ship/azure/README.md](stage-3-ship/azure/README.md) ·
[stage-3-ship/gcp/README.md](stage-3-ship/gcp/README.md).

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Runs as | CronJob + RBAC | same | same |
| Metrics | in-cluster Prometheus | Azure Monitor managed Prometheus (token) or in-cluster | GMP frontend (Workload Identity) |
| Built-in alternative | CloudWatch anomaly detection + Lambda | Azure Monitor dynamic thresholds + Automation | Cloud Monitoring forecasting + Cloud Run job |

### CHECK IT

**Green result:** `make run` prints a report with real numbers and `"mode": "report"`.

### REMEMBER IT

*Why run new automation in report-only mode before letting it act?*

---

## Stage 4 — Harden it

**Goal:** let it act, inside a box you can explain to an auditor.

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Secure** | RBAC on named objects only: `metrics-api` HPA/Deployment (get, patch), `aiops-control` ConfigMap (get), Events (create) | `stage-4-harden/values.yaml` |
| **Reliable** | +1 copy per action, cap 5, 10-minute cooldown stored on the target, 5+ copies only proposed | same + [ADR 0002](docs/adr/0002-guardrails-for-automated-actions.md) |
| **Reliable** | With an HPA it raises `minReplicas` instead of fighting the autoscaler | `watcher.py` |
| **Controllable** | Kill switch: one ConfigMap stops all actions | `make pause` / `make resume` |
| **Observable** | One JSON audit line per run; a Kubernetes Event on `metrics-api`; alerts when runs fail or stop | `prometheusRule` in Stage 4 values |
| **Cost-efficient** | The cap and approval line bound how much it can add | same |

### BUILD IT

By hand, `make harden` is the same `helm upgrade` with `-f stage-4-harden/values.yaml` added.
The kill switch is one ConfigMap: `make pause` is
`kubectl -n zero2ai create configmap aiops-control --from-literal=paused=true`, and `make resume`
deletes it.

```bash
make harden
make load          # 4 minutes of busy traffic on metrics-api
make run           # after the load: "decision": "act", "applied": true
make run           # again: "cooling down: last action was too recent"
make pause
make run           # "paused by the kill switch"
make resume
```

**You do: read the audit trail.**

```bash
kubectl -n zero2ai describe deployment metrics-api | sed -n '/Events/,$p'
kubectl -n zero2ai get hpa metrics-api -o yaml | grep aiops      # if Chapter 11 Stage 4 is on
```

**You do: test the box.** Try to make it scale something else: set
`TARGET_DEPLOYMENT=fraud-api` with `helm upgrade aiops ... --reuse-values --set env.TARGET_DEPLOYMENT=fraud-api`
and `make run`. The report says it **cannot read fraud-api**: RBAC kept it in its box. Set it back.

### CHECK IT

**Green result:** an `act` with `"applied": true`, then a `cooling down` skip, then a `paused` skip.

### Clean up

```bash
make down
cd ../chapter-11-monitoring && make down
cd ../chapter-10-kubernetes && make platform-down
```

### Stuck?

| You see | Fix |
|---|---|
| `"decision": "none"` after `make load` | The load wasn't enough for a trend. Run `make load` again and `make run` 4 minutes later, or lower `requests.cpu` in Chapter 11's values. |
| `patch failed: HTTP 403` | RBAC refused: the guard tried to touch something outside its Role. That's the guardrail working; check the target name. |

### REMEMBER IT

*An on-call engineer wants the robot to stop touching production right now. What's the one command?*

---

## Break it, then fix it

Remove a rule from the rulebook. In `app/aiops/guardrails.py`, change `if wanted > policy.approval_above:` to
`if wanted > policy.approval_above + 9:`. Then run:

```bash
make demo
```

**You should see** the guard add a fifth copy without asking anyone:

```text
  [act   ] act: 4 -> 5 copies (add 1 copy within all limits)
```

Would a test catch that? Yes:

```bash
cd app && ../.venv/bin/pytest; cd ..
```

`test_big_changes_need_a_human` fails. Take out the `+ 9`, and run the tests again.

## Lab

**Your job:** make it yours.

1. **A third signal.** Add the error ratio (`sli:predict_errors:ratio_rate5m` from Chapter 11) as a
   reason to *stop* acting: scaling doesn't fix a bad release.
2. **Scale down too.** Write the guardrail for removing a copy. Which extra rules does it need?
   (Hint: never below the HPA's original minimum; a longer cooldown.)
3. **Explain a decision** from an Event to a friend, using only the Event text.

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make watch-local` | JSON with `"status"` and `"decision": "propose"` or `"none"` |
| 2 | `make check` | `37 passed` and `Stage 2 checks: GREEN` |
| 3 | `make run` | a report; nothing changed (`"mode": "report"`) |
| 4 | `make load` then `make run` | `"decision": "act"`, `"applied": true`, an `AIOpsAct` Event |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `"reason": "not enough data yet"` | Prometheus needs 3+ minutes of numbers. Wait and run again. |
| `"reason": "cannot read metrics-api"` (Stage 4) | Chapter 11's app isn't deployed: `make ship` in Chapter 11 (or rerun `make harden` here, which deploys it). |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Name two guardrails, and what each one stops.
2. Why start a new robot in report-only mode?

<details><summary>Answers</summary>

1. Any two: a cap stops endless copies. A cooldown stops a loop. Approval stops a big mistake.
2. You see what it would do before it can do harm.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "I let a robot act alone only when..."

## What you just learned

- **Anomaly detection** (z-score) and **trend analysis** (slope), explainable and tested.
- **Guardrails** for automation: report mode, small steps, caps, cooldowns, human approval, a
  kill switch.
- **Least-privilege RBAC** on named objects, and an **audit trail** in Kubernetes Events.
- Why a **CronJob with `Forbid`** is a simple alternative to leader election.

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) · [cost](docs/cost.md)

## Your win

**Your guard takes small steps, and writes them all down.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 13: The Weather Station (Drift and Retraining)](../chapter-13-retraining/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
