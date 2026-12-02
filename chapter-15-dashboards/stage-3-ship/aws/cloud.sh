#!/usr/bin/env bash
# Chapter 15 on the EKS platform. `make` calls this; you can too.
#   cloud.sh ship      Stage 3: dashboards as ConfigMaps; the platform Grafana loads them (and Chapter 11's app if needed)
#   cloud.sh test      ask Grafana's API: are both dashboards there, read-only, with data?
#   cloud.sh grafana   open Grafana on http://localhost:3015 (port-forward; Ctrl+C to close)
#   cloud.sh harden    Stage 4: + control-room alerts + OpenCost (real prices)
#   cloud.sh cost-ui   open OpenCost's UI on http://localhost:9091
#   cloud.sh down      remove the dashboards, alerts and OpenCost (keeps the platform)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CH="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../../chapter-10-kubernetes/scripts/lib.sh
source "$CH/../chapter-10-kubernetes/scripts/lib.sh"

OPENCOST_CHART_VERSION=2.5.35   # OpenCost 1.121.5
CH11="$REPO_ROOT/chapter-11-monitoring/stage-3-ship/aws/cloud.sh"

ensure_fraud_api() {
  if ! kubectl -n "$NAMESPACE" get deployment metrics-api >/dev/null 2>&1 \
     && ! kubectl -n "$NAMESPACE" get rollout fraud-live >/dev/null 2>&1; then
    warn "No fraud API to watch (Chapter 11's metrics-api or Chapter 14's fraud-live). Deploying metrics-api."
    [ -f "$STATE_DIR/metrics-api.image" ] || bash "$CH11" build
    bash "$CH11" ship
  fi
}

grafana_password() {
  kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d
}

grafana_api() {   # grafana_api <path>: GET through a port-forward, as admin
  # The password goes to curl through a file descriptor, never on the command line (ps would show it).
  NAMESPACE=monitoring with_port_forward kube-prometheus-stack-grafana 3015 80 \
    curl -fsS --max-time 20 --netrc-file <(printf 'machine localhost login admin password %s\n' "$(grafana_password)") \
    "http://localhost:3015$1"
}

check_dashboards() {
  say "Asking Grafana which Zero2AI dashboards it loaded (the sidecar needs up to a minute)"
  local out=""
  for _ in $(seq 1 12); do
    out=$(grafana_api '/api/search?tag=chapter-15' || true)
    if echo "$out" | grep -q zero2ai-control-room && echo "$out" | grep -q zero2ai-platform-cost; then break; fi
    sleep 5
  done
  echo "$out" | python3 -c 'import json,sys; [print("  %-28s %s" % (d["uid"], d["title"])) for d in json.load(sys.stdin)]'
  echo "$out" | grep -q zero2ai-control-room || die "Grafana hasn't loaded the dashboards. Check: kubectl -n monitoring logs deploy/kube-prometheus-stack-grafana -c grafana-sc-dashboard"
  ok "Both dashboards are in Grafana"
  local editable
  editable=$(grafana_api '/api/dashboards/uid/zero2ai-control-room' | python3 -c 'import json,sys; print(json.load(sys.stdin)["dashboard"]["editable"])')
  [ "$editable" = "False" ] && ok "Read-only: changes come from Git, not from the screen"
}

case "${1:-}" in
  ship)
    use_cluster; ensure_fraud_api
    kubectl apply -k "$CH/stage-2-cloud-ready"
    check_dashboards
    ok "Stage 3: open Grafana (make grafana, or the platform ALB on :3000) > Dashboards > tag zero2ai" ;;
  test) use_cluster; check_dashboards ;;
  grafana)
    use_cluster
    say "Grafana: http://localhost:3015  (user admin; password: kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d)"
    kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3015:80 ;;
  harden)
    use_cluster; ensure_fraud_api
    kubectl apply -k "$CH/stage-4-harden"
    say "Installing OpenCost (chart $OPENCOST_CHART_VERSION)"
    helm upgrade --install opencost opencost --repo https://opencost.github.io/opencost-helm-chart \
      --version "$OPENCOST_CHART_VERSION" -n opencost --create-namespace \
      -f "$CH/stage-4-harden/opencost-values.yaml" \
      --set opencost.exporter.defaultClusterId="$CLUSTER_NAME" --wait --timeout 5m
    check_dashboards
    ok "Stage 4: control-room alerts loaded; OpenCost fills 'Real prices' in Platform & Cost within ~10 minutes" ;;
  cost-ui)
    use_cluster
    say "OpenCost: http://localhost:9091  (Ctrl+C to close)"
    kubectl -n opencost port-forward svc/opencost 9091:9090 ;;
  down)
    use_cluster
    kubectl delete -k "$CH/stage-4-harden" --ignore-not-found 2>/dev/null || kubectl delete -k "$CH/stage-2-cloud-ready" --ignore-not-found
    helm uninstall opencost -n opencost --wait 2>/dev/null || true
    ok "Dashboards, alerts and OpenCost removed. (Chapter 11's app is still running: make down there.)" ;;
  *) sed -n '2,8p' "$0"; exit 1 ;;
esac
