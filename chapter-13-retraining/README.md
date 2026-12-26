# Chapter 13: The Weather Station (Drift and Retraining)

4 stages · the first two are free, on your laptop

> **Core idea:** The world changes. A model doesn't, unless you retrain it.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** Why start a new robot in report-only mode? *(You see what it would do before it can do harm.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 13** in the book. Block **7 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.13.0`. Retrains the fraud model from [Chapter 09](../chapter-09-cicd) and runs on the [Chapter 10](../chapter-10-kubernetes) platform.

## The story

A model is a snapshot of the world on the day it was trained. The world keeps moving: prices
rise, shops get busier, fraudsters learn. Nothing crashes, no alarm rings; the model just quietly
gets worse. That's **drift**.

A good **weather station**:

1. **watches** the incoming data every week and compares it with what the model learned (PSI);
2. when the weather changed, **trains a challenger** on recent labelled transactions;
3. **races** the challenger against today's champion on the same new rows;
4. **promotes** it only through a checklist of gates, and **records everything** (which data, which
   code, which numbers) so anyone can see why;
5. keeps **one-command rollback**, and in Stage 4 waits for a human to sign off.

That loop is **MLOps** (continuous training). The model code is the small part; the gates, the
registry and the records are what make it safe at a bank.

```text
 last week's transactions ──▶ drift check (PSI per feature vs the champion's training data)
                                   │ stable → "no_drift", done
                                   ▼ drifted
                        train challenger on recent data
                                   ▼
          gates: rows? labels sane? no holes? recall ≥ 0.70? precision ≥ 0.30? ≥ champion?
               │ any no → "rejected" (exit 2, alert), champion keeps serving
               ▼ all yes
        register v(n) with lineage ──▶ auto: alias champion   |   Stage 4: alias candidate → human approves
```

**Your station:** watch the weather. It's block 7 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Notice** that the data changed
2. **Train** a challenger, and race it
3. **Promote** it only if it passes every gate

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** |
| 2. Make it cloud-ready | **Runs free on your laptop** |
| 3. Ship it | **Needs an account that may cost money** (the Chapter 10 platform) |
| 4. Harden it | **Needs an account that may cost money** (+ a small database) |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

Fraudsters changed tactics: instead of big purchases at 3 a.m., they now test stolen cards with
tiny daytime purchases at busy shops. The old model catches **16%** of them. The weather station
notices that the data changed, trains a new model on recent transactions, checks it against the
old one **on the same rows**, and promotes it only because it passes every gate.

```text
$ make storm
{
  "trigger": "drift",
  "drifted_features": ["merch_txn_ct"],
  "champion":   {"recall": 0.1628, "precision": 0.875,  "f1": 0.2745},
  "challenger": {"recall": 0.8837, "precision": 0.9048, "f1": 0.8941},
  "gates": {"enough_rows": true, "labels_look_sane": true, "no_missing_values": true,
            "recall_floor": true, "precision_floor": true, "beats_champion": true},
  "version": "2", "decision": "promoted", "alias": "champion", "previous": "1"
}
```

```text
THE FRAUD-CHECK BANK                     blocks built: 7 of 12
  [07] [08] [09] [10] [11] [12] ......... built
  [13 Weather station]  <-- you are here (lit)
  [14 Test kitchen] ..................... next
```

---

## New words

| Word | Plain words |
|---|---|
| **Data drift** | The inputs today look different from the inputs the model learned from. |
| **Champion / challenger** | The model serving today / the new one trying to replace it. |
| **Promotion gate** | One check a model must pass before it's promoted. |

<details>
<summary>More words, for later in this chapter</summary>

- **PSI (Population Stability Index)**: one number for "how much did this feature's distribution move?" Under 0.1 stable, 0.1–0.2 watch, 0.2+ drifted.
- **Continuous training**: retraining on a schedule or trigger, by a pipeline, not by hand.
- **Model registry**: the list of every model version, with labels saying which one serves.
- **Alias**: a movable label on a version (`champion`, `candidate`, `previous`).
- **Lineage**: the record of which data and which code produced a model.
- **Recall / precision**: of the real frauds, how many we caught / of our alarms, how many were real.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** the whole loop on your laptop: a real MLflow server with a PostgreSQL registry, and a
job that sees a calm week, a stormy week, and an impossible bar. Free.

