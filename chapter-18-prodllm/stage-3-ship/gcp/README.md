# Stage 3 (Google Cloud alternative): the open-for-business sign on GKE

Same chart, same images. Public entrance, shared store and secrets change.

| Idea | AWS (main path) | Google Cloud |
|---|---|---|
| Public entrance | ALB limited to your IPs | GKE Ingress / Gateway + **Cloud Armor** (IP rules, rate limits) |
| Callers' key hashes | Secrets Manager → External Secrets | Secret Manager → External Secrets |
| Shared budgets/cache | ElastiCache for Valkey | **Memorystore for Valkey** |
| Managed alternative to the front door | API Gateway + Bedrock Guardrails | **Apigee** (API keys, quotas, LLM token policies) + Model Armor |
| Releases | Argo Rollouts | Argo Rollouts (same files) |

```bash
AR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/gcp output -raw registry)
gcloud auth configure-docker "${AR%%/*}" --quiet
docker buildx build --platform linux/amd64 -t "$AR/prod-llm:ch18" --push ../../app
TABLE=$(cd ../../app && python3 -m frontdoor.keys ../stage-1-local/keys.txt alice:20000 bob:600 carol:20000)
kubectl -n zero2ai create secret generic prod-llm-keys --from-literal=API_KEYS_JSON="$TABLE"
helm upgrade --install prod-llm ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f ../../stage-2-cloud-ready/values.yaml --set image.repository="$AR/prod-llm" --set image.tag=ch18 \
  --set 'envFromSecrets[0]=prod-llm-keys' --set serviceMonitor.enabled=false --wait
```

Deploy Chapters 16 and 17 first (their GCP guides).
