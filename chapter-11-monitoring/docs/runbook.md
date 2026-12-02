# Chapter 11 Runbook

Every alert's `runbook` annotation points to a section here.

## FraudApiErrorBudgetFastBurn
**Means:** more than 7.2% of `/predict` calls are failing (5xx) right now and for the last hour.
At this rate, 2% of the month's error budget goes every hour. **Page.**
1. Dashboard → *Traffic by status*: is it all copies or one?
   `kubectl -n zero2ai get pods -l app.kubernetes.io/instance=metrics-api`
2. Recent change? `helm history metrics-api -n zero2ai`. If the errors started with the last
   revision: `helm rollback metrics-api -n zero2ai`. **Roll back first, investigate second.**
3. Logs, by request ID: `kubectl -n zero2ai logs deploy/metrics-api --tail=100 | grep '"status": 5'`.
4. In the drill: `make undrill`.

## FraudApiErrorBudgetSlowBurn
**Means:** errors above 3% for hours. Not an emergency; the budget runs out in about 5 days.
**Ticket.** Find the pattern (one route? one input shape? one node?) during working hours.

## FraudApiLatencyBudgetFastBurn
**Means:** more than 7.2% of `/predict` calls take over 300 ms.
1. Saturated? `kubectl -n zero2ai top pods`. The HPA (Stage 4) should be adding copies:
   `kubectl -n zero2ai get hpa metrics-api`. At `maxReplicas`? Raise it.
2. Not saturated? A slow dependency or code path: open a slow request's trace (Stage 1: Jaeger).
3. In the drill (`make slow`): `make fix`.

## FraudApiDown
**Means:** Prometheus hasn't reached any copy for 2 minutes. Users get errors from the load balancer.
1. `kubectl -n zero2ai get pods,endpoints metrics-api`. No pods → `helm status metrics-api -n zero2ai`.
2. Pods running but not scraped → Prometheus **Status → Targets**: a NetworkPolicy or a
   ServiceMonitor label mismatch shows here.

## Alert didn't fire when it should have
Rules loaded? `kubectl -n zero2ai get prometheusrule metrics-api`. Then Prometheus **Status →
Rules**. Then `make check` (the promtool tests).
