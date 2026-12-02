# Stage 3 (Azure alternative): the health monitor on AKS

Use the AKS cluster and registry from [Chapter 10, Stage 3 (Azure)](../../../chapter-10-kubernetes/stage-3-ship/azure).

| Idea | AWS (main path) | Azure |
|---|---|---|
| Prometheus | kube-prometheus-stack in the cluster (platform add-on) | **Azure Monitor managed service for Prometheus** (Azure runs the storage) |
| "Scrape this app" | `ServiceMonitor` (`monitoring.coreos.com/v1`) | `ServiceMonitor` from `azmonitoring.coreos.com/v1` |
| Alert rules | `PrometheusRule` | Prometheus rule groups (Azure resource) |
| Dashboards | Grafana in the cluster | Azure Managed Grafana |
| Traces | OTLP → Jaeger / ADOT → X-Ray | OTLP → Azure Monitor Application Insights |

## Steps (about 15 minutes*)

```bash
# 1. Turn on managed Prometheus for the cluster (creates an Azure Monitor workspace).
az aks update --resource-group zero2ai-ch10-dev-rg --name zero2ai-ch10-dev-aks --enable-azure-monitor-metrics

# 2. Build and push this chapter's image to the Chapter 10 registry.
ACR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/azure output -raw acr_login_server)
az acr login --name "${ACR%%.*}"
docker buildx build --platform linux/amd64 -t "$ACR/metrics-api:ch11" --push ../../app

# 3. Install with the shared chart (no Prometheus Operator CRDs on AKS, so ServiceMonitor off).
helm upgrade --install metrics-api ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai --create-namespace \
  -f ../../stage-2-cloud-ready/values.yaml --set serviceMonitor.enabled=false \
  --set image.repository="$ACR/metrics-api" --set image.tag=ch11 --wait

# 4. Tell the managed collector to scrape it.
kubectl apply -f servicemonitor.yaml
```

Then open **Azure Monitor workspace → Prometheus explorer** and run
`sum by (status) (rate(http_requests_total{job="metrics-api"}[5m]))`.

**SLO alerts:** create a Prometheus rule group from the same expressions in
`../../stage-2-cloud-ready/slo-rules.yaml` (portal: *Azure Monitor workspace → Rule groups*, or
`az alerts-management prometheus-rule-group create`).

**Clean up:** `helm uninstall metrics-api -n zero2ai`, then `make down CLOUD=azure` in Chapter 10.
