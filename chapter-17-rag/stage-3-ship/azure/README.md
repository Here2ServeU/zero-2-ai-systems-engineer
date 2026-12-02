# Stage 3 (Azure alternative): the library on AKS

The library is a plain container (index inside), so it runs on AKS unchanged next to Chapter 16's
gateway. For bigger libraries, Azure has managed pieces for each step.

| Idea | AWS (main path) | Azure |
|---|---|---|
| Image | ECR (`rag-api`) | ACR |
| Index | inside the image | inside the image, or **Azure AI Search** (vector + keyword "hybrid" search) |
| Embeddings | hashing / fastembed in the pod | the same, or Azure OpenAI embeddings |
| Managed RAG | Bedrock Knowledge Bases | Azure AI Search + "On your data" in Azure AI Foundry |

```bash
ACR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/azure output -raw acr_login_server)
az acr login --name "${ACR%%.*}"
docker buildx build --platform linux/amd64 -t "$ACR/rag-api:ch17" --push ../../app
helm upgrade --install rag-api ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f ../../stage-2-cloud-ready/values.yaml --set image.repository="$ACR/rag-api" --set image.tag=ch17 --wait
kubectl -n zero2ai port-forward svc/rag-api 8017:80 &
curl -s -X POST localhost:8017/ask -H 'Content-Type: application/json' -d '{"question":"How fast must we file a SAR?"}'
```

Deploy Chapter 16's gateway first (its Azure guide), so `http://llm-api` answers.
