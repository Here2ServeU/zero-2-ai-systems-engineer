#!/usr/bin/env bash
# check-aws-permissions.sh [env]: asks AWS, BEFORE anything is built, whether
# your login may do what platform-up.sh, make build, put-llm-secret.sh and
# platform-down.sh need. Free, about 10 seconds, and it changes nothing: it uses
# the IAM policy simulator, which only answers "would this be allowed?".
#
# Why: without it, a missing permission shows up 10-15 minutes into
# `terraform apply`, with half the platform already built (and billing).
#
# The course's login, the zero2ai-admin user with AdministratorAccess
# (chapter-07-terraform/stage-3-ship/aws/ACCOUNT_SETUP.md), always passes.
# Reusing an older IAM user with hand-picked policies is what usually fails.
#
# It also checks your account's plan. AWS's Free plan (Chapter 07) only
# launches Free Tier instance types, so platform-up.sh then uses
# terraform/eks/environments/free-plan.tfvars for the nodes; this makes sure
# that instance type is Free Tier eligible in your region.
#
# platform-up.sh runs this first. To skip the permission part (for example, your
# policies use conditions the simulator can't see): export SKIP_AWS_PERMISSION_CHECK=1
set -euo pipefail
ENV="${1:-${ENV:-dev}}"; export ENV
source "$(dirname "$0")/lib.sh"
require_tools aws

say "Checking your AWS account and permissions for the $ENV platform (asks AWS, changes nothing)"

caller=$(aws sts get-caller-identity --query Arn --output text 2>/dev/null) \
  || die "Not logged in to AWS. Log in first: aws login --profile zero2ai   (Chapter 07, ACCOUNT_SETUP.md)"

# Free or Paid plan? -----------------------------------------------------------
FREE_TFVARS="$TF_DIR/eks/environments/free-plan.tfvars"
case "$(aws_account_plan)" in
  FREE)
    node_type=$(sed -n 's/^node_instance_types *= *\["\([^"]*\)".*/\1/p' "$FREE_TFVARS")
    [ -n "$node_type" ] || die "Couldn't read node_instance_types from $FREE_TFVARS"
    if out=$(aws ec2 describe-instance-types --region "$AWS_REGION" --instance-types "$node_type" \
          --filters Name=free-tier-eligible,Values=true \
          --query 'InstanceTypes[].InstanceType' --output text 2>&1); then
      if [ "$out" != "$node_type" ]; then
        eligible=$(aws ec2 describe-instance-types --region "$AWS_REGION" \
          --filters Name=free-tier-eligible,Values=true \
          --query 'InstanceTypes[].InstanceType' --output text 2>/dev/null | tr '\t' ' ')
        die "Your AWS account is on the Free plan, and $node_type is not Free Tier eligible in $AWS_REGION.
  Free Tier types here: ${eligible:-none found}
  Put one with at least 4 GiB of memory in $FREE_TFVARS
  (c7i-flex.large or m7i-flex.large), or use the course's region: export AWS_REGION=us-east-1
  Nothing was built."
      fi
      ok "AWS Free plan: the nodes will be $node_type On-Demand (Free Tier eligible), paid from your credits"
    else
      case "$out" in
        *InvalidInstanceType*)
          die "Your AWS account is on the Free plan, and $node_type isn't offered in $AWS_REGION.
  Use the course's region (export AWS_REGION=us-east-1) or change $FREE_TFVARS. Nothing was built." ;;
        *) warn "Couldn't check that $node_type is Free Tier eligible in $AWS_REGION, so that check is skipped: $out" ;;
      esac
    fi ;;
  PAID)
    ok "AWS Paid plan: the nodes use environments/$ENV.tfvars" ;;
  *)
    warn "Couldn't tell whether your AWS account is on the Free or Paid plan. Fine if it was opened before 15 July 2025."
    warn "Opened later? Update the AWS CLI to 2.32+ (Chapter 07, Part E1), or say which plan: export AWS_ACCOUNT_PLAN=FREE"
    warn "Otherwise, on the Free plan, the node group fails 15 minutes in with 'not eligible for Free Tier'." ;;
esac

# Permissions --------------------------------------------------------------------
if [ -n "${SKIP_AWS_PERMISSION_CHECK:-}" ]; then
  warn "Skipping the AWS permission check (SKIP_AWS_PERMISSION_CHECK is set)."
  exit 0
fi

# An ARN is  arn:<partition>:<service>:<region>:<account>:<resource>
IFS=: read -r _ P _ _ A _ <<EOF
$caller
EOF

