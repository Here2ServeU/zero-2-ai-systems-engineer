# Stage 3 (Google Cloud alternative): the translator's desk on GKE

Same image, same chart. The key lives in Secret Manager; or skip keys entirely with Vertex AI.

| Idea | AWS (main path) | Google Cloud |
|---|---|---|
| Image | ECR (`llm-api`) | Artifact Registry from Chapter 10's GCP stage |
| Provider key | Secrets Manager → External Secrets | **Secret Manager** → External Secrets (`provider: gcpsm`) with Workload Identity |
| Managed LLM | Amazon Bedrock | **Vertex AI** (Gemini and partner models): Workload Identity instead of a key (needs an adapter for its endpoint) |
| Keep it private | no Ingress + NetworkPolicy | same (GKE Dataplane V2 enforces NetworkPolicy) |

```bash
AR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/gcp output -raw registry)
gcloud auth configure-docker "${AR%%/*}" --quiet
docker buildx build --platform linux/amd64 -t "$AR/llm-api:ch16" --push ../../app
helm upgrade --install llm-api ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai --create-namespace \
  -f ../../stage-2-cloud-ready/values.yaml --set image.repository="$AR/llm-api" --set image.tag=ch16 \
  --set serviceMonitor.enabled=false --wait
kubectl -n zero2ai port-forward svc/llm-api 8016:80 &
curl -s -X POST localhost:8016/v1/chat -H 'Content-Type: application/json' -d '{"question":"hi"}'
```

To use Gemini through its public API, store `GEMINI_API_KEY` in Secret Manager, sync it with
External Secrets, and set `env.LLM_PROVIDER=gemini`.
