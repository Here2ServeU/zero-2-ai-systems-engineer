#!/usr/bin/env bash
# Chapter 10 on EKS. `make` calls this; you can too.
#   bash stage-3-ship/aws/cloud.sh build     # build Chapter 09's app for linux/amd64, push to ECR
#   bash stage-3-ship/aws/cloud.sh ship      # Stage 3: Helm release + public door for YOUR IP
#   bash stage-3-ship/aws/cloud.sh test      # Stage 3 checks
#   bash stage-3-ship/aws/cloud.sh harden    # Stage 4: production values (autoscaling, PDB, spread, NetworkPolicy)
#   bash stage-3-ship/aws/cloud.sh policy    # Stage 4: only signed images may run (Kyverno)
#   bash stage-3-ship/aws/cloud.sh test4     # Stage 4 checks
#   bash stage-3-ship/aws/cloud.sh down      # remove this chapter's app (keeps the platform)
# ENV=dev|qa|prod (default dev). SIGNED_IMAGE=<ECR image from Chapter 09's release> for Stage 4.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CH="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../scripts/lib.sh
source "$CH/scripts/lib.sh"

APP=fraud-api
RELEASE=fraud-api
KYVERNO_CHART_VERSION=3.9.2
TXN='{"amount":950.0,"hour":3,"is_weekend":1,"amount_vs_avg":2.8,"is_large_txn":1,"is_late_night":1,"merch_txn_ct":4}'

checks() {
  local base="$1"
  http_get  "$base/health"
  http_get  "$base/ready"
  http_post "$base/predict" "$TXN"
}

my_ip_or_die() {
  local ip; ip=$(my_public_cidr)
  [ -n "$ip" ] || die "Could not look up your public IP (checkip.amazonaws.com)."
  echo "$ip"
}

stage3_args() {
  values_args "$CH/stage-2-cloud-ready" "$CH/stage-3-ship/aws"
  VALUES_ARGS+=(--set "ingress.allowedCidrs[0]=$(my_ip_or_die)")
}

image_for_stage4() {
  if [ -n "${SIGNED_IMAGE:-}" ]; then echo "$SIGNED_IMAGE"; else last_image "$APP"; fi
}

case "${1:-}" in
  build)
    use_cluster
    build_push "$APP" "$REPO_ROOT/chapter-09-cicd/app"
    ;;
  ship)
    use_cluster
    stage3_args
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" --atomic
    ok "Stage 3 deployed. Check it: make test (or: bash $0 test)"
    ;;
  test)
    use_cluster
    say "1/3 Through a tunnel, exactly like your laptop"
    with_port_forward "$RELEASE" 8080 80 checks http://localhost:8080
    say "2/3 helm test (a curl pod inside the cluster)"
    helm test "$RELEASE" -n "$NAMESPACE" --logs
    say "3/3 Through the platform load balancer, port 8010 (only your IP may connect)"
    host=$(wait_for_ingress "$RELEASE" /ready)
    checks "http://$host"
    ok "Stage 3 checks passed: http://$host/health"
    ;;
  harden)
    use_cluster
    values_args "$CH/stage-2-cloud-ready" "$CH/stage-3-ship/aws" "$CH/stage-4-harden"
    VALUES_ARGS+=(--set "ingress.allowedCidrs[0]=$(my_ip_or_die)" --set "networkPolicy.allowCidrs[0]=$(vpc_cidr)")
    img=$(image_for_stage4)
    [ -n "${SIGNED_IMAGE:-}" ] || warn "SIGNED_IMAGE not set: using the image you built by hand. The signature policy (make harden-policy) will refuse it."
    helm_deploy "$RELEASE" "$img" "${VALUES_ARGS[@]}" --atomic
    ok "Stage 4 deployed. Check it: make test4"
    ;;
  policy)
    use_cluster
    require_tools helm
    repo="${GITHUB_REPOSITORY:-}"
    [ -n "$repo" ] || die "Set GITHUB_REPOSITORY=owner/name (the repo whose ch09 release workflow signs your images)."
    say "Installing Kyverno $KYVERNO_CHART_VERSION (the policy engine)"
    helm repo add kyverno https://kyverno.github.io/kyverno/ >/dev/null 2>&1 || true
    helm repo update kyverno >/dev/null
    helm upgrade --install kyverno kyverno/kyverno --version "$KYVERNO_CHART_VERSION" \
      -n kyverno --create-namespace -f "$CH/stage-4-harden/kyverno-values.yaml" --wait --timeout 10m
    say "Applying the policy: only images signed by $repo's release workflow"
    sed "s#__GITHUB_REPOSITORY__#${repo}#g" "$CH/stage-4-harden/policies/require-signed-images.yaml" \
      | kubectl apply -f -
    kubectl wait --for=condition=Ready clusterpolicy/require-signed-fraud-api --timeout=2m
    ok "Policy active. Prove it: make test4"
    ;;
  test4)
    use_cluster
    helm test "$RELEASE" -n "$NAMESPACE" --logs
    host=$(wait_for_ingress "$RELEASE" /ready)
    say "Through the platform load balancer: http://$host"
    checks "http://$host"
    say "Safety nets"
    kubectl -n "$NAMESPACE" get hpa,pdb,networkpolicy -l app.kubernetes.io/instance="$RELEASE"
    say "Where each copy runs (zone spread)"
    kubectl -n "$NAMESPACE" get pods -l app.kubernetes.io/instance="$RELEASE" \
      -o custom-columns='POD:.metadata.name,NODE:.spec.nodeName'
    kubectl get nodes -L topology.kubernetes.io/zone
    if kubectl get clusterpolicy require-signed-fraud-api >/dev/null 2>&1; then
      say "Signature policy: an unsigned image must be refused"
      if [ -f "$STATE_DIR/$APP.image" ] && \
         kubectl -n "$NAMESPACE" run unsigned-probe --image="$(last_image "$APP")" --restart=Never --dry-run=server >/dev/null 2>&1; then
        die "An unsigned image was ACCEPTED. Check: kubectl get clusterpolicy require-signed-fraud-api -o yaml"
      fi
      ok "Unsigned image refused (as it should be)"
    fi
    ok "Stage 4 checks passed"
    ;;
  down)
    use_cluster
    helm_uninstall "$RELEASE"
    if kubectl get clusterpolicy require-signed-fraud-api >/dev/null 2>&1; then
      kubectl delete clusterpolicy require-signed-fraud-api
      helm uninstall kyverno -n kyverno --wait || true
    fi
    ok "Chapter 10 app removed. The platform is still running: make platform-down when you're done for the day."
    ;;
  *)
    sed -n '2,12p' "$0"; exit 1 ;;
esac
