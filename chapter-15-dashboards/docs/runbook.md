# Chapter 15 Runbook

## The control room shows "No data"
1. Is the right fraud API picked? Top of the dashboard: **Fraud API** = `metrics-api` and/or `fraud-live`.
2. Is it scraped? Prometheus → Status → Targets, or `up{job=~"metrics-api|fraud-live"}`.
3. Only **Releases** / **Robots** empty? Those need Argo Rollouts (Chapter 14) and CronJobs
   (Chapters 12–13) on the cluster; on a laptop they're always empty.

## A dashboard change doesn't show up
Dashboards come from Git. Edit `app/control_room/dashboards.py`, `make dashboards`, then
`make ship` (cluster) or restart Grafana (laptop: `docker compose -f stage-1-local/docker-compose.yml restart grafana`).
On the cluster, the sidecar picks up ConfigMap changes in under a minute:
`kubectl -n monitoring logs deploy/kube-prometheus-stack-grafana -c grafana-sc-dashboard --tail=20`.

## ReleaseAborted
Argo Rollouts aborted a release (Chapter 14): customers are already back on the stable version.
Look at the **Releases** row (errors: stable vs canary), then Chapter 14's runbook. Put the recipe
back with `make undo` in `chapter-14-deployment`.

## ClusterCpuNearlyFull
More than 85% of allocatable CPU is booked for 15 minutes; new pods will wait for the Cluster
Autoscaler (or forever, at its max). Check the **Platform & Cost** dashboard:
- one namespace growing → was a release or an autoscaler too generous?
- **Booked but idle CPU** high → lower `resources.requests` in that app's values.
- genuinely busy → raise the node group's max size (Chapter 10 Terraform).

## ControlRoomBlind
No fraud API is scraped: the control room can't see customers. `kubectl -n zero2ai get pods`;
`kubectl -n zero2ai get servicemonitor`; Prometheus → Status → Targets.

## OpenCost row is empty (Stage 4)
`kubectl -n opencost get pods`; `kubectl -n opencost logs deploy/opencost --tail=50`. It needs
~10 minutes after install, and it reads Prometheus at
`kube-prometheus-stack-prometheus.monitoring:9090`.
