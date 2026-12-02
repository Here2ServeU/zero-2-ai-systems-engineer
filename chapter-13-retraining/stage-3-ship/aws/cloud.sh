#!/usr/bin/env bash
# Chapter 13 on the EKS platform. `make` calls this; you can too.
#   cloud.sh build     build both images (linux/amd64) and push to ECR: mlflow, retrain
#   cloud.sh ship      Stage 3: MLflow (files in S3) + the weekly retrain CronJob
#   cloud.sh run [world]  run the retrain job now (world: baseline | shifted, default shifted)
#   cloud.sh status    which version is champion / candidate / previous
#   cloud.sh ui        open the MLflow UI on http://localhost:5013 (Ctrl+C to close)
#   cloud.sh db        Stage 4, part 1: PostgreSQL on RDS + its secret (Terraform, ~10 minutes)
#   cloud.sh harden    Stage 4, part 2: MLflow on RDS (2 copies) + human approval + alerts
#   cloud.sh approve <version>   candidate -> champion   |  cloud.sh rollback   champion <-> previous
#   cloud.sh down      remove both releases (keeps the database: cloud.sh down-db)
#   cloud.sh down-db   destroy the RDS database and its secret
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CH="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../../chapter-10-kubernetes/scripts/lib.sh
source "$CH/../chapter-10-kubernetes/scripts/lib.sh"

DB_TF="$CH/stage-4-harden/terraform"
TF="${TF:-terraform}"

bucket() {
  echo "${PROJECT}-eks-${ENV}-mlflow-$(aws_account_id)"
}