# The simulator needs the IAM user or role behind your login.
case "$caller" in
  *:root)
    warn "You are logged in as the account's ROOT user. It may do everything, but use zero2ai-admin day to day (Chapter 07)."
    exit 0 ;;
  *:user/*)
    principal="$caller" ;;
  *:assumed-role/*)   # SSO or an assumed role: arn:aws:sts::<account>:assumed-role/<role>/<session>
    role="${caller#*:assumed-role/}"; role="${role%%/*}"
    principal=$(aws iam get-role --role-name "$role" --query Role.Arn --output text 2>/dev/null) || principal="" ;;
  *)
    principal="" ;;
esac
if [ -z "$principal" ]; then
  warn "Couldn't tell which IAM user or role '$caller' is, so the permission check is skipped."
  exit 0
fi

R="$AWS_REGION"
C="$CLUSTER_NAME"                                   # zero2ai-eks-<env>
TFVARS="$TF_DIR/eks/environments/$ENV.tfvars"
tfvar_true() { grep -Eq "^[[:space:]]*$1[[:space:]]*=[[:space:]]*true" "$TFVARS" 2>/dev/null; }

MISSING=""
# need <resource-arn> <action>...
# Asks the simulator about each action on a resource named the way Terraform
# names it, so a policy limited to zero2ai-* resources is judged correctly.
# The resource must be the KIND the action works on (a node group ARN for
# DescribeNodegroup, "*" for actions like CreateCluster that act on no existing
# resource); otherwise the simulator says "denied" even for an administrator.
need() {
  local resource="$1" out; shift
  if ! out=$(aws iam simulate-principal-policy --policy-source-arn "$principal" \
        --resource-arns "$resource" --action-names "$@" \
        --query "EvaluationResults[?EvalDecision!='allowed'].EvalActionName" \
        --output text 2>&1); then
    # The check is a safety net: if it can't run, say so and let Terraform go ahead.
    case "$out" in
      *AccessDenied*|*"not authorized"*)
        warn "Your login may not use the IAM policy simulator (iam:SimulatePrincipalPolicy), so the permission check is skipped." ;;
      *)
        warn "The permission check couldn't run, so it is skipped: $out" ;;
    esac
    exit 0
  fi
  if [ -n "$out" ] && [ "$out" != "None" ]; then MISSING="$MISSING $out"; fi
}

# Terraform state backend (terraform/backend): S3 bucket + DynamoDB lock table.
need "arn:$P:s3:::$PROJECT-eks-tfstate-$A" \
  s3:CreateBucket s3:ListBucket s3:PutBucketTagging s3:PutBucketVersioning \
  s3:PutEncryptionConfiguration s3:PutBucketPublicAccessBlock
need "arn:$P:s3:::$PROJECT-eks-tfstate-$A/*" s3:GetObject s3:PutObject
need "arn:$P:dynamodb:$R:$A:table/$PROJECT-eks-terraform-locks" \
  dynamodb:CreateTable dynamodb:DescribeTable dynamodb:TagResource \
  dynamodb:GetItem dynamodb:PutItem dynamodb:DeleteItem

# Network (modules/vpc). Its pieces get random IDs, so ask about any resource.
need "*" \
  ec2:CreateVpc ec2:ModifyVpcAttribute ec2:DescribeVpcs ec2:DeleteVpc \
  ec2:CreateSubnet ec2:DeleteSubnet ec2:DescribeAvailabilityZones \
  ec2:CreateInternetGateway ec2:AttachInternetGateway ec2:DetachInternetGateway ec2:DeleteInternetGateway \
  ec2:CreateRouteTable ec2:CreateRoute ec2:AssociateRouteTable ec2:DisassociateRouteTable ec2:DeleteRouteTable \
  ec2:CreateTags
if tfvar_true private_nodes; then   # qa/prod: nodes in private subnets behind a NAT gateway
  need "*" ec2:AllocateAddress ec2:ReleaseAddress ec2:CreateNatGateway ec2:DeleteNatGateway
fi

# The cluster, its node group, add-ons, admin access and Pod Identity (modules/eks).
# Each kind has its own ARN; the IDs at the end are made up (real ones are random).
EKS="arn:$P:eks:$R:$A"
ID="00000000-0000-0000-0000-000000000000"
need "*" eks:CreateCluster
need "$EKS:cluster/$C" \
  eks:DescribeCluster eks:TagResource eks:DeleteCluster eks:CreateNodegroup \
  eks:CreateAddon eks:CreateAccessEntry eks:CreatePodIdentityAssociation
need "$EKS:nodegroup/$C/$C-default/$ID" eks:DescribeNodegroup eks:DeleteNodegroup
need "$EKS:addon/$C/vpc-cni/$ID" eks:DescribeAddon eks:DeleteAddon
need "$EKS:access-entry/$C/user/$A/someone/$ID" eks:AssociateAccessPolicy eks:DeleteAccessEntry
need "$EKS:podidentityassociation/$C/a-$ID" eks:DeletePodIdentityAssociation

# Control-plane log group (modules/eks; created in every environment).
need "*" logs:DescribeLogGroups
need "arn:$P:logs:$R:$A:log-group:/aws/eks/$C/cluster:*" \
  logs:CreateLogGroup logs:PutRetentionPolicy logs:TagResource logs:DeleteLogGroup

if tfvar_true enable_secrets_encryption; then   # qa/prod: a KMS key encrypts Kubernetes Secrets
  need "*" \
    kms:CreateKey kms:DescribeKey kms:GetKeyPolicy kms:GetKeyRotationStatus kms:EnableKeyRotation \
    kms:ListResourceTags kms:TagResource kms:CreateGrant kms:ScheduleKeyDeletion \
    kms:CreateAlias kms:ListAliases kms:DeleteAlias
fi

# IAM roles: cluster, nodes, and one Pod Identity role per add-on/app.
need "arn:$P:iam::$A:role/$C-alb-controller" \
  iam:CreateRole iam:GetRole iam:TagRole iam:PassRole iam:DeleteRole \
  iam:PutRolePolicy iam:GetRolePolicy iam:DeleteRolePolicy \
  iam:AttachRolePolicy iam:DetachRolePolicy \
  iam:ListRolePolicies iam:ListAttachedRolePolicies iam:ListInstanceProfilesForRole

# Image registries (modules/ecr) and `make build` logging in and pushing to them.
need "*" ecr:GetAuthorizationToken
need "arn:$P:ecr:$R:$A:repository/$PROJECT-$ENV/fraud-api" \
  ecr:CreateRepository ecr:DescribeRepositories ecr:TagResource ecr:ListTagsForResource \
  ecr:PutLifecyclePolicy ecr:GetLifecyclePolicy ecr:DeleteRepository \
  ecr:BatchCheckLayerAvailability ecr:InitiateLayerUpload \
  ecr:UploadLayerPart ecr:CompleteLayerUpload ecr:PutImage

# MLflow artifacts bucket (Chapter 13). Terraform reads many bucket settings back after creating it.
need "arn:$P:s3:::$C-mlflow-$A" \
  s3:CreateBucket s3:DeleteBucket s3:ListBucket s3:PutBucketTagging s3:GetBucketTagging \
  s3:PutBucketPublicAccessBlock s3:GetBucketPublicAccessBlock \
  s3:PutEncryptionConfiguration s3:GetEncryptionConfiguration \
  s3:GetBucketPolicy s3:GetBucketAcl s3:GetBucketCORS s3:GetBucketWebsite s3:GetBucketVersioning \
  s3:GetAccelerateConfiguration s3:GetBucketRequestPayment s3:GetBucketLogging \
  s3:GetLifecycleConfiguration s3:GetReplicationConfiguration s3:GetBucketObjectLockConfiguration

# LLM API key secret (Chapters 16-18) and put-llm-secret.sh. Real secret ARNs
# end in a random 6-character suffix, like the made-up one here.
need "arn:$P:secretsmanager:$R:$A:secret:$PROJECT/$ENV/llm-api-keys-AbCdEf" \
  secretsmanager:CreateSecret secretsmanager:TagResource secretsmanager:DescribeSecret \
  secretsmanager:GetResourcePolicy secretsmanager:PutSecretValue secretsmanager:DeleteSecret

# A ready-to-attach policy with exactly what's missing (git-ignored folder).
POLICY="$STATE_DIR/missing-aws-permissions.json"

if [ -z "$MISSING" ]; then
  rm -f "$POLICY"   # left over from an earlier failed check
  ok "Your AWS login may do everything the $ENV platform needs ($caller)"
  exit 0
fi

# shellcheck disable=SC2086  # split the list on purpose
list=$(printf '%s\n' $MISSING | sort -u)
count=$(printf '%s\n' "$list" | wc -l | tr -d ' ')

mkdir -p "$STATE_DIR"
{
  printf '{\n  "Version": "2012-10-17",\n  "Statement": [\n    {\n      "Effect": "Allow",\n      "Action": [\n'
  printf '%s\n' "$list" | sed 's/.*/        "&",/' | sed '$ s/,$//'
  printf '      ],\n      "Resource": "*"\n    }\n  ]\n}\n'
} > "$POLICY"

