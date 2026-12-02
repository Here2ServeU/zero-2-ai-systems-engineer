# Stage 3 (Google Cloud alternative): the test kitchen on GKE

Same controller, same Rollout files, same chart. Images come from Artifact Registry; Stage 4's
analysis needs a Prometheus it can query.

| Idea | AWS (main path) | Google Cloud |
|---|---|---|
| Image | ECR | Artifact Registry from Chapter 10's GCP stage |
| Traffic split | Pod count behind the ALB | Pod count behind the GKE Ingress; or exact % with Gateway API (Argo's Gateway API plugin) |
| Stage 4 numbers | In-cluster Prometheus | Google Managed Prometheus: point the analysis `address` at a GMP frontend (`gke-gmp-system` or the `frontend` deployment from Google's docs); PodMonitoring instead of ServiceMonitor |
| Managed alternative | CodeDeploy | Cloud Deploy canary for GKE / Cloud Run |

```bash
AR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/gcp output -raw registry)
gcloud auth configure-docker "${AR%%/*}" --quiet
docker buildx build --platform linux/amd64 -t "$AR/metrics-api:ch14" --push ../../../chapter-11-monitoring/app

helm upgrade --install argo-rollouts argo-rollouts --repo https://argoproj.github.io/argo-helm \
  --version 2.43.12 -n argo-rollouts --create-namespace -f ../aws/rollouts-values.yaml \
  --set controller.metrics.serviceMonitor.enabled=false --wait
CHART=../../../chapter-10-kubernetes/helm/zero2ai-app
helm upgrade --install fraud-live "$CHART" -n zero2ai -f ../../stage-2-cloud-ready/values.yaml \
  --set image.repository="$AR/metrics-api" --set image.tag=ch14 --set env.APP_VERSION=v1 \
  --set serviceMonitor.enabled=false --wait
kubectl -n zero2ai apply -f ../../stage-2-cloud-ready/rollout.yaml
helm upgrade fraud-live "$CHART" -n zero2ai --reuse-values --set env.APP_VERSION=v2 --wait
kubectl argo rollouts -n zero2ai get rollout fraud-live --watch
```

GKE Autopilot has no ServiceMonitor CRD unless you install the Prometheus Operator, hence
`serviceMonitor.enabled=false` above. With Managed Prometheus, add a `PodMonitoring` that scrapes
port `http` and keeps the `role` label (`targetLabels.fromPod: [{from: role}]`).
