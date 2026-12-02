#!/usr/bin/env bash
# Chapter 16 on the EKS platform. `make` calls this; you can too.
#   cloud.sh build                 build ../../app for linux/amd64, push to ECR (repository llm-api)
#   cloud.sh ship [provider]       Stage 3: the gateway, no public entrance (provider: fake|anthropic|openai|gemini)
#   cloud.sh test                  ask it a question through a tunnel; show its numbers
#   cloud.sh harden [provider]     Stage 4: 2+ copies, zone spread, NetworkPolicy, alerts
#   cloud.sh down                  remove the gateway (keeps the platform and the secret)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CH="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../../chapter-10-kubernetes/scripts/lib.sh
source "$CH/../chapter-10-kubernetes/scripts/lib.sh"

APP=llm-api
RELEASE=llm-api
SECRET="${PROJECT}/${ENV}/llm-api-keys"

key_var() {
  case "$1" in
    anthropic) echo ANTHROPIC_API_KEY ;; openai) echo OPENAI_API_KEY ;; gemini) echo GEMINI_API_KEY ;;
    fake) echo "" ;; *) die "provider must be fake, anthropic, openai or gemini (got '$1')" ;;
  esac
}

provider_args() {   # provider_args <provider>: adds the key wiring to VALUES_ARGS
  local provider="$1" var; var=$(key_var "$provider")
  VALUES_ARGS+=(--set env.LLM_PROVIDER="$provider")
  [ -z "$var" ] && { ok "Provider: fake (free, no key)"; return 0; }
  # Check the key is in Secrets Manager WITHOUT printing it: list the JSON keys only.
  local names
  names=$(aws secretsmanager get-secret-value --secret-id "$SECRET" --region "$AWS_REGION" \
            --query SecretString --output text 2>/dev/null \
          | python3 -c 'import json,sys; print(" ".join(json.load(sys.stdin)))' 2>/dev/null || true)
  case " $names " in
    *" $var "*) ok "Provider: $provider (key $var found in $SECRET)" ;;
    *) die "No $var in $SECRET. Run: export $var=...; bash chapter-10-kubernetes/scripts/put-llm-secret.sh $ENV" ;;
  esac
  VALUES_ARGS+=(--set externalSecret.enabled=true --set externalSecret.remoteKey="$SECRET"
                --set externalSecret.region="$AWS_REGION" --set "externalSecret.keys[0]=$var")
}

deploy() {   # deploy <provider> <stage dirs...>
  local provider="$1"; shift
  values_args "$@"
  provider_args "$provider"
  helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" --atomic
  mkdir -p "$STATE_DIR"; echo "$provider" > "$STATE_DIR/ch16.provider"
}

ask() {
  http_post http://localhost:8016/v1/chat '{"question":"In one sentence: what does KYC mean at a bank?","max_tokens":80}'
  say "Its numbers"
  curl -fsS http://localhost:8016/metrics | grep -E '^llm_(requests|tokens|cost_usd)_total' || true
}

case "${1:-}" in
  build) use_cluster; build_push "$APP" "$CH/app" ;;
  ship)
    use_cluster
    deploy "${2:-fake}" "$CH/stage-2-cloud-ready" "$HERE"
    ok "Stage 3 deployed (inside the cluster only). Check it: make test" ;;
  test)
    use_cluster
    helm test "$RELEASE" -n "$NAMESPACE" --logs >/dev/null && ok "helm test passed"
    with_port_forward "$RELEASE" 8016 80 ask ;;
  harden)
    use_cluster
    deploy "${2:-$(cat "$STATE_DIR/ch16.provider" 2>/dev/null || echo fake)}" \
      "$CH/stage-2-cloud-ready" "$HERE" "$CH/stage-4-harden"
    kubectl -n "$NAMESPACE" get hpa,pdb,networkpolicy,prometheusrule -l app.kubernetes.io/instance="$RELEASE"
    ok "Stage 4 deployed." ;;
  down) use_cluster; helm_uninstall "$RELEASE"; rm -f "$STATE_DIR/ch16.provider"; ok "Gateway removed. The keys stay in $SECRET." ;;
  *) sed -n '2,7p' "$0"; exit 1 ;;
esac