### SEE IT

```text
$ make first    →  "trigger": "bootstrap", "decision": "promoted"   (v1)
$ make calm     →  "decision": "no_drift"
$ make storm    →  "trigger": "drift", "decision": "promoted", "previous": "1"   (v2)
$ make strict   →  "decision": "rejected", "reason": "recall_floor: recall 0.884 (need 0.99+)"
$ make status
Model: FraudDetectionModel
  champion   v2  recall=0.8837 precision=0.9048 trigger=drift data=a3d903dd0b464ca3 code=local
  candidate  -
  previous   v1  recall=0.9714 precision=0.85 trigger=bootstrap data=3daf6389adab859f code=local
```

### UNDERSTAND IT

`app/retrain/` is six small files, each with one job:

| File | Job |
|---|---|
| `data.py` | labelled transactions with the fraud API's 7 features: the old world and the shifted one |
| `drift.py` | PSI (decides) and the KS test (for context) per feature |
| `train.py` | train the challenger; score any model on the same held-out rows |
| `gates.py` | the promotion checklist, each gate with a plain reason |
| `registry.py` | MLflow aliases: promote, propose, roll back |
| `pipeline.py` | one run: drift → train → gates → register → one JSON audit line + exit code |

Why PSI and not only a p-value? [ADR 0001](docs/adr/0001-psi-for-drift.md). Why aliases and gates?
[ADR 0002](docs/adr/0002-gates-aliases-and-approval.md).

Two details that matter:
- **The reference moves.** Drift is measured against the data the **champion** learned from
  (stored on its version as `training_data`). After `make storm`, the shifted world is the new
  normal; run `make storm` again and you get `no_drift`.
- **Models are saved with skops, not pickle.** Loading a pickle can run any code hidden inside it.
  skops refuses anything it doesn't know, unless the code names it (`SKOPS_TRUSTED` in `pipeline.py`).

### BUILD IT

**Guess first:** fraudsters changed their tricks. How much of the new fraud will the old model catch?

**Do it by hand first.** These are the commands `make local`, `make first` and `make storm` run:

```bash
cd chapter-13-retraining/stage-1-local
# 1. A random database password in .env (git ignores .env; nothing secret is committed).
printf 'PG_PASSWORD=%s\n' "$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')" > .env
# 2. Start PostgreSQL and MLflow; --wait returns when both health checks pass.
docker compose up -d --build --wait postgres mlflow
# 3. Build the job image (it's in the "job" profile, so `up` doesn't start it).
docker compose build retrain
# 4. The very first run: train on the old world, register v1 as champion.
docker compose run --rm -e CURRENT_DATA=synthetic:baseline retrain | python3 -m json.tool
# 5. A stormy week: the job sees drift, retrains, races, promotes v2.
docker compose run --rm -e CURRENT_DATA=synthetic:shifted retrain | python3 -m json.tool
# 6. Who is champion now?
docker compose run --rm retrain python -m retrain.models status
```

Open http://localhost:5013: **Experiments → fraud-retraining** shows every run with its
`decision` tag; open the storm run and read `drift_report.json` and `gates.json`. **Models →
FraudDetectionModel** shows v1 and v2 with their aliases.

Next time, `make local`, `make first`, `make calm`, `make storm` and `make status` do all of this for you.

**You do:** `make strict` (same storm, recall bar raised to 0.99). Which gate failed? Is v2 still
champion? Then `make rollback-local` and `make status`: what changed, and how long did it take?

### CHECK IT

**Green result:** `make storm` prints `"decision": "promoted"` with `"previous": "1"`, and
`make strict` prints `"decision": "rejected"` while `make status` still shows the same champion.

### Stuck?

