###############################################################################
# Stage 3 (AWS): give the robot inspector a badge, and a place to put images.
#
#   1. Trust GitHub's OIDC tokens (one per account).
#   2. Three roles, each usable ONLY by this repository, in one situation:
#        release  -> push images to ONE ECR repository     (environment aws-release)
#        plan     -> read-only Terraform plan for Chapter 08 (pull requests, main)
#        apply    -> change Chapter 08 resources            (environment aws-dev)
#   3. An ECR repository: tags can't be overwritten, every push is scanned,
#      old images are cleaned up automatically.
#
# No access keys are created. GitHub gets 1-hour credentials per run.
###############################################################################

terraform {
  required_version = ">= 1.10"

  backend "s3" {}

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.40, < 6.76"
    }
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = {
      Project   = "zero2ai"
      Chapter   = "09"
      Owner     = var.owner
      ManagedBy = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  account   = data.aws_caller_identity.current.account_id
  partition = data.aws_partition.current.partition
  issuer    = "token.actions.githubusercontent.com"
  repo      = "repo:${var.github_repository}"
  oidc_arn = (var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn :
  "arn:${local.partition}:iam::${local.account}:oidc-provider/${local.issuer}")
}

# ---------------------------------------------------------------- 1. trust GitHub
resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url            = "https://${local.issuer}"
  client_id_list = ["sts.amazonaws.com"]
  # AWS no longer checks these for GitHub, but the API still asks for them.
  thumbprint_list = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd",
  ]
}

# One trust policy per role: "only tokens from THIS repo, in THIS situation".
# Written with jsonencode so you can read the exact JSON AWS receives.
locals {
  trust_subjects = {
    release = ["${local.repo}:environment:aws-release"]
    plan    = ["${local.repo}:pull_request", "${local.repo}:ref:refs/heads/main"]
    apply   = ["${local.repo}:environment:aws-dev"]
  }

  trust = {
    for role, subjects in local.trust_subjects : role => jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Effect    = "Allow"
        Action    = "sts:AssumeRoleWithWebIdentity"
        Principal = { Federated = local.oidc_arn }
        Condition = {
          StringEquals = {
            "${local.issuer}:aud" = "sts.amazonaws.com"
            "${local.issuer}:sub" = subjects
          }
        }
      }]
    })
  }
}

# ---------------------------------------------------------------- 3. registry
resource "aws_ecr_repository" "app" {
  #checkov:skip=CKV_AWS_136:AES256 (AWS-managed) encryption is used; a customer KMS key adds cost and key management.
  name                 = var.ecr_repository
  image_tag_mutability = "IMMUTABLE" # sha-abc123 always means the same bytes
  force_delete         = var.allow_destroy

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name
  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Delete untagged images (cosign signatures are tagged) after 7 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 7
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep the newest ${var.keep_images} images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.keep_images
        }
        action = { type = "expire" }
      },
    ]
  })
}

# ---------------------------------------------------------------- 2a. release
resource "aws_iam_role" "release" {
  name                 = "zero2ai-ch09-gha-release"
  assume_role_policy   = local.trust["release"]
  max_session_duration = 3600
}

locals {
  release_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "LogInToECR"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*" # this action has no resource-level control
      },
      {
        Sid    = "PushAndReadThisRepositoryOnly"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:CompleteLayerUpload",
          "ecr:DescribeImages",
          "ecr:GetDownloadUrlForLayer",
          "ecr:InitiateLayerUpload",
          "ecr:PutImage",
          "ecr:UploadLayerPart",
        ]
        Resource = aws_ecr_repository.app.arn
      },
    ]
  })
}

resource "aws_iam_role_policy" "release" {
  name   = "push-fraud-api"
  role   = aws_iam_role.release.id
  policy = local.release_policy
}

# ---------------------------------------------------------------- 2b. plan
resource "aws_iam_role" "plan" {
  name                 = "zero2ai-ch09-gha-plan"
  assume_role_policy   = local.trust["plan"]
  max_session_duration = 3600
}

resource "aws_iam_role_policy_attachment" "plan_readonly" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/ReadOnlyAccess"
}

# Plan must read state and write the small lock file next to it.
locals {
  bucket_arn = "arn:${local.partition}:s3:::${var.state_bucket}"
  plan_state_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Sid = "ListStateBucket", Effect = "Allow", Action = "s3:ListBucket", Resource = local.bucket_arn },
      { Sid = "ReadChapter08State", Effect = "Allow", Action = "s3:GetObject", Resource = "${local.bucket_arn}/ch08/*" },
      {
        Sid      = "LockChapter08State"
        Effect   = "Allow"
        Action   = ["s3:PutObject", "s3:DeleteObject"]
        Resource = "${local.bucket_arn}/ch08/*.tflock"
      },
    ]
  })
}

resource "aws_iam_role_policy" "plan_state" {
  name   = "terraform-state-ch08"
  role   = aws_iam_role.plan.id
  policy = local.plan_state_policy
}

# ---------------------------------------------------------------- 2c. apply
resource "aws_iam_role" "apply" {
  name                 = "zero2ai-ch09-gha-apply"
  assume_role_policy   = local.trust["apply"]
  max_session_duration = 3600
}

# Broad on purpose for EC2/VPC/ELB/CloudWatch (what Chapter 08 builds), but
# IAM is fenced: it may only touch roles and profiles named zero2ai-ch08-*.
resource "aws_iam_role_policy_attachment" "apply_power_user" {
  role       = aws_iam_role.apply.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/PowerUserAccess"
}

locals {
  apply_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ManageChapter08RolesOnly"
        Effect = "Allow"
        Action = [
          "iam:AddRoleToInstanceProfile",
          "iam:AttachRolePolicy",
          "iam:CreateInstanceProfile",
          "iam:CreateRole",
          "iam:DeleteInstanceProfile",
          "iam:DeleteRole",
          "iam:DeleteRolePolicy",
          "iam:DetachRolePolicy",
          "iam:GetInstanceProfile",
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:ListAttachedRolePolicies",
          "iam:ListInstanceProfilesForRole",
          "iam:ListRolePolicies",
          "iam:PassRole",
          "iam:PutRolePolicy",
          "iam:RemoveRoleFromInstanceProfile",
          "iam:TagInstanceProfile",
          "iam:TagRole",
          "iam:UntagRole",
        ]
        Resource = [
          "arn:${local.partition}:iam::${local.account}:role/zero2ai-ch08-*",
          "arn:${local.partition}:iam::${local.account}:instance-profile/zero2ai-ch08-*",
        ]
      },
      {
        Sid       = "ServiceLinkedRolesForELBAndAutoScaling"
        Effect    = "Allow"
        Action    = "iam:CreateServiceLinkedRole"
        Resource  = "*"
        Condition = { StringEquals = { "iam:AWSServiceName" = ["elasticloadbalancing.amazonaws.com", "autoscaling.amazonaws.com"] } }
      },
      {
        Sid      = "WriteChapter08State"
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = "${local.bucket_arn}/ch08/*"
      },
    ]
  })
}

resource "aws_iam_role_policy" "apply_iam" {
  name   = "chapter-08-iam-and-state"
  role   = aws_iam_role.apply.id
  policy = local.apply_policy
}
