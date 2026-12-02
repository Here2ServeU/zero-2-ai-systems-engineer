#!/usr/bin/env bash
# Chapter 11 on the EKS platform. `make` calls this; you can too.
#   cloud.sh build    build ../../app for linux/amd64, push to ECR (repository metrics-api)
#   cloud.sh ship     Stage 3: release + ServiceMonitor + SLO rules + dashboard + door on :8011
#   cloud.sh test     Stage 3 checks (app, /metrics, Prometheus scraping, rules loaded)
#   cloud.sh harden   Stage 4: + autoscaling, PDB, zone spread, NetworkPolicy
#   cloud.sh break    Stage 4 drill: 20% of /predict calls fail -> the fast-burn alert fires
#   cloud.sh fix      undo the drill (helm rollback)
#   cloud.sh alerts   show which FraudApi alerts are pending or firing
#   cloud.sh down     remove this chapter's app (keeps the platform)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CH="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../../chapter-10-kubernetes/scripts/lib.sh
source "$CH/../chapter-10-kubernetes/scripts/lib.sh"

APP=metrics-api
RELEASE=metrics-api
S2="$CH/stage-2-cloud-ready"
TXN='{"amount":950.0,"hour":3,"is_weekend":1,"amount_vs_avg":2.8,"is_large_txn":1,"is_late_night":1,"merch_txn_ct":4}'

my_ip_or_die() {
  local ip; ip=$(my_public_cidr)
  [ -n "$ip" ] || die "Could not look up your public IP."
  echo "$ip"
}

stage_args() {   # stage_args <3|4>
  values_args "$S2" "$CH/stage-3-ship/aws"
  VALUES_ARGS+=(-f "$S2/slo-rules.yaml" --set-file "grafanaDashboard.json=$S2/dashboard.json"
                --set "ingress.allowedCidrs[0]=$(my_ip_or_die)")
  if [ "$1" = 4 ]; then
    VALUES_ARGS+=(-f "$CH/stage-4-harden/values.yaml" --set "networkPolicy.allowCidrs[0]=$(vpc_cidr)")
  fi
}

prom() { NAMESPACE=monitoring with_port_forward kube-prometheus-stack-prometheus 9090 9090 "$@"; }

prometheus_sees() {
  say "Asking Prometheus: is it scraping $RELEASE? (up to 1 minute after deploy)"
  local q="http://localhost:9090/api/v1/query?query=up%7Bjob%3D%22${RELEASE}%22%7D" out
  for _ in $(seq 1 12); do
    out=$(curl -fsS "$q" || true)
    if echo "$out" | grep -q '"value"'; then ok "Prometheus is collecting $RELEASE"; return 0; fi
    sleep 5
  done
  die "Prometheus has no 'up{job=\"$RELEASE\"}' yet. Check Status > Targets in Prometheus (make urls)."
}

show_alerts() {
  local f; f=$(mktemp)
  curl -fsS 'http://localhost:9090/api/v1/alerts' > "$f"
  python3 - "$f" <<'PY'
import json, sys
alerts = [a for a in json.load(open(sys.argv[1]))["data"]["alerts"]
          if a["labels"]["alertname"].startswith("FraudApi")]
for a in alerts:
    print("  %-8s %s" % (a["state"], a["labels"]["alertname"]))
if not alerts:
    print("  (no FraudApi alerts pending or firing)")
PY
  rm -f "$f"
}

poke() {
  local base="$1"
  http_get "$base/health"
  for _ in 1 2 3 4 5; do http_post "$base/predict" "$TXN" >/dev/null; done
  echo "GET $base/metrics (http_requests_total lines)"
  curl -fsS "$base/metrics" | grep '^http_requests_total' | head -5
}

case "${1:-}" in
  build) use_cluster; build_push "$APP" "$CH/app" ;;
  ship)
    use_cluster; stage_args 3
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" --atomic
    ok "Stage 3 deployed. Check it: make test" ;;
  test)
    use_cluster
    with_port_forward "$RELEASE" 8080 80 poke http://localhost:8080
    helm test "$RELEASE" -n "$NAMESPACE" --logs
    prom prometheus_sees
    say "SLO rules loaded into Prometheus"
    kubectl -n "$NAMESPACE" get prometheusrule "$RELEASE" \
      -o jsonpath='{range .spec.groups[*].rules[*]}{.alert}{.record}{"\n"}{end}'
    host=$(wait_for_ingress "$RELEASE" /ready)
    http_get "http://$host/health"
    ok "Stage 3 checks passed. Dashboard: Grafana -> Zero2AI -> 'Fraud API: golden signals & SLO' (make urls)" ;;
  harden)
    use_cluster; stage_args 4
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" --atomic
    ok "Stage 4 deployed." ;;
  break)
    use_cluster
    say "Drill: making 20% of /predict calls fail (CHAOS_ERROR_RATE=0.2)"
    helm upgrade "$RELEASE" "$CHART_DIR" -n "$NAMESPACE" --reuse-values --set env.CHAOS_ERROR_RATE=0.2 --wait
    say "Sending steady traffic for 6 minutes so the error ratio is real"
    kubectl -n "$NAMESPACE" delete pod ch11-traffic --ignore-not-found >/dev/null
    kubectl -n "$NAMESPACE" run ch11-traffic --image=curlimages/curl:8.11.1 --restart=Never -- \
      sh -c "end=\$(( \$(date +%s) + 360 )); while [ \$(date +%s) -lt \$end ]; do curl -s -o /dev/null -X POST http://$RELEASE/predict -H 'Content-Type: application/json' -d '$TXN'; sleep 0.2; done" >/dev/null
    ok "Watch it: make alerts (pending after ~1 minute, firing after ~3)" ;;
  alerts) use_cluster; prom show_alerts ;;
  fix)
    use_cluster
    kubectl -n "$NAMESPACE" delete pod ch11-traffic --ignore-not-found >/dev/null
    helm rollback "$RELEASE" -n "$NAMESPACE" --wait
    ok "Rolled back. The alert resolves once the 5-minute window is clean again." ;;
  down) use_cluster; kubectl -n "$NAMESPACE" delete pod ch11-traffic --ignore-not-found >/dev/null; helm_uninstall "$RELEASE"; ok "Chapter 11 app removed." ;;
  *) sed -n '2,11p' "$0"; exit 1 ;;
esac
