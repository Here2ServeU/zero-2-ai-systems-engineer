# Chapter 13 Runbook

## Which model is serving, and why?
```bash
make status-cloud          # champion / candidate / previous, with recall, data and code IDs
make ui-cloud              # then open http://localhost:5013 > Experiments > fraud-retraining
```
Each run has a `decision` tag (`promoted`, `no_drift`, `rejected`, `awaiting_approval`) and two
files: `drift_report.json` (PSI per feature) and `gates.json` (every gate, passed or not, and why).

## Roll back the model right now
```bash
make rollback              # champion <-> previous; instant, copies nothing
```
Then redeploy the API so it picks up the champion (Chapter 14).

## RetrainRejectedModel
A run exited with code 2 (a gate said no) or 1 (an error). The old champion is still serving:
customers are safe. Read the last line of the job log:
```bash
kubectl -n zero2ai logs job/$(kubectl -n zero2ai get jobs -o name | grep retrain | tail -1 | cut -d/ -f2) | tail -1
```
- `"decision": "rejected"`: the `reason` names the gate. `labels_look_sane` or `enough_rows` means
  the data export is broken: fix the data, not the model. `recall_floor` or `beats_champion` means
  the new data doesn't teach a better model: talk to the fraud team before lowering any bar.
- `"decision": "error"`: usually MLflow is unreachable (see MlflowDown) or the data source is wrong.

Failed jobs stay listed (and the alert keeps firing) until they are cleaned up:
`kubectl -n zero2ai delete jobs -l app.kubernetes.io/instance=retrain --field-selector status.successful=0`.

## RetrainNotRunning
No successful run for 8 days. `kubectl -n zero2ai get cronjob retrain` (suspended?) and
`kubectl -n zero2ai get jobs` (a stuck run blocks the next one because of `Forbid`).

## MlflowDown
```bash
kubectl -n zero2ai get pods -l app.kubernetes.io/instance=mlflow
kubectl -n zero2ai logs deploy/mlflow --tail=50
kubectl -n zero2ai get externalsecret mlflow     # Stage 4: did the database secret sync?
```
- `could not connect to server` → the database: `aws rds describe-db-instances --db-instance-identifier zero2ai-mlflow-dev`.
- `AccessDenied` on S3 → Pod Identity: `aws eks list-pod-identity-associations --cluster-name zero2ai-eks-dev`.
- `Invalid Host header` (HTTP 403) → a caller uses a name that isn't in `MLFLOW_ALLOWED_HOSTS`.

## Restore the registry database
RDS keeps automatic backups (7 days in dev, 14 in prod). Restore to a point in time as a **new**
instance, then point the secret at it:
```bash
aws rds restore-db-instance-to-point-in-time --source-db-instance-identifier zero2ai-mlflow-dev \
  --target-db-instance-identifier zero2ai-mlflow-dev-restored --restore-time 2026-01-05T02:30:00Z
```
Update `MLFLOW_BACKEND_STORE_URI` in the `zero2ai/dev/mlflow-db` secret with the new host, then
`kubectl -n zero2ai rollout restart deploy/mlflow`.
