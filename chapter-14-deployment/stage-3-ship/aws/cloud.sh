#!/usr/bin/env bash
# Chapter 14 on the EKS platform. `make` calls this; you can too.
#   cloud.sh controller   install Argo Rollouts (2 copies) in namespace argo-rollouts
#   cloud.sh ship         Stage 3: release fraud-live (v1) run by a Rollout, door on :8014
#   cloud.sh traffic      10 minutes of customers inside the cluster (so there are numbers to judge)
#   cloud.sh release <version> [bad|slow]   change the recipe: the Rollout starts a canary
#   cloud.sh watch        live view of the Rollout (Ctrl+C to stop watching)
#   cloud.sh promote      Stage 3: a human says "next step"
#   cloud.sh abort        stop the release now: all customers back to stable
#   cloud.sh undo         put the recipe back to the last good release (after an abort)
#   cloud.sh harden       Stage 4: Prometheus judges every step, automatic abort
#   cloud.sh down         remove fraud-live (keeps the controller: cloud.sh down-controller)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CH="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../../chapter-10-kubernetes/scripts/lib.sh
source "$CH/../chapter-10-kubernetes/scripts/lib.sh"

RELEASE=fraud-live
ROLLOUTS_CHART_VERSION=2.43.12   # Argo Rollouts v1.10.2
CH11="$REPO_ROOT/chapter-11-monitoring/stage-3-ship/aws/cloud.sh"
STAGE_FILE="$STATE_DIR/ch14.stage"

rollouts() { kubectl argo rollouts -n "$NAMESPACE" "$@"; }

need_plugin() {
  kubectl argo rollouts version >/dev/null 2>&1 \
    || die "Install the kubectl plugin first: https://argo-rollouts.readthedocs.io/en/stable/installation/#kubectl-plugin-installation"
}

image() {
  [ -f "$STATE_DIR/metrics-api.image" ] || bash "$CH11" build
  last_image metrics-api
}

stage() { cat "$STAGE_FILE" 2>/dev/null || echo 3; }

values_for() {   # values_for <3|4>: fills VALUES_ARGS
  local ip; ip=$(my_public_cidr)
  [ -n "$ip" ] || die "Could not look up your public IP."
  values_args "$CH/stage-2-cloud-ready" "$HERE"
  VALUES_ARGS+=(--set "ingress.allowedCidrs[0]=$ip")
  if [ "$1" = 4 ]; then
    VALUES_ARGS+=(-f "$CH/stage-4-harden/values.yaml" --set "networkPolicy.allowCidrs[0]=$(vpc_cidr)")
  fi
}

controller() {
  say "Installing Argo Rollouts (chart $ROLLOUTS_CHART_VERSION)"
  helm upgrade --install argo-rollouts argo-rollouts \
    --repo https://argoproj.github.io/argo-helm --version "$ROLLOUTS_CHART_VERSION" \
    -n argo-rollouts --create-namespace -f "$HERE/rollouts-values.yaml" --wait --timeout 5m
  ok "Argo Rollouts is running"
}

wait_healthy() {
  say "Waiting for the Rollout to finish (Healthy) or stop (Degraded / Paused)"
  if rollouts status "$RELEASE" --timeout 20m; then
    ok "Rollout Healthy: every pod runs the current recipe"
  else
    rollouts get rollout "$RELEASE" | sed -n '1,25p'
    return 1
  fi
}