| You see | Fix |
|---|---|
| `PG_PASSWORD ... run make local first` | Run `make local`: it writes `stage-1-local/.env`. |
| `"decision": "error"`, `Connection refused` | MLflow is still starting. `docker compose -f stage-1-local/docker-compose.yml ps`, wait for `healthy`. |
| Port 5013 in use | Change `127.0.0.1:5013:5000` in `stage-1-local/docker-compose.yml`. |
| You want a clean slate | `make local-down` deletes the laptop registry; then `make local` and `make first`. |

### REMEMBER IT

*Nothing crashed and no alarm rang, yet the old model caught only 16% of the new fraud. Which
number told the weather station something was wrong, before any labels arrived?*

---

## Stage 2 — Make it cloud-ready

**Goal:** tested code, two hardened images, and Helm values for two releases (MLflow server,
retrain CronJob), all checked without a cloud account.

### SEE IT

```text
$ make check
18 passed ... TOTAL 99%
No known vulnerabilities found
tests/db.tftest.hcl... pass (3 passed)
tflint: clean
Passed checks: 22, Failed checks: 0, Skipped checks: 8
[OK] mlflow renders with: stage-2-cloud-ready/mlflow/values.yaml ...
[OK] retrain renders with: ... stage-4-harden/retrain/values.yaml
[OK] Stage 4 MLflow reads its database from a secret, not SQLite
[OK] MLflow has no public entrance
[OK] docker-compose.yml is valid
Stage 2 checks: GREEN
```

### UNDERSTAND IT

- **The whole story is a test.** `app/tests/test_pipeline.py` runs bootstrap → calm → rejected
  storm → candidate → approve → calm again → rollback against a throwaway MLflow, and checks the
  audit trail (decision tags, `drift_report.json`, `gates.json`).
- **Two images, two jobs.** `mlflow-server/` is the server (full MLflow, PostgreSQL and S3
  drivers). `app/` is the job, built on `mlflow-skinny` (the client only): smaller image, fewer
  CVEs. Both run as user 10001 with nothing writable but `/tmp`.
- **Exit codes mean something.** 0 = nothing to do, promoted, or waiting for approval; 2 = a gate
  said no; 1 = broken. Kubernetes marks a Job failed on 2, which is what lets an alert fire.
- **Two releases of the same chart.** `stage-2-cloud-ready/mlflow/values.yaml` (a Deployment, no
  Ingress on purpose) and `stage-2-cloud-ready/retrain/values.yaml` (a CronJob, Mondays 03:00,
  `concurrencyPolicy: Forbid`, `backoffLimit: 0`).

### BUILD IT

**Do it by hand first.** The main commands `make check` runs:

```bash
cd chapter-13-retraining
python3 -m venv .venv && .venv/bin/pip install -r app/requirements-dev.txt
(cd app && ../.venv/bin/ruff check . && ../.venv/bin/pytest && ../.venv/bin/pip-audit -r requirements.txt)
(cd stage-4-harden/terraform && terraform init -backend=false && terraform test)   # mock AWS: free
helm template retrain ../chapter-10-kubernetes/helm/zero2ai-app \
  -f stage-2-cloud-ready/retrain/values.yaml --set image.repository=example/retrain --set image.tag=check \
  | kubeconform -strict -summary -ignore-missing-schemas
```

Next time, `make check` does all of this (plus tflint, checkov, every stage's render and two
safety assertions) for you.

**You do:** in `app/retrain/gates.py`, change `max_recall_loss` to `0.5` and run `make check`.
Which test fails, and what promise did it protect? Put it back.

### CHECK IT

**Green result:** `Stage 2 checks: GREEN`.

### REMEMBER IT

*Why does a rejected model make the Kubernetes Job "fail", when nothing actually broke?*

---

## Stage 3 — Ship it

**Goal:** MLflow and the weekly retrain on EKS. Model files in S3, no keys anywhere, no public
entrance to MLflow.

### BUILD IT (AWS, the main path)

The Chapter 10 platform must be up (`cd ../chapter-10-kubernetes && make platform-up`). It
already made the S3 bucket `zero2ai-eks-<env>-mlflow-<account>` and gave the `mlflow` service
account read/write on exactly that bucket through EKS Pod Identity.

**Do it by hand first.** These are the commands `make build`, `make ship` and `make run` run
(`cloud.sh` adds checks and waits around them):