deploy_mlflow() {   # deploy_mlflow <stage dirs...> [-- extra helm args]
  local dirs=() extra=()
  while [ $# -gt 0 ] && [ "$1" != "--" ]; do dirs+=("$1"); shift; done
  [ "${1:-}" = "--" ] && shift && extra=("$@")
  values_args "${dirs[@]}"
  helm_deploy mlflow "$(last_image mlflow)" "${VALUES_ARGS[@]}" \
    --set env.MLFLOW_ARTIFACTS_DESTINATION="s3://$(bucket)/artifacts" \
    --set env.AWS_DEFAULT_REGION="$AWS_REGION" "${extra[@]}" --atomic
}

deploy_retrain() {
  local image; image="$(last_image retrain)"
  values_args "$@"
  helm_deploy retrain "$image" "${VALUES_ARGS[@]}" --set env.GIT_SHA="${image##*:}" --atomic
}

in_job() {   # run a one-off command in the retrain image, inside the cluster
  local name; name="retrain-cli-$(date +%s)"
  kubectl -n "$NAMESPACE" run "$name" --image="$(last_image retrain)" --restart=Never --rm -i --quiet \
    --env=MLFLOW_TRACKING_URI=http://mlflow --env=HOME=/tmp \
    --overrides='{"spec":{"securityContext":{"runAsNonRoot":true,"runAsUser":10001,"seccompProfile":{"type":"RuntimeDefault"}}}}' \
    -- "$@"
}

run_now() {
  local world="${1:-shifted}" name; name="retrain-now-$(date +%s)"
  say "Running the weather station now on '$world' data (job $name)"
  kubectl -n "$NAMESPACE" create job "$name" --from=cronjob/retrain --dry-run=client -o yaml \
    | sed "s|value: synthetic:shifted|value: synthetic:$world|" \
    | kubectl apply -f - >/dev/null
  # Complete = 0 (nothing to do / promoted / waiting for approval); Failed = 2 (rejected) or 1 (error).
  kubectl -n "$NAMESPACE" wait --for=jsonpath='{.status.conditions[0].status}'=True "job/$name" --timeout=10m >/dev/null || true
  say "Its audit line"
  kubectl -n "$NAMESPACE" logs "job/$name" | tail -1 | python3 -m json.tool
}

tf_init() {
  local backend_dir="$REPO_ROOT/chapter-10-kubernetes/terraform/backend" state
  state=$("$TF" -chdir="$backend_dir" output -raw state_bucket) \
    || die "No Chapter 10 state bucket. Build the platform first: cd chapter-10-kubernetes && make platform-up"
  "$TF" -chdir="$DB_TF" init -input=false -reconfigure \
    -backend-config="bucket=$state" -backend-config="key=ch13/$ENV/terraform.tfstate" \
    -backend-config="region=$AWS_REGION" -backend-config="dynamodb_table=zero2ai-eks-terraform-locks" \
    -backend-config="encrypt=true" >/dev/null
}

tf_vars() {
  TF_VARS=(-var "environment=$ENV" -var "aws_region=$AWS_REGION")
  if [ "$ENV" = "prod" ]; then TF_VARS+=(-var-file="$DB_TF/prod.tfvars"); fi
}

case "${1:-}" in
  build)
    use_cluster
    build_push mlflow "$CH/mlflow-server"
    build_push retrain "$CH/app" ;;
  ship)
    use_cluster
    deploy_mlflow "$CH/stage-2-cloud-ready/mlflow" "$HERE/mlflow"
    helm test mlflow -n "$NAMESPACE" --logs >/dev/null && ok "MLflow answers inside the cluster"
    deploy_retrain "$CH/stage-2-cloud-ready/retrain" "$HERE/retrain"
    ok "Stage 3 deployed: MLflow (model files in s3://$(bucket)/artifacts) + weekly retrain. Try: make run" ;;
  run) use_cluster; run_now "${2:-shifted}" ;;
  status) use_cluster; in_job python -m retrain.models status ;;
  approve) use_cluster; [ -n "${2:-}" ] || die "Which version? cloud.sh approve <version>"; in_job python -m retrain.models approve "$2" ;;
  rollback) use_cluster; in_job python -m retrain.models rollback ;;
  ui)
    use_cluster
    say "MLflow UI: http://localhost:5013  (Ctrl+C to close the tunnel)"
    kubectl -n "$NAMESPACE" port-forward svc/mlflow 5013:80 ;;
  db)
    require_tools "$TF"
    tf_init; tf_vars
    "$TF" -chdir="$DB_TF" apply -input=false "${TF_VARS[@]}"
    ok "Database ready. Secret: $("$TF" -chdir="$DB_TF" output -raw secret_name). Next: make harden" ;;
  harden)
    use_cluster
    kubectl get crd externalsecrets.external-secrets.io >/dev/null 2>&1 \
      || die "External Secrets isn't installed (it comes with chapter-10-kubernetes platform-up)"
    aws secretsmanager describe-secret --secret-id "${PROJECT}/${ENV}/mlflow-db" --region "$AWS_REGION" >/dev/null 2>&1 \
      || die "No database secret yet. Run: make db"
    # One copy first, so only one pod creates the tables in the new database; then two.
    deploy_mlflow "$CH/stage-2-cloud-ready/mlflow" "$HERE/mlflow" "$CH/stage-4-harden/mlflow" -- \
      --set externalSecret.remoteKey="${PROJECT}/${ENV}/mlflow-db" --set externalSecret.region="$AWS_REGION" \
      --set replicaCount=1 --set pdb.enabled=false
    deploy_mlflow "$CH/stage-2-cloud-ready/mlflow" "$HERE/mlflow" "$CH/stage-4-harden/mlflow" -- \
      --set externalSecret.remoteKey="${PROJECT}/${ENV}/mlflow-db" --set externalSecret.region="$AWS_REGION"
    deploy_retrain "$CH/stage-2-cloud-ready/retrain" "$HERE/retrain" "$CH/stage-4-harden/retrain"
    warn "The registry is now in PostgreSQL: it starts empty. The first run makes a new v1."
    ok "Stage 4 deployed: registry on RDS, 2 MLflow copies, human approval, alerts." ;;
  down)
    use_cluster
    helm_uninstall retrain
    helm_uninstall mlflow
    ok "Releases removed. Model files stay in S3 (deleted with the platform); the database stays (make down-db)." ;;
  down-db)
    require_tools "$TF"
    tf_init; tf_vars
    "$TF" -chdir="$DB_TF" destroy -input=false -auto-approve "${TF_VARS[@]}"
    ok "Database and secret destroyed." ;;
  *) sed -n '2,13p' "$0"; exit 1 ;;
esac
