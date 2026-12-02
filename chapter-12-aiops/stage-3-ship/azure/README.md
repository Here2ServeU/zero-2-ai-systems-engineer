# Stage 3 (Azure alternative): the night guard on AKS

The guard is plain Kubernetes (a CronJob + RBAC), so it runs on AKS unchanged. Only two things
differ: where the image lives, and where the numbers come from.

| Idea | AWS (main path) | Azure |
|---|---|---|
| Image | ECR | ACR from Chapter 10's Azure stage |
| Metrics | In-cluster Prometheus (`PROMETHEUS_URL`) | Azure Monitor workspace's Prometheus query endpoint |
| Auth to metrics | none (in-cluster) | Workload Identity + `Monitoring Data Reader` on the workspace |
| Audit trail | Kubernetes Events + JSON logs | same, plus Container Insights if enabled |

```bash
ACR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/azure output -raw acr_login_server)
az acr login --name "${ACR%%.*}"
docker buildx build --platform linux/amd64 -t "$ACR/aiops:ch12" --push ../../app
helm upgrade --install aiops ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f ../../stage-2-cloud-ready/values.yaml --set image.repository="$ACR/aiops" --set image.tag=ch12 \
  --set env.PROMETHEUS_URL=http://<a-prometheus-you-can-reach>:9090
```

The Azure Monitor query endpoint needs a bearer token. The simplest course-sized option is to
install the community `kube-prometheus-stack` chart on AKS (as the AWS platform does), and keep
`PROMETHEUS_URL` pointing inside the cluster.
