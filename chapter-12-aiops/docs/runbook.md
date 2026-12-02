# Chapter 12 Runbook

## Stop the guard right now
```bash
kubectl -n zero2ai create configmap aiops-control --from-literal=paused=true   # or: make pause
```
It keeps watching and reporting; it stops changing anything. Undo: `make resume`.

## What did the guard do, and why?
```bash
kubectl -n zero2ai get events --field-selector involvedObject.name=metrics-api | grep -i aiops
kubectl -n zero2ai logs job/$(kubectl -n zero2ai get jobs -o name | grep aiops | tail -1 | cut -d/ -f2)
kubectl -n zero2ai get hpa metrics-api -o jsonpath='{.metadata.annotations.aiops\.zero2ai\.io/last-action}'
```

## AIOpsWatcherFailing
Runs are failing. `kubectl -n zero2ai logs job/<failed-job>`:
- `cannot read Prometheus` → is it up? `kubectl -n monitoring get pods`. Is `PROMETHEUS_URL` right?
- `HTTP 403` in a patch → RBAC doesn't allow it (the guard tried something outside its box: good).
  Check `kubectl -n zero2ai describe role aiops`.

## AIOpsWatcherNotRunning
No run for 15 minutes. `kubectl -n zero2ai get cronjob aiops` (suspended? wrong schedule?) and
`kubectl -n zero2ai get jobs` (a run stuck, blocking the next because of `Forbid`?). Delete a
stuck job: `kubectl -n zero2ai delete job <name>`.

## It proposed scaling above the approval line
That's a human's decision. Look at the dashboard (Chapter 11). If more copies are right:
`kubectl -n zero2ai patch hpa metrics-api -p '{"spec":{"minReplicas":5}}'`, and raise `maxReplicas`
in Chapter 11's values for the next release.
