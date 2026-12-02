#!/usr/bin/env bash
# Chapter 18 on the EKS platform. `make` calls this; you can too.
#   cloud.sh build      build ../../app, push to ECR (repository prod-llm)
#   cloud.sh keys       make API keys for alice, bob, carol and loadtest; store only their HASHES in Secrets Manager
#   cloud.sh ship       Stage 3: the front door on the platform ALB :8018 (your IP + an API key); deploys Ch 16-17 if needed
#   cloud.sh test       walk through every guardrail against the cloud front door
#   cloud.sh redis      Stage 4, part 1: Valkey on ElastiCache + its secret (Terraform, ~10 minutes)
#   cloud.sh harden     Stage 4, part 2: shared Valkey, Argo Rollout + analysis, HPA, SLO alerts, dashboard
#   cloud.sh load       a small load test (game day) with the loadtest key
#   cloud.sh release <name> [bad]   ship a new version through the canary (bad = point it at nowhere)
#   cloud.sh down       remove the front door (keeps Chapters 16-17, the keys and Valkey)
#   cloud.sh down-redis destroy Valkey and its secret
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CH="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../../chapter-10-kubernetes/scripts/lib.sh
source "$CH/../chapter-10-kubernetes/scripts/lib.sh"

APP=prod-llm
RELEASE=prod-llm
S4="$CH/stage-4-harden"
KEYS_SECRET="${PROJECT}/${ENV}/frontdoor-api-keys"
REDIS_SECRET="${PROJECT}/${ENV}/frontdoor-redis"
KEYS_FILE="$STATE_DIR/frontdoor-keys.txt"
TF="${TF:-terraform}"
TF_DIR="$S4/terraform"

need_neighbours() {
  if ! kubectl -n "$NAMESPACE" get deployment rag-api >/dev/null 2>&1; then
    warn "Chapter 17's library isn't running; deploying it (and Chapter 16's desk, free provider, if needed)"
    [ -f "$STATE_DIR/rag-api.image" ] || bash "$REPO_ROOT/chapter-17-rag/stage-3-ship/aws/cloud.sh" build
    bash "$REPO_ROOT/chapter-17-rag/stage-3-ship/aws/cloud.sh" ship
  fi
  aws secretsmanager describe-secret --secret-id "$KEYS_SECRET" --region "$AWS_REGION" >/dev/null 2>&1 \
    || die "No API keys yet. Run: make keys"
}

make_keys() {
  require_tools python3 aws
  mkdir -p "$STATE_DIR"
  local table tmp
  table=$(cd "$CH/app" && python3 -m frontdoor.keys "$KEYS_FILE" alice:20000 bob:600 carol:20000 loadtest:1000000:6000)
  tmp=$(mktemp); chmod 600 "$tmp"; trap 'rm -f "$tmp"' RETURN
  python3 -c 'import json,sys; print(json.dumps({"API_KEYS_JSON": sys.argv[1]}))' "$table" > "$tmp"
  if aws secretsmanager describe-secret --secret-id "$KEYS_SECRET" --region "$AWS_REGION" >/dev/null 2>&1; then
    aws secretsmanager put-secret-value --secret-id "$KEYS_SECRET" --secret-string "file://$tmp" --region "$AWS_REGION" >/dev/null
  else
    aws secretsmanager create-secret --name "$KEYS_SECRET" --secret-string "file://$tmp" --region "$AWS_REGION" \
      --description "Front door API key hashes (Chapter 18)" >/dev/null
  fi
  ok "Hashes stored in $KEYS_SECRET. Your real keys (never commit, share each once): $KEYS_FILE"
  if kubectl -n "$NAMESPACE" get deployment "$RELEASE" >/dev/null 2>&1; then
    kubectl -n "$NAMESPACE" annotate externalsecret "$RELEASE" force-sync="$(date +%s)" --overwrite >/dev/null
    sleep 5; kubectl -n "$NAMESPACE" rollout restart deployment "$RELEASE" >/dev/null 2>&1 || true
    kubectl -n "$NAMESPACE" get rollout "$RELEASE" >/dev/null 2>&1 \
      && kubectl -n "$NAMESPACE" patch rollout "$RELEASE" --type merge -p "{\"spec\":{\"restartAt\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}}" >/dev/null
    ok "The front door picks up the new keys."
  fi
}

stage_values() {   # stage_values <3|4>
  local ip; ip=$(my_public_cidr); [ -n "$ip" ] || die "Could not look up your public IP."
  values_args "$CH/stage-2-cloud-ready" "$HERE"
  VALUES_ARGS+=(--set "ingress.allowedCidrs[0]=$ip" --set externalSecret.remoteKey="$KEYS_SECRET"
                --set externalSecret.region="$AWS_REGION")
  if [ "$1" = 4 ]; then
    VALUES_ARGS+=(-f "$S4/values.yaml" --set "networkPolicy.allowCidrs[0]=$(vpc_cidr)"
                  --set-file "grafanaDashboard.json=$S4/dashboard.json")
  fi
}