```bash
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
REG=$ACCOUNT.dkr.ecr.us-east-1.amazonaws.com; TAG=$(git rev-parse --short HEAD)
aws eks update-kubeconfig --name zero2ai-eks-dev --region us-east-1
aws ecr get-login-password | docker login --username AWS --password-stdin "$REG"
# 1. Both images, built for the cluster's x86 nodes, pushed to the platform's repositories.
docker build --platform linux/amd64 -t "$REG/zero2ai-dev/mlflow:$TAG" mlflow-server && docker push "$REG/zero2ai-dev/mlflow:$TAG"
docker build --platform linux/amd64 -t "$REG/zero2ai-dev/retrain:$TAG" app && docker push "$REG/zero2ai-dev/retrain:$TAG"
# 2. MLflow: model files go to the platform bucket. --atomic undoes a failed install.
CHART=../chapter-10-kubernetes/helm/zero2ai-app
helm upgrade --install mlflow $CHART -n zero2ai \
  -f stage-2-cloud-ready/mlflow/values.yaml -f stage-3-ship/aws/mlflow/values.yaml \
  --set image.repository=$REG/zero2ai-dev/mlflow --set image.tag=$TAG \
  --set env.MLFLOW_ARTIFACTS_DESTINATION=s3://zero2ai-eks-dev-mlflow-$ACCOUNT/artifacts --wait --atomic
helm test mlflow -n zero2ai
# 3. The weekly job. GIT_SHA = lineage: which code trained the model.
helm upgrade --install retrain $CHART -n zero2ai \
  -f stage-2-cloud-ready/retrain/values.yaml -f stage-3-ship/aws/retrain/values.yaml \
  --set image.repository=$REG/zero2ai-dev/retrain --set image.tag=$TAG --set env.GIT_SHA=$TAG --wait --atomic
# 4. Don't wait for Monday: run it now and read its audit line.
kubectl -n zero2ai create job retrain-now --from=cronjob/retrain
kubectl -n zero2ai wait --for=condition=complete job/retrain-now --timeout=10m
kubectl -n zero2ai logs job/retrain-now | tail -1 | python3 -m json.tool
```

Next time, `make build ship run` does all of this for you.

**You should see** `"trigger": "bootstrap"` and `"decision": "promoted"`: the cloud registry starts
empty, so the first run makes v1 from the old world. Run `make run` again: the job's
`CURRENT_DATA` is the shifted world, so it sees the storm and promotes v2. `make status-cloud`
shows both.

**You do:** `make ui-cloud`, open http://localhost:5013, and find the S3 path of v2's model files
(Models → FraudDetectionModel → Version 2 → Source). Then check it's really in S3:
`aws s3 ls s3://zero2ai-eks-dev-mlflow-$ACCOUNT/artifacts/ --recursive | head`.

### BUILD IT (Azure or Google Cloud alternative)

Same chart and values; only the image registry, the bucket and the identity change:
[stage-3-ship/azure/README.md](stage-3-ship/azure/README.md) ·
[stage-3-ship/gcp/README.md](stage-3-ship/gcp/README.md).

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Model files | S3 | Blob Storage | Cloud Storage |
| MLflow's permission | EKS Pod Identity | Workload Identity + Storage Blob Data Contributor | Workload Identity + `roles/storage.objectUser` |
| Registry database (Stage 4) | RDS for PostgreSQL | Azure Database for PostgreSQL | Cloud SQL for PostgreSQL |
| Managed alternative | SageMaker Model Registry + Pipelines | Azure ML registry + pipelines | Vertex AI Model Registry + Pipelines |

### CHECK IT

**Green result:** `make status-cloud` shows a champion, and its model files are in your S3 bucket.

### Stuck?

