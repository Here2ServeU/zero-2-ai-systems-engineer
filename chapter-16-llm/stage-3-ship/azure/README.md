# Stage 3 (Azure alternative): the translator's desk on AKS

The gateway is a plain container, so it runs on AKS unchanged. What changes is where the key lives
and, if you like, which LLM service answers.

| Idea | AWS (main path) | Azure |
|---|---|---|
| Image | ECR (`llm-api`) | ACR from Chapter 10's Azure stage |
| Provider key | Secrets Manager → External Secrets | **Key Vault** → External Secrets (`provider: azurekv`) with Workload Identity |
| Managed LLM instead of a public API | Amazon Bedrock | **Azure AI Foundry / Azure OpenAI**: no key at all with Managed Identity (needs an adapter for its endpoint) |
| Keep it private | no Ingress + NetworkPolicy | same |

```bash
ACR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/azure output -raw acr_login_server)
az acr login --name "${ACR%%.*}"
docker buildx build --platform linux/amd64 -t "$ACR/llm-api:ch16" --push ../../app
# Free first: the practice provider needs no key.
helm upgrade --install llm-api ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai --create-namespace \
  -f ../../stage-2-cloud-ready/values.yaml --set image.repository="$ACR/llm-api" --set image.tag=ch16 --wait
kubectl -n zero2ai port-forward svc/llm-api 8016:80 &
curl -s -X POST localhost:8016/v1/chat -H 'Content-Type: application/json' -d '{"question":"hi"}'
```

For a real provider, store the key in Key Vault and point an ExternalSecret at it (same chart
values as AWS: `externalSecret.enabled=true`, `externalSecret.keys[0]=ANTHROPIC_API_KEY`, with a
SecretStore for Azure Key Vault instead of AWS).