name="${principal##*/}"
case "$principal" in
  *:user/*) attach="aws iam attach-user-policy --user-name $name" ;;
  *)        attach="aws iam attach-role-policy --role-name $name" ;;
esac

{
  echo
  echo "Your AWS login is missing $count permission(s) the platform needs:"
  echo "  login: $caller"
  printf '%s\n' "$list" | sed 's/^/    - /'
  echo
  echo "Without them, terraform apply stops partway, with paid resources already running."
  echo "Fix it one of two ways, then run this check again:"
  echo
  echo "  1. Use the course's login: the zero2ai-admin user with AdministratorAccess"
  echo "     (chapter-07-terraform/stage-3-ship/aws/ACCOUNT_SETUP.md)."
  echo
  echo "  2. Keep this login and add what's missing. The policy is ready in"
  echo "     $POLICY"
  echo "     Someone allowed to change IAM can attach it as a managed policy:"
  echo "       aws iam create-policy --policy-name zero2ai-platform-extra --policy-document file://$POLICY"
  echo "       $attach --policy-arn arn:$P:iam::$A:policy/zero2ai-platform-extra"
  echo "     If AWS says LimitExceeded (a user holds at most 10 managed policies and 2,048 bytes"
  echo "     of inline policy), attach it to one of the user's groups with attach-group-policy."
  echo
  echo "  Check again:  bash chapter-10-kubernetes/scripts/check-aws-permissions.sh $ENV"
} >&2
die "AWS permissions missing; nothing was built."
