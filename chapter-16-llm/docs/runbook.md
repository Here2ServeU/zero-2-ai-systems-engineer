# Chapter 16 Runbook

## Is the gateway healthy?
```bash
kubectl -n zero2ai get pods -l app.kubernetes.io/instance=llm-api
make test                                     # one question through a tunnel + the counters
kubectl -n zero2ai logs deploy/llm-api --tail=20   # one JSON line per request, no prompts
```

## LLMGatewayErrors
More than 5% of calls fail at the provider (`provider_error`, `timeout`).
1. Look at `upstream` in the logs: `401/403` = the key is wrong or revoked; `429` = rate limit or
   quota; `5xx`/`529` = the provider is having a bad day (check its status page).
2. Key problem: put a new key (`put-llm-secret.sh`), wait for External Secrets (up to 1 hour, or
   `kubectl -n zero2ai annotate externalsecret llm-api force-sync=$(date +%s) --overwrite`), then
   `kubectl -n zero2ai rollout restart deploy/llm-api` (env vars are read at start).
3. Provider outage: switch provider: `make harden PROVIDER=openai` (its key must be in the secret).

## LLMGatewaySlow
p95 above 20 s. Usually the provider. Check `llm_retries_total`: many retries mean throttling.
Lower `MAX_OUTPUT_TOKENS` (long answers are slow) or use a smaller model (`LLM_MODEL`).

## LLMSpendHigh
More than $5* in an hour (from the `PRICE_*` settings, an estimate). Find who: callers' request
IDs in their logs; `sum by (outcome) (rate(llm_requests_total[5m]))`. Stop the bleeding by
scaling the caller to 0, or `kubectl -n zero2ai scale deploy/llm-api --replicas=0` (every AI
feature stops). Chapter 18 adds per-user budgets so this alert rarely fires.

## LLMGatewayNotConfigured
Requests arrive but the pod has no key. `kubectl -n zero2ai get externalsecret llm-api` (synced?),
`kubectl -n zero2ai get secret llm-api-secrets` (exists?). Then restart the deployment.
