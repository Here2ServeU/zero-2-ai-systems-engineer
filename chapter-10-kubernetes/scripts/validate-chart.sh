#!/usr/bin/env bash
# validate-chart.sh: render the shared chart with EVERY chapter's values
# (Stages 2-4 for Chapters 10-18; Chapter 15 ships ConfigMaps, not the chart), offline, and check the YAML. No cluster or AWS needed.
#   bash chapter-10-kubernetes/scripts/validate-chart.sh
# Uses kubeconform for schema checks if it's installed (CI installs it).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CHART="$ROOT/chapter-10-kubernetes/helm/zero2ai-app"
IMG=(--set image.repository=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/demo --set image.tag=v1)
NP=(--set "networkPolicy.allowCidrs[0]=10.40.0.0/16")
fail=0

render() {
  local name="$1"; shift
  local out
  if ! out=$(helm template "$name" "$CHART" -n zero2ai "${IMG[@]}" "$@" 2>&1); then
    echo "[ERROR] $name $*"; echo "$out"; fail=1; return
  fi
  if command -v kubeconform >/dev/null 2>&1; then
    if ! echo "$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version 1.32.0 >/dev/null; then
      echo "[ERROR] schema: $name $*"; echo "$out" | kubeconform -strict -ignore-missing-schemas -kubernetes-version 1.32.0; fail=1; return
    fi
  fi
  echo "[OK] $name ($(echo "$out" | grep -c '^kind:') objects)"
}

helm lint "$CHART" "${IMG[@]}"

c=$ROOT/chapter-10-kubernetes
render fraud-api -f $c/stage-2-cloud-ready/values.yaml
render fraud-api -f $c/stage-2-cloud-ready/values.yaml -f $c/stage-3-ship/aws/values.yaml
render fraud-api -f $c/stage-2-cloud-ready/values.yaml -f $c/stage-3-ship/aws/values.yaml -f $c/stage-4-harden/values.yaml -f $c/stage-4-harden/values-prod.yaml "${NP[@]}"
c=$ROOT/chapter-11-monitoring
DASH=(--set-file "grafanaDashboard.json=$c/stage-2-cloud-ready/dashboard.json")
render metrics-api -f $c/stage-2-cloud-ready/values.yaml
render metrics-api -f $c/stage-2-cloud-ready/values.yaml -f $c/stage-3-ship/aws/values.yaml -f $c/stage-2-cloud-ready/slo-rules.yaml "${DASH[@]}"
render metrics-api -f $c/stage-2-cloud-ready/values.yaml -f $c/stage-3-ship/aws/values.yaml -f $c/stage-2-cloud-ready/slo-rules.yaml -f $c/stage-4-harden/values.yaml "${DASH[@]}" "${NP[@]}"
c=$ROOT/chapter-12-aiops
render aiops -f $c/stage-2-cloud-ready/values.yaml
render aiops -f $c/stage-2-cloud-ready/values.yaml -f $c/stage-3-ship/aws/values.yaml
render aiops -f $c/stage-2-cloud-ready/values.yaml -f $c/stage-3-ship/aws/values.yaml -f $c/stage-4-harden/values.yaml
c=$ROOT/chapter-13-retraining
for rel in mlflow retrain; do
  render $rel -f $c/stage-2-cloud-ready/$rel/values.yaml
  render $rel -f $c/stage-2-cloud-ready/$rel/values.yaml -f $c/stage-3-ship/aws/$rel/values.yaml
  render $rel -f $c/stage-2-cloud-ready/$rel/values.yaml -f $c/stage-3-ship/aws/$rel/values.yaml -f $c/stage-4-harden/$rel/values.yaml