wait_rollout() {
  local phase=""
  for _ in $(seq 1 120); do
    phase=$(kubectl -n "$NAMESPACE" get rollout "$RELEASE" -o jsonpath='{.status.phase}' 2>/dev/null || true)
    case "$phase" in Healthy) ok "Rollout Healthy"; return 0 ;; Degraded) die "Rollout Degraded: kubectl -n $NAMESPACE describe rollout $RELEASE" ;; esac
    sleep 5
  done
  die "Rollout still '$phase' after 10 minutes"
}

base_url() { echo "http://$(wait_for_ingress "$RELEASE" /health)"; }

tf_init() {
  local state
  state=$("$TF" -chdir="$REPO_ROOT/chapter-10-kubernetes/terraform/backend" output -raw state_bucket) \
    || die "No Chapter 10 state bucket. Build the platform first."
  "$TF" -chdir="$TF_DIR" init -input=false -reconfigure \
    -backend-config="bucket=$state" -backend-config="key=ch18/$ENV/terraform.tfstate" \
    -backend-config="region=$AWS_REGION" -backend-config="dynamodb_table=zero2ai-eks-terraform-locks" \
    -backend-config="encrypt=true" >/dev/null
  TF_VARS=(-var "environment=$ENV" -var "aws_region=$AWS_REGION")
  if [ "$ENV" = "prod" ]; then TF_VARS+=(-var-file="$TF_DIR/prod.tfvars"); fi
}

case "${1:-}" in
  build) use_cluster; build_push "$APP" "$CH/app" ;;
  keys) make_keys ;;
  ship)
    use_cluster; need_neighbours; stage_values 3
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" --atomic
    ok "Open for business (to your IP, with a key): $(base_url)/v1/assist. Try: make test" ;;
  test)
    use_cluster
    [ -f "$KEYS_FILE" ] || die "No keys file. Run: make keys"
    (cd "$CH/app" && python3 -m frontdoor.demo "$(base_url)" "$KEYS_FILE") ;;
  redis)
    require_tools "$TF"; tf_init
    "$TF" -chdir="$TF_DIR" apply -input=false "${TF_VARS[@]}"
    ok "Valkey ready. Secret: $REDIS_SECRET. Next: make harden" ;;
  harden)
    use_cluster; need_neighbours
    aws secretsmanager describe-secret --secret-id "$REDIS_SECRET" --region "$AWS_REGION" >/dev/null 2>&1 \
      || die "No Valkey yet. Run: make redis"
    kubectl get crd rollouts.argoproj.io >/dev/null 2>&1 \
      || bash "$REPO_ROOT/chapter-14-deployment/stage-3-ship/aws/cloud.sh" controller
    stage_values 4
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}"
    sed "s#zero2ai/dev/frontdoor-redis#$REDIS_SECRET#" "$S4/externalsecret-redis.yaml" | kubectl -n "$NAMESPACE" apply -f -
    kubectl -n "$NAMESPACE" apply -f "$S4/analysis-template.yaml" -f "$S4/rollout.yaml" -f "$S4/hpa.yaml"
    say "Waiting for the Rollout (3 copies sharing Valkey)"
    wait_rollout
    ok "Stage 4 deployed. Try: make test, make load, make release NAME=v2" ;;
  load)
    use_cluster
    key=$(awk '$1=="loadtest"{print $2}' "$KEYS_FILE" 2>/dev/null); [ -n "$key" ] || die "No loadtest key. Run: make keys"
    (cd "$CH/app" && python3 -m frontdoor.loadtest "$(base_url)" "$key" "${2:-400}" "${3:-16}") ;;
  release)
    use_cluster
    name="${2:?which name? cloud.sh release v2 [bad]}"
    extra=()
    [ "${3:-}" = bad ] && extra=(--set env.RAG_URL=http://nowhere.invalid)
    stage_values 4
    helm_deploy "$RELEASE" "$(last_image "$APP")" "${VALUES_ARGS[@]}" \
      --set-string "podAnnotations.zero2ai\.io/release=$name" "${extra[@]}"
    say "The Rollout now moves 1 of 3 copies, then 2, judged by Prometheus. Send traffic: make load"
    kubectl -n "$NAMESPACE" get rollout "$RELEASE" ;;
  down)
    use_cluster
    kubectl -n "$NAMESPACE" delete rollout,hpa "$RELEASE" --ignore-not-found 2>/dev/null || true
    kubectl -n "$NAMESPACE" delete analysistemplate assistant-canary-health --ignore-not-found 2>/dev/null || true
    kubectl -n "$NAMESPACE" delete externalsecret prod-llm-redis --ignore-not-found 2>/dev/null || true
    helm_uninstall "$RELEASE"
    ok "Front door closed. Chapters 16-17, the keys secret and Valkey remain (make down-redis; make down in 16-17)." ;;
  down-redis)
    require_tools "$TF"; tf_init
    "$TF" -chdir="$TF_DIR" destroy -input=false -auto-approve "${TF_VARS[@]}"
    ok "Valkey and its secret destroyed." ;;
  *) sed -n '2,12p' "$0"; exit 1 ;;
esac
