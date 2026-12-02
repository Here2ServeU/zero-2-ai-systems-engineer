# Chapter 17 Runbook

## Which books is it using?
```bash
kubectl -n zero2ai port-forward svc/rag-api 8017:80 &
curl -s localhost:8017/ready          # passages, embedder, fingerprint (changes when the books change)
```

## RagGatewayErrors
More than 5% of questions fail because Chapter 16's gateway didn't answer.
`kubectl -n zero2ai get pods -l app.kubernetes.io/instance=llm-api`, then Chapter 16's runbook.
The library's logs show `"outcome": "error"` and the gateway's HTTP status; the request ID is the
same in both apps' logs.

## RagRefusingTooMuch
More than 30% "I don't know" for an hour. Either people ask about things the books don't cover
(add a book), or they use words the search doesn't match (add the questions to
`eval/golden.yaml`, then a thesaurus entry or `EMBEDDER=fastembed`). Look at
`rag_retrieval_top_score` in Prometheus: many scores just below 0.08 point at the second cause.

## A policy changed
Edit the file in `app/corpus/`, run `make eval` (it must still pass), commit, and release the new
image (Chapters 09 and 14). The old image keeps answering from the old books until the new one is
promoted, and rolling back the image rolls back the books.
