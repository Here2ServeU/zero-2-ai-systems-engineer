# Stage 3 (Google Cloud alternative): the library on GKE

Same image, same chart, next to Chapter 16's gateway.

| Idea | AWS (main path) | Google Cloud |
|---|---|---|
| Image | ECR (`rag-api`) | Artifact Registry |
| Index | inside the image | inside the image, or **Vertex AI Vector Search** / AlloyDB with pgvector |
| Embeddings | hashing / fastembed in the pod | the same, or Vertex AI text embeddings |
| Managed RAG | Bedrock Knowledge Bases | Vertex AI RAG Engine / Vertex AI Search |

```bash
AR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/gcp output -raw registry)
gcloud auth configure-docker "${AR%%/*}" --quiet
docker buildx build --platform linux/amd64 -t "$AR/rag-api:ch17" --push ../../app
helm upgrade --install rag-api ../../../chapter-10-kubernetes/helm/zero2ai-app -n zero2ai \
  -f ../../stage-2-cloud-ready/values.yaml --set image.repository="$AR/rag-api" --set image.tag=ch17 \
  --set serviceMonitor.enabled=false --wait
kubectl -n zero2ai port-forward svc/rag-api 8017:80 &
curl -s -X POST localhost:8017/ask -H 'Content-Type: application/json' -d '{"question":"How fast must we file a SAR?"}'
```
