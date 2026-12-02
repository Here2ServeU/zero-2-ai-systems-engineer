# Stage 3 (Google Cloud alternative): the health monitor on GKE

Use the GKE Autopilot cluster and registry from [Chapter 10, Stage 3 (GCP)](../../../chapter-10-kubernetes/stage-3-ship/gcp).
Autopilot already runs **Google Cloud Managed Service for Prometheus** (managed collection is on
by default).

| Idea | AWS (main path) | Google Cloud |
|---|---|---|
| Prometheus | kube-prometheus-stack in the cluster | **Managed Service for Prometheus** (Monarch storage) |
| "Scrape this app" | `ServiceMonitor` | `PodMonitoring` (`monitoring.googleapis.com/v1`) |
| Alert rules | `PrometheusRule` | `Rules` (`monitoring.googleapis.com/v1`), same rule format |
| Dashboards | Grafana in the cluster | Cloud Monitoring dashboards (PromQL) or Grafana |
| Traces | OTLP → Jaeger / ADOT → X-Ray | OTLP → Cloud Trace |

## Steps (about 10 minutes*)

```bash
REG=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/gcp output -raw registry)
docker buildx build --platform linux/amd64 -t "$REG/metrics-api:ch11" --push ../../app

helm upgrade --install metrics-api ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai --create-namespace \
  -f ../../stage-2-cloud-ready/values.yaml --set serviceMonitor.enabled=false \
  --set image.repository="$REG/metrics-api" --set image.tag=ch11 --wait

kubectl apply -f podmonitoring.yaml
# The SAME SLO rules, converted to a GMP "Rules" resource:
python3 ../../stage-2-cloud-ready/render_rules.py --gmp | kubectl apply -f -
```

Then **Cloud Monitoring → Metrics explorer → PromQL**:
`sum by (status) (rate(http_requests_total{job="metrics-api"}[5m]))`.

> In GMP the `job` label is the PodMonitoring's name, so it's `metrics-api` here too, and the rules
> match without changes.

**Clean up:** `helm uninstall metrics-api -n zero2ai`, then `make down CLOUD=gcp` in Chapter 10.
