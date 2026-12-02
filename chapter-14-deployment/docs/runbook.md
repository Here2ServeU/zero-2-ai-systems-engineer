# Chapter 14 Runbook

## Stop a release right now
```bash
make abort          # kubectl argo rollouts -n zero2ai abort fraud-live
```
All customers go back to the stable pods within seconds. Then `make undo` puts the recipe back.

## What is the release doing?
```bash
kubectl argo rollouts -n zero2ai get rollout fraud-live          # steps, pods, analysis runs
kubectl -n zero2ai get analysisrun                                # one per release
kubectl -n zero2ai describe analysisrun <name> | sed -n '/Metric Results/,$p'
```

## The Rollout is Degraded (aborted)
The analysis saw errors or slow answers from the canary. Read which metric failed in the
AnalysisRun (above). Customers are already on stable. Fix the release, then either ship the fix
(`make release VERSION=v4`) or put the old recipe back (`make undo`).

## The Rollout is Paused and nobody paused it
- Stage 3: that's the design: look, then `make promote` or `make abort`.
- Stage 4: the analysis was **inconclusive** 4 times: no numbers. Is there traffic (`make traffic`)?
  Is Prometheus scraping the canary? `up{service="fraud-live",role="canary"}` in Prometheus.
  Promote by hand only if you've checked the numbers yourself.

## A release never starts after `helm upgrade`
The recipe didn't change (same image, same env), so there's nothing to roll out. Check with
`helm get values fraud-live -n zero2ai`.

## Argo Rollouts controller is down
Running pods keep serving; only releases stop. `kubectl -n argo-rollouts get pods`,
`kubectl -n argo-rollouts logs deploy/argo-rollouts`. Re-install: `make controller`.
