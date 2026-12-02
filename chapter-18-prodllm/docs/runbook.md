# Chapter 18 Runbook: the assistant

## Follow one question through every hop
Every answer carries `request_id`. Search all three logs for it:
```bash
for app in prod-llm rag-api llm-api; do kubectl -n zero2ai logs -l app.kubernetes.io/instance=$app --tail=500 | grep <request_id>; done
```
No log contains the question or the answer (by design); they show outcome, timing and tokens.

## AssistantErrorBudgetFastBurn / AssistantErrorBudgetSlowBurn
More of our requests fail than the 99% SLO allows. Find the hop:
1. The **Zero2AI Assistant** dashboard, row "Front door -> library -> desk -> robot".
2. `upstream_error`/`timeout` at the front door + errors in the library = Chapter 17's runbook;
   + errors at the desk = Chapter 16's runbook (key, quota, provider outage).
3. `store_error` = AssistantStoreDown below.
4. Right after a release? `kubectl argo rollouts -n zero2ai abort prod-llm`, then `helm rollback prod-llm -n zero2ai`.

## AssistantSlow
p95 above 8 s. Usually the provider (Chapter 16: `LLMGatewaySlow`). Cache share dropping (dashboard)
also raises latency: more questions go all the way to the robot.

## AssistantStoreDown
Valkey unreachable: the front door refuses every question (fail closed, ADR 0002).
```bash
aws elasticache describe-replication-groups --replication-group-id zero2ai-frontdoor-dev \
  --query 'ReplicationGroups[0].{status:Status,failover:AutomaticFailover}'
kubectl -n zero2ai get externalsecret prod-llm-redis          # did the connection string sync?
kubectl -n zero2ai logs -l app.kubernetes.io/instance=prod-llm --tail=20
```
In prod, ElastiCache fails over to the standby by itself (usually under a minute). Budgets and
cache rebuild themselves; nothing to restore.

## AssistantInjectionAttempts / AssistantUnauthorizedSpike
Someone is probing. Look at which caller (`"user"` in the front door's logs; unauthorized
requests have `"-"`):
- one known caller: revoke their key (`make keys` makes all-new keys; or edit the secret), tell them.
- unknown sources: tighten `ingress.allowedCidrs`, or add AWS WAF rate rules in front of the ALB.

## Rotate the API keys
`make keys` (new keys for everyone, hashes in Secrets Manager, pods restarted). Send each owner
their new key from the keys file. Old keys stop working when the pods restart.

## A release went wrong
The Rollout aborts by itself when the canary's errors or latency break the analysis (customers
go back to the stable version). Then `helm rollback prod-llm -n zero2ai` to restore the recipe.
