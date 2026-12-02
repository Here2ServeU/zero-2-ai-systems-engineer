# Stage 3 (Azure alternative): the test kitchen on AKS

Argo Rollouts is plain Kubernetes, so the controller, the Rollout files and the chart run on AKS
unchanged. Two things differ: where the image lives, and where Stage 4's analysis reads its numbers.

| Idea | AWS (main path) | Azure |
|---|---|---|
| Image | ECR (`metrics-api` from Chapter 11) | ACR from Chapter 10's Azure stage |
| Traffic split | Pod count behind the ALB (Ingress) | Pod count behind the Application Gateway / NGINX ingress; or exact % with Argo's NGINX or SMI traffic routing |
| Stage 4 numbers | In-cluster Prometheus | In-cluster Prometheus (`kube-prometheus-stack`), or Azure Monitor managed Prometheus via Argo's `web` metric provider with a bearer token |
| Managed alternative | CodeDeploy (ECS/Lambda) | Azure Container Apps revisions with traffic split; Azure Deployment Environments |

```bash
ACR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/azure output -raw acr_login_server)
az acr login --name "${ACR%%.*}"
docker buildx build --platform linux/amd64 -t "$ACR/metrics-api:ch14" --push ../../../chapter-11-monitoring/app

helm upgrade --install argo-rollouts argo-rollouts --repo https://argoproj.github.io/argo-helm \
  --version 2.43.12 -n argo-rollouts --create-namespace -f ../aws/rollouts-values.yaml --wait
CHART=../../../chapter-10-kubernetes/helm/zero2ai-app
helm upgrade --install fraud-live "$CHART" -n zero2ai -f ../../stage-2-cloud-ready/values.yaml \
  --set image.repository="$ACR/metrics-api" --set image.tag=ch14 --set env.APP_VERSION=v1 --wait
kubectl -n zero2ai apply -f ../../stage-2-cloud-ready/rollout.yaml
kubectl argo rollouts -n zero2ai status fraud-live

# A new version: change the recipe, then promote step by step.
helm upgrade fraud-live "$CHART" -n zero2ai --reuse-values --set env.APP_VERSION=v2 --wait
kubectl argo rollouts -n zero2ai get rollout fraud-live --watch
```

Without `kube-prometheus-stack` on AKS, Stage 4's `serviceMonitor` and the analysis template have
nothing to talk to: install it first (the same chart the AWS platform uses), then apply
`../../stage-4-harden/analysis-template.yaml` and `../../stage-4-harden/rollout.yaml`.