done
c=$ROOT/chapter-14-deployment
render fraud-live -f $c/stage-2-cloud-ready/values.yaml
render fraud-live -f $c/stage-2-cloud-ready/values.yaml -f $c/stage-3-ship/aws/values.yaml
render fraud-live -f $c/stage-2-cloud-ready/values.yaml -f $c/stage-3-ship/aws/values.yaml -f $c/stage-4-harden/values.yaml "${NP[@]}"
for pair in chapter-16-llm:llm-api chapter-17-rag:rag-api chapter-18-prodllm:prod-llm; do
  c=$ROOT/${pair%%:*}; rel=${pair##*:}
  render "$rel" -f "$c/stage-2-cloud-ready/values.yaml"
  render "$rel" -f "$c/stage-2-cloud-ready/values.yaml" -f "$c/stage-3-ship/aws/values.yaml"
  render "$rel" -f "$c/stage-2-cloud-ready/values.yaml" -f "$c/stage-3-ship/aws/values.yaml" -f "$c/stage-4-harden/values.yaml" "${NP[@]}"
done

# Cloud apps must join the shared platform ALB on their own port.
c=$ROOT/chapter-10-kubernetes
out=$(helm template fraud-api "$CHART" "${IMG[@]}" -f "$c/stage-2-cloud-ready/values.yaml" -f "$c/stage-3-ship/aws/values.yaml" -s templates/ingress.yaml)
if echo "$out" | grep -q 'group.name: zero2ai' && echo "$out" | grep -q '"HTTP": 8010'; then
  echo "[OK] fraud-api joins ALB group zero2ai on :8010"
else
  echo "[ERROR] fraud-api ingress is not on the shared ALB :8010"; fail=1
fi

# Chapter 11: metrics on the main port are scraped through the "http" port, and
# Prometheus may reach that port through the NetworkPolicy.
c=$ROOT/chapter-11-monitoring
out=$(helm template metrics-api "$CHART" "${IMG[@]}" -f "$c/stage-2-cloud-ready/values.yaml" -f "$c/stage-4-harden/values.yaml" "${NP[@]}")
if echo "$out" | grep -q 'port: http' && echo "$out" | grep -q 'kubernetes.io/metadata.name: monitoring' \
   && echo "$out" | grep -q 'path: /ready'; then
  echo "[OK] metrics-api: ServiceMonitor on http, Prometheus allowed by NetworkPolicy, /ready readiness"
else
  echo "[ERROR] metrics-api ServiceMonitor/NetworkPolicy/readiness not as expected"; fail=1
fi
out=$(helm template metrics-api "$CHART" "${IMG[@]}" -f "$c/stage-2-cloud-ready/values.yaml" -f "$c/stage-2-cloud-ready/slo-rules.yaml" -s templates/prometheusrule.yaml)
if echo "$out" | grep -q 'name: fraud-api-slo-alerts' && echo "$out" | grep -q 'FraudApiErrorBudgetFastBurn'; then
  echo "[OK] metrics-api: SLO rule groups rendered"
else
  echo "[ERROR] metrics-api SLO rule groups missing"; fail=1
fi

# Chapter 14: the Deployment is only the recipe (0 copies) and metrics carry the Rollout's role label.
c=$ROOT/chapter-14-deployment
out=$(helm template fraud-live "$CHART" "${IMG[@]}" -f "$c/stage-2-cloud-ready/values.yaml")
if echo "$out" | grep -q '^  replicas: 0' && echo "$out" | grep -q 'podTargetLabels'; then
  echo "[OK] fraud-live: 0-copy recipe for the Rollout, role label copied onto metrics"
else
  echo "[ERROR] fraud-live: expected replicas 0 and serviceMonitor.podTargetLabels"; fail=1
fi

# Chapters 16-17 are private: no Ingress in any stage.
for pair in chapter-16-llm:llm-api chapter-17-rag:rag-api; do
  c=$ROOT/${pair%%:*}; rel=${pair##*:}
  if helm template "$rel" "$CHART" "${IMG[@]}" -f "$c/stage-2-cloud-ready/values.yaml" -f "$c/stage-3-ship/aws/values.yaml" \
       -f "$c/stage-4-harden/values.yaml" "${NP[@]}" | grep -q 'kind: Ingress'; then
    echo "[ERROR] $rel must not have a public entrance"; fail=1
  else
    echo "[OK] $rel has no public entrance"
  fi
done

[ $fail -eq 0 ] && echo "All chart renders are valid." || { echo "Some renders failed."; exit 1; }