case "${1:-}" in
  controller) use_cluster; controller ;;
  ship)
    use_cluster; need_plugin
    kubectl get crd rollouts.argoproj.io >/dev/null 2>&1 || controller
    values_for 3
    helm_deploy "$RELEASE" "$(image)" "${VALUES_ARGS[@]}" --set env.APP_VERSION=v1 --atomic
    kubectl -n "$NAMESPACE" apply -f "$CH/stage-2-cloud-ready/rollout.yaml"
    echo 3 > "$STAGE_FILE"
    wait_healthy
    helm test "$RELEASE" -n "$NAMESPACE" >/dev/null && ok "helm test passed"
    ok "Stage 3: http://$(wait_for_ingress "$RELEASE" /ready)/predict serves v1. Next: make traffic, then make release" ;;
  traffic)
    use_cluster
    kubectl -n "$NAMESPACE" delete pod ch14-customers --ignore-not-found >/dev/null
    kubectl -n "$NAMESPACE" run ch14-customers --image=curlimages/curl:8.11.1 --restart=Never \
      --labels=app.kubernetes.io/part-of=zero2ai -- \
      sh -c 'end=$(( $(date +%s) + 600 )); while [ $(date +%s) -lt $end ]; do
               for i in 1 2 3 4 5; do curl -s -o /dev/null -X POST http://fraud-live/predict \
                 -H "Content-Type: application/json" \
                 -d "{\"amount\":120.5,\"hour\":14,\"is_weekend\":0,\"amount_vs_avg\":1.1,\"is_large_txn\":0,\"is_late_night\":0,\"merch_txn_ct\":15}" & done
               wait; sleep 0.5; done' >/dev/null
    ok "Customers are arriving (~8 per second) for 10 minutes." ;;
  release)
    use_cluster; need_plugin
    version="${2:?which version? cloud.sh release v2 [bad|slow]}"
    chaos=(--set env.CHAOS_ERROR_RATE=0 --set env.CHAOS_DELAY_MS=0)
    case "${3:-}" in
      bad)  chaos=(--set env.CHAOS_ERROR_RATE=0.2 --set env.CHAOS_DELAY_MS=0) ;;
      slow) chaos=(--set env.CHAOS_ERROR_RATE=0 --set env.CHAOS_DELAY_MS=400) ;;
      "") ;;
      *) die "third argument: bad, slow, or nothing" ;;
    esac
    values_for "$(stage)"
    helm_deploy "$RELEASE" "$(image)" "${VALUES_ARGS[@]}" --set env.APP_VERSION="$version" "${chaos[@]}" --atomic
    say "Helm is done in seconds: it only changed the recipe. The Rollout does the careful part:"
    rollouts get rollout "$RELEASE" | sed -n '1,20p'
    if [ "$(stage)" = 3 ]; then
      ok "Paused at 25%. Look (make watch), then: make promote (next step) or make abort"
    else
      wait_healthy || warn "Release stopped. Customers are on the stable version. Put the recipe back: make undo"
    fi ;;
  watch) use_cluster; need_plugin; rollouts get rollout "$RELEASE" --watch ;;
  promote) use_cluster; need_plugin; rollouts promote "$RELEASE"; rollouts get rollout "$RELEASE" | sed -n '1,12p' ;;
  abort)
    use_cluster; need_plugin
    rollouts abort "$RELEASE"
    ok "Aborted: all customers are on the stable version. Put the recipe back with: make undo" ;;
  undo)
    use_cluster
    helm rollback "$RELEASE" -n "$NAMESPACE" --wait
    wait_healthy ;;
  harden)
    use_cluster; need_plugin
    kubectl get crd rollouts.argoproj.io >/dev/null 2>&1 || controller
    values_for 4
    helm_deploy "$RELEASE" "$(image)" "${VALUES_ARGS[@]}" --set env.APP_VERSION=v1 --atomic
    kubectl -n "$NAMESPACE" apply -f "$CH/stage-4-harden/analysis-template.yaml"
    kubectl -n "$NAMESPACE" apply -f "$CH/stage-4-harden/rollout.yaml"
    echo 4 > "$STAGE_FILE"
    wait_healthy
    ok "Stage 4: Prometheus judges every step. Try: make traffic, make release VERSION=v3 BROKEN=bad" ;;
  down)
    use_cluster
    kubectl -n "$NAMESPACE" delete pod ch14-customers --ignore-not-found >/dev/null
    kubectl -n "$NAMESPACE" delete rollout "$RELEASE" --ignore-not-found
    kubectl -n "$NAMESPACE" delete analysistemplate fraud-canary-health --ignore-not-found 2>/dev/null || true
    helm_uninstall "$RELEASE"
    rm -f "$STAGE_FILE"
    ok "fraud-live is gone. Argo Rollouts stays installed (make down-controller removes it)." ;;
  down-controller)
    use_cluster
    helm uninstall argo-rollouts -n argo-rollouts --wait 2>/dev/null || true
    ok "Argo Rollouts removed (its CRDs stay: kubectl get crd | grep argoproj.io)" ;;
  *) sed -n '2,13p' "$0"; exit 1 ;;
esac
