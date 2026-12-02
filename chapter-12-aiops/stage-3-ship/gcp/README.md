# Stage 3 (Google Cloud alternative): the night guard on GKE

The guard is plain Kubernetes (a CronJob + RBAC), so it runs on GKE Autopilot unchanged.

| Idea | AWS (main path) | Google Cloud |
|---|---|---|
| Image | ECR | Artifact Registry from Chapter 10's GCP stage |
| Metrics | In-cluster Prometheus | Managed Service for Prometheus **frontend** (a small proxy that speaks the Prometheus API) |
| Auth to metrics | none (in-cluster) | Workload Identity: the frontend's service account needs `roles/monitoring.viewer` |

```bash
REG=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/gcp output -raw registry)
docker buildx build --platform linux/amd64 -t "$REG/aiops:ch12" --push ../../app
# Deploy the GMP frontend (see Google's "Query using Grafana" guide), then:
helm upgrade --install aiops ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f ../../stage-2-cloud-ready/values.yaml --set image.repository="$REG/aiops" --set image.tag=ch12 \
  --set env.PROMETHEUS_URL=http://frontend.zero2ai:9090
```

GMP exposes `container_cpu_usage_seconds_total` and kube-state-metrics only if you enable
kubelet/cAdvisor and kube-state-metrics collection in the cluster's managed collection settings.
