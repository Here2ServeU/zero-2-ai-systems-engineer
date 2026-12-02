#!/usr/bin/env bash
# Chapter 12 on the EKS platform. `make` calls this; you can too.
#   cloud.sh build    build ../../app for linux/amd64, push to ECR (repository aiops)
#   cloud.sh ship     Stage 3: the guard as a CronJob, report-only (deploys Chapter 11's app to watch if needed)
#   cloud.sh run      run the guard right now and show its report + the Event it left
#   cloud.sh harden   Stage 4: may act, inside guardrails (RBAC, cooldown, cap, approval, kill switch)
#   cloud.sh load     make metrics-api busy for 4 minutes (so the guard has something to see)
#   cloud.sh pause    flip the kill switch ON    |  cloud.sh resume   flip it OFF
#   cloud.sh down     remove the guard (keeps Chapter 11's app and the platform)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CH="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../../chapter-10-kubernetes/scripts/lib.sh
source "$CH/../chapter-10-kubernetes/scripts/lib.sh"

APP=aiops
RELEASE=aiops
CH11="$REPO_ROOT/chapter-11-monitoring/stage-3-ship/aws/cloud.sh"

ensure_patient() {
  if ! kubectl -n "$NAMESPACE" get deployment metrics-api >/dev/null 2>&1; then
    warn "metrics-api (Chapter 11) isn't running; deploying it so the guard has something to watch"
    [ -f "$STATE_DIR/metrics-api.image" ] || bash "$CH11" build
    bash "$CH11" ship
  fi
  ok "The guard watches deployment/metrics-api"
}

run_now() {
  local name; name="aiops-now-$(date +%s)"
  say "Running the guard right now (job $name)"
  kubectl -n "$NAMESPACE" create job "$name" --from=cronjob/"$RELEASE" >/dev/null
  if ! kubectl -n "$NAMESPACE" wait --for=condition=complete "job/$name" --timeout=3m; then
    kubectl -n "$NAMESPACE" logs "job/$name" || true
    die "The guard's run failed (see docs/runbook.md#aiopswatcherfailing)"
  fi
  say "Its report (one JSON line)"
  kubectl -n "$NAMESPACE" logs "job/$name" | python3 -m json.tool
  say "What it wrote on metrics-api (Events)"
  kubectl -n "$NAMESPACE" get events --field-selector involvedObject.name=metrics-api \
    --sort-by=.lastTimestamp | grep -i aiops | tail -5 || echo "  (no AIOps events yet: nothing worth reporting)"
}

case "${1:-}" in
  build) use_cluster; build_push "$APP" "$CH/app" ;;
  ship)
    use_cluster; ensure_patient
    values_args "$CH/stage-2-cloud-ready" "$CH/stage-3-ship/aws"
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" --atomic
    ok "Stage 3 deployed: report-only, every 5 minutes. Try: make run" ;;
  run) use_cluster; run_now ;;
  harden)
    use_cluster; ensure_patient
    values_args "$CH/stage-2-cloud-ready" "$CH/stage-3-ship/aws" "$CH/stage-4-harden"
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" --atomic
    say "What the guard is allowed to do (RBAC)"
    kubectl -n "$NAMESPACE" describe role "$RELEASE" | sed -n '/PolicyRule/,$p'
    ok "Stage 4 deployed: may act every 2 minutes, inside the guardrails." ;;
  load)
    use_cluster
    say "Making metrics-api busy for 4 minutes (watch: kubectl -n $NAMESPACE top pods)"
    kubectl -n "$NAMESPACE" delete pod aiops-load --ignore-not-found >/dev/null
    kubectl -n "$NAMESPACE" run aiops-load --image=curlimages/curl:8.11.1 --restart=Never -- \
      sh -c 'end=$(( $(date +%s) + 240 )); while [ $(date +%s) -lt $end ]; do
               for i in 1 2 3 4 5 6 7 8; do curl -s -o /dev/null -X POST http://metrics-api/predict \
                 -H "Content-Type: application/json" \
                 -d "{\"amount\":950.0,\"hour\":3,\"is_weekend\":1,\"amount_vs_avg\":2.8,\"is_large_txn\":1,\"is_late_night\":1,\"merch_txn_ct\":4}" & done; wait; done' >/dev/null
    ok "Load running. In ~4 minutes: make run" ;;
  pause)
    use_cluster
    kubectl -n "$NAMESPACE" create configmap aiops-control --from-literal=paused=true \
      --dry-run=client -o yaml | kubectl apply -f - >/dev/null
    ok "Kill switch ON: the guard will only watch and report." ;;
  resume)
    use_cluster
    kubectl -n "$NAMESPACE" delete configmap aiops-control --ignore-not-found >/dev/null
    ok "Kill switch OFF." ;;
  down)
    use_cluster
    kubectl -n "$NAMESPACE" delete pod aiops-load --ignore-not-found >/dev/null
    kubectl -n "$NAMESPACE" delete configmap aiops-control --ignore-not-found >/dev/null
    helm_uninstall "$RELEASE"
    ok "The guard is gone. (Chapter 11's metrics-api is still running: make down there.)" ;;
  *) sed -n '2,10p' "$0"; exit 1 ;;
esac
