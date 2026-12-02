# Stage 3 (Azure alternative): the open-for-business sign on AKS

All three services are plain containers and run on AKS with the same chart. The cloud-specific
parts are the public entrance, the shared store and where the secrets live.

| Idea | AWS (main path) | Azure |
|---|---|---|
| Public entrance | ALB (Ingress) limited to your IPs | Application Gateway for Containers or Front Door + WAF |
| Callers' key hashes | Secrets Manager → External Secrets | Key Vault → External Secrets |
| Shared budgets/cache | ElastiCache for Valkey | **Azure Managed Redis** (TLS, Entra ID or access key) |
| Managed alternative to the front door | API Gateway usage plans + Bedrock Guardrails | **Azure API Management** (AI gateway policies: token limits, semantic cache) + Azure AI Content Safety |
| Releases | Argo Rollouts | Argo Rollouts (same files) |

```bash
ACR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/azure output -raw acr_login_server)
az acr login --name "${ACR%%.*}"
docker buildx build --platform linux/amd64 -t "$ACR/prod-llm:ch18" --push ../../app
# Keys: make them locally, keep the hashes in a Kubernetes Secret (or Key Vault + External Secrets).
TABLE=$(cd ../../app && python3 -m frontdoor.keys ../stage-1-local/keys.txt alice:20000 bob:600 carol:20000)
kubectl -n zero2ai create secret generic prod-llm-keys --from-literal=API_KEYS_JSON="$TABLE"
helm upgrade --install prod-llm ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f ../../stage-2-cloud-ready/values.yaml --set image.repository="$ACR/prod-llm" --set image.tag=ch18 \
  --set 'envFromSecrets[0]=prod-llm-keys' --wait
```

Deploy Chapters 16 and 17 first (their Azure guides). For a public address, add an Ingress for
your AKS ingress controller with the same values (`ingress.enabled=true`, `ingress.className=...`).
