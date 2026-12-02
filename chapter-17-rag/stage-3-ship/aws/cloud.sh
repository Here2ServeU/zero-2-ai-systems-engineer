#!/usr/bin/env bash
# Chapter 17 on the EKS platform. `make` calls this; you can too.
#   cloud.sh build    build ../../app (the index is built inside the image), push to ECR (repository rag-api)
#   cloud.sh ship     Stage 3: the library, no public entrance (deploys Chapter 16's gateway if needed)
#   cloud.sh test     ask one question it can answer and one it can't, through a tunnel
#   cloud.sh harden   Stage 4: 2+ copies, zone spread, NetworkPolicy, alerts
#   cloud.sh down     remove the library (keeps Chapter 16's gateway)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CH="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../../chapter-10-kubernetes/scripts/lib.sh
source "$CH/../chapter-10-kubernetes/scripts/lib.sh"

APP=rag-api
RELEASE=rag-api
CH16="$REPO_ROOT/chapter-16-llm/stage-3-ship/aws/cloud.sh"

ensure_gateway() {
  if ! kubectl -n "$NAMESPACE" get deployment llm-api >/dev/null 2>&1; then
    warn "Chapter 16's gateway (llm-api) isn't running; deploying it with the free practice provider"
    [ -f "$STATE_DIR/llm-api.image" ] || bash "$CH16" build
    bash "$CH16" ship fake
  fi
  ok "The library will ask http://llm-api"
}

questions() {
  http_post http://localhost:8017/ask '{"question":"How fast must we file a SAR?"}' | python3 -m json.tool
  http_post http://localhost:8017/ask '{"question":"Give me a recipe for pancakes."}' | python3 -m json.tool
}

case "${1:-}" in
  build) use_cluster; build_push "$APP" "$CH/app" ;;
  ship)
    use_cluster; ensure_gateway
    values_args "$CH/stage-2-cloud-ready" "$HERE"
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" --atomic
    ok "Stage 3 deployed (inside the cluster only). Check it: make test" ;;
  test)
    use_cluster
    helm test "$RELEASE" -n "$NAMESPACE" --logs >/dev/null && ok "helm test passed"
    with_port_forward "$RELEASE" 8017 80 questions ;;
  harden)
    use_cluster; ensure_gateway
    values_args "$CH/stage-2-cloud-ready" "$HERE" "$CH/stage-4-harden"
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" --atomic
    kubectl -n "$NAMESPACE" get hpa,pdb,networkpolicy,prometheusrule -l app.kubernetes.io/instance="$RELEASE"
    ok "Stage 4 deployed." ;;
  down) use_cluster; helm_uninstall "$RELEASE"; ok "Library removed. (Chapter 16's gateway is still running: make down there.)" ;;
  *) sed -n '2,7p' "$0"; exit 1 ;;
esac