| You see | Fix |
|---|---|
| Job log: `AccessDenied` on S3 (in MLflow's log) | The `mlflow` Pod Identity association is missing: rerun Chapter 10's `make platform-up`. |
| Job log: `403 ... Invalid Host header` | The job called MLflow by a name not in `MLFLOW_ALLOWED_HOSTS`. Use `http://mlflow`. |
| `No image recorded for 'mlflow'` | Run `make build` first. |

### REMEMBER IT

*The retrain job uploads model files, yet it has no AWS permissions at all. How do the files get
into S3? ([ADR 0003](docs/adr/0003-proxied-artifacts-and-db-secret.md))*

---

## Stage 4 — Harden it

**Goal:** a registry that survives restarts, a human sign-off before a new model serves
customers, alerts, backups, and one-command rollback.

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Reliable** | Registry in PostgreSQL on RDS (not a file on a pod); 7 days of backups (14 in prod); Multi-AZ in prod | `stage-4-harden/terraform/` |
| **Highly available** | 2 MLflow copies, spread across zones, PodDisruptionBudget | `stage-4-harden/mlflow/values.yaml` |
| **Secure** | DB password generated by Terraform, stored only in Secrets Manager, synced by External Secrets; DB reachable only from the VPC, TLS required; NetworkPolicy: only pods in `zero2ai` may call MLflow; no Ingress | same + [ADR 0003](docs/adr/0003-proxied-artifacts-and-db-secret.md) |
| **Controlled** | `PROMOTE_MODE=approve`: passing models become `candidate`; a person runs `make approve` | `stage-4-harden/retrain/values.yaml` |
| **Observable** | Alerts: `RetrainRejectedModel`, `RetrainNotRunning`, `MlflowDown`, each linked to the [runbook](docs/runbook.md) | `prometheusRule` in Stage 4 values |
| **Recoverable** | `make rollback` swaps champion and previous; point-in-time restore for the database | runbook |
| **Cost-efficient** | Smallest Graviton DB class, storage that grows only when needed, a weekly job (not a server) | [cost](docs/cost.md) |

### BUILD IT

**Do it by hand first.** `make db` and `make harden` run, in order (same terminal as Stage 3, so
`$CHART`, `$REG`, `$TAG` and `$ACCOUNT` are still set):

```bash
# 1. The database and its secret (Terraform state goes in Chapter 10's state bucket, key ch13/dev).
cd stage-4-harden/terraform
terraform init -backend-config="bucket=$(terraform -chdir=../../../chapter-10-kubernetes/terraform/backend output -raw state_bucket)" \
  -backend-config="key=ch13/dev/terraform.tfstate" -backend-config="region=us-east-1" \
  -backend-config="dynamodb_table=zero2ai-eks-terraform-locks" -backend-config="encrypt=true"
terraform apply -var environment=dev          # read the plan: RDS, a security group, one secret
cd ../..
# 2. MLflow on the database: one copy first (it creates the tables), then two.
helm upgrade --install mlflow $CHART -n zero2ai -f stage-2-cloud-ready/mlflow/values.yaml \
  -f stage-3-ship/aws/mlflow/values.yaml -f stage-4-harden/mlflow/values.yaml \
  --set image.repository=$REG/zero2ai-dev/mlflow --set image.tag=$TAG \
  --set env.MLFLOW_ARTIFACTS_DESTINATION=s3://zero2ai-eks-dev-mlflow-$ACCOUNT/artifacts \
  --set replicaCount=1 --set pdb.enabled=false --wait --atomic
helm upgrade --install mlflow $CHART -n zero2ai -f stage-2-cloud-ready/mlflow/values.yaml \
  -f stage-3-ship/aws/mlflow/values.yaml -f stage-4-harden/mlflow/values.yaml \
  --set image.repository=$REG/zero2ai-dev/mlflow --set image.tag=$TAG \
  --set env.MLFLOW_ARTIFACTS_DESTINATION=s3://zero2ai-eks-dev-mlflow-$ACCOUNT/artifacts --wait --atomic
# 3. The job, now asking for approval.
helm upgrade --install retrain $CHART -n zero2ai -f stage-2-cloud-ready/retrain/values.yaml \
  -f stage-3-ship/aws/retrain/values.yaml -f stage-4-harden/retrain/values.yaml \
  --set image.repository=$REG/zero2ai-dev/retrain --set image.tag=$TAG --set env.GIT_SHA=$TAG --wait --atomic
```

Next time, `make db` and `make harden` do all of this for you.

Then the human part (the registry is new and empty, so the first run makes a fresh v1):

```bash
make run WORLD=baseline    # "trigger": "bootstrap" → v1 champion
make run                   # storm → "decision": "awaiting_approval", "alias": "candidate", "version": "2"
make status-cloud          # champion v1, candidate v2
make approve VERSION=2     # a person signs off: v2 champion, v1 previous
make rollback              # changed your mind: v1 champion again, in one call
```

**You do: break it on purpose.** Delete the MLflow pods
(`kubectl -n zero2ai delete pod -l app.kubernetes.io/instance=mlflow`) and run `make status-cloud`
as soon as they're back. In Stage 3 that would have shown an **empty** registry. Why not now?

### CHECK IT

**Green result:** `"decision": "awaiting_approval"`, then `make approve` makes it champion, and the
registry survives the pod deletion.

### Clean up

```bash
make down
make down-db                                     # the database keeps billing otherwise
cd ../chapter-10-kubernetes && make platform-down
```

### Stuck?

| You see | Fix |
|---|---|
| `No database secret yet` | Run `make db` first (about 10 minutes). |
| MLflow pods `CreateContainerConfigError` | The ExternalSecret hasn't synced: `kubectl -n zero2ai describe externalsecret mlflow`. |
| `make approve`: `v2 is not the candidate` | Only the current candidate can be approved. `make status-cloud` shows which one it is. |
| `RetrainRejectedModel` keeps firing | It counts failed Jobs. Read why (runbook), then delete the failed Jobs. |

### REMEMBER IT

*Name the three labels in the registry and what each one is for. Which one does Chapter 14 deploy?*

---

## Break it, then fix it

Set the bar too high, on purpose:

```bash
make strict
make status
```

**You should see** `"decision": "rejected"`, and the gate that said no. Then `status` shows the same champion as before.

**A rejected model isn't a broken system.** It's the gate doing its job, and customers keep the model that
already works.

## Lab

**Your job:** make it yours.

1. **Your own storm.** Add a third world to `data.py` (fraud moves to weekends, say). Which
   feature does PSI flag? Does the challenger pass the gates?
2. **A fairer race.** Add a gate on precision vs the champion, so a new model can't buy recall
   with a flood of false alarms. Write the test first.
3. **Real data.** Export 5,000 labelled rows to CSV and run with `CURRENT_DATA=/path/file.csv`
   (mount it into the job). What would you need to change for Parquet files in S3?

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make storm` | `"decision": "promoted"`, `"previous": "1"` |
| 2 | `make check` | `Stage 2 checks: GREEN` |
| 3 | `make run` | the job's audit line in the cloud; model files under `s3://<bucket>/artifacts` |
| 4 | `make run` after `make harden` | `"decision": "awaiting_approval"`, then `make approve` works |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `PG_PASSWORD ... run make local first` | Run `make local`: it writes `stage-1-local/.env`. |
| `"decision": "error"` with `Connection refused` | MLflow isn't up yet: `docker compose -f stage-1-local/docker-compose.yml ps`. |
| `No database secret yet` (Stage 4) | Run `make db` first (about 10 minutes). |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Nothing crashed. How did the station know something was wrong?
2. What must a new model do before it serves customers?

<details><summary>Answers</summary>

1. PSI, the drift number. The new data didn't look like the old data.
2. Pass every gate, and beat the champion on the same rows.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "A model gets worse without breaking when..."

## What you just learned

- **Data drift** and measuring it with **PSI**, against the champion's own training data.
- **Continuous training** as a scheduled, single-run job with meaningful exit codes.
- A **model registry** with **aliases**: champion, candidate, previous; promotion and rollback as
  one call.
- **Promotion gates** and **champion/challenger** on the same rows; **lineage** on every version.
- Safe ML infrastructure: proxied artifacts, no public MLflow, a DB password nobody sees, backups.

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) · [cost](docs/cost.md)

## Your win

**Your model keeps up with the world, safely.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 14: The Test Kitchen (Progressive Delivery)](../chapter-14-deployment/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
