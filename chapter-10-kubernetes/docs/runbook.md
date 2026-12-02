# Chapter 10 Runbook

## Pods stuck in `ImagePullBackOff` / `ErrImagePull`
- **Local:** the cluster can't see your laptop's image. `make local` loads it into kind/minikube.
  Check `kubectl config current-context`: an `arn:aws:eks:...` context means you're talking to the cloud.
- **EKS:** `kubectl -n zero2ai describe pod <pod>`. `not found` → run `make build`. `exec format
  error` → the image was built for ARM; `make build` always builds `linux/amd64`.

## Pods stuck `0/1 READY`
`/ready` isn't answering yet (the model trains at start-up, ~10–20 s). If it lasts more than 2
minutes: `kubectl -n zero2ai logs deploy/fraud-api --tail=50`.

## `CrashLoopBackOff`
`kubectl -n zero2ai logs deploy/fraud-api --previous`. Recent release? `helm rollback fraud-api -n zero2ai`.

## Load balancer port 8010 doesn't answer
1. New ALB rules take 1–3 minutes*. `make test` waits.
2. Your IP changed → `make ship` again (it resets `ingress.allowedCidrs`).
3. `kubectl -n zero2ai describe ingress fraud-api` and
   `kubectl -n kube-system logs deploy/aws-load-balancer-controller --tail=50`.

## HPA shows `<unknown>/70%`
metrics-server needs about a minute after pods start. `kubectl top pods -n zero2ai` should show
numbers first.

## `admission webhook "mutate.kyverno.svc-fail" denied the request: ... image signature`
The signature policy (Stage 4) is doing its job: the image wasn't signed by your release workflow.
Deploy `SIGNED_IMAGE` from Chapter 09's release, or (dev only) `make down` to remove the policy.
If **every** deploy fails with a timeout calling the webhook, Kyverno is down:
`kubectl -n kyverno get pods`; as a last resort `helm uninstall kyverno -n kyverno`.

## Upgrade failed and rolled back
`--atomic` did its job. `kubectl -n zero2ai get events --sort-by=.lastTimestamp | tail -20`, fix, deploy again.

## Service level (how you'd extend it at work)
- **SLI:** share of `/predict` calls that succeed in under 300 ms. **SLO:** 99.9% per 30 days.
- **Error budget:** the 0.1% you may fail. Chapter 11 measures it and alerts on how fast it burns.
