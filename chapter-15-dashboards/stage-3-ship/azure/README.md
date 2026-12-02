# Stage 3 (Azure alternative): the control room on AKS

The dashboards are plain JSON and the ConfigMaps plain Kubernetes, so the same files work. What
changes is which Grafana loads them and which Prometheus it reads.

| Idea | AWS (main path) | Azure |
|---|---|---|
| Grafana | kube-prometheus-stack on EKS (sidecar loads labelled ConfigMaps) | **Azure Managed Grafana**, or the same kube-prometheus-stack on AKS |
| Prometheus | in-cluster | Azure Monitor managed Prometheus (workspace), or in-cluster |
| Dashboards as code | `kubectl apply -k stage-2-cloud-ready` | Managed Grafana: `az grafana dashboard create --definition @control-room.json` (or Terraform `azurerm_dashboard_grafana` + the Grafana provider) |
| Cost data | OpenCost with AWS list prices | OpenCost with Azure prices, or **Azure Cost Management** exports |
| Who may look | Platform ALB (your IPs) + Grafana login | Microsoft Entra ID sign-in; roles Grafana Viewer / Editor / Admin |

```bash
# Option A: the same stack as AWS (portable): install kube-prometheus-stack on AKS, then
kubectl apply -k ../../stage-2-cloud-ready

# Option B: Azure Managed Grafana (Entra ID sign-in, no Grafana pods to run)
RG=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/azure output -raw resource_group)
az grafana create -g "$RG" -n zero2ai-grafana
for f in ../../stage-2-cloud-ready/dashboards/*.json; do
  az grafana dashboard create -g "$RG" -n zero2ai-grafana --definition "@$f" --overwrite true
done
```

With option B, add the Azure Monitor workspace as a Prometheus data source in Managed Grafana and
choose it in the dashboards' **Data source** picker; the queries don't change. The **Releases** and
**Robots** rows need kube-state-metrics and Argo Rollouts' metrics in that workspace.
