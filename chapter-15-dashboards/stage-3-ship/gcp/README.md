# Stage 3 (Google Cloud alternative): the control room on GKE

Same JSON, same ConfigMaps. Grafana either runs in the cluster (as on AWS) or you use Cloud
Monitoring's own dashboards, which also speak PromQL.

| Idea | AWS (main path) | Google Cloud |
|---|---|---|
| Grafana | kube-prometheus-stack on EKS | kube-prometheus-stack on GKE, or Grafana pointed at Google Managed Prometheus |
| Prometheus | in-cluster | **Google Managed Prometheus** (query through its frontend, or Cloud Monitoring's PromQL) |
| Dashboards as code | `kubectl apply -k stage-2-cloud-ready` | the same; or Cloud Monitoring dashboards via `gcloud monitoring dashboards create --config-from-file` |
| Cost data | OpenCost with AWS list prices | OpenCost with GCP prices, or **Cloud Billing export to BigQuery** |
| Who may look | Platform ALB (your IPs) + Grafana login | Google sign-in through IAP in front of Grafana |

```bash
# The same stack as AWS (portable): install kube-prometheus-stack on GKE, then
kubectl apply -k ../../stage-2-cloud-ready
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3015:80
```

To read Google Managed Prometheus instead, deploy Google's Prometheus **frontend** (it signs
queries with Workload Identity) and add it as a Prometheus data source at
`http://frontend.<namespace>.svc:9090`; pick it in the dashboards' **Data source** picker.
