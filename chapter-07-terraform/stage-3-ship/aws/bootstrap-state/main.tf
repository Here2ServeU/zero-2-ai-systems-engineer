###############################################################################
# Bootstrap: the S3 bucket that stores Terraform state for Chapters 07-09.
#
# Run once. It keeps its OWN state on your laptop (it can't store state in a
# bucket that doesn't exist yet).
#
# Locking: Terraform 1.10+ locks state with a small file next to it in S3
# (use_lockfile = true), so no DynamoDB table is needed any more.
###############################################################################

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.40, < 6.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "zero2ai"
      Chapter   = "07"
      Purpose   = "terraform-state"
      ManagedBy = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}

# Bucket names are global across all of AWS; the account ID makes ours unique.
resource "aws_s3_bucket" "state" {
  # Accepted risks for a personal course account (each one is written down, not ignored):
  #checkov:skip=CKV_AWS_18:Access logs need a second bucket; versioning + CloudTrail cover who changed state.
  #checkov:skip=CKV_AWS_144:Cross-region replication doubles cost; state can be rebuilt with terraform import.
  #checkov:skip=CKV_AWS_145:SSE-S3 (AES256) is used; a customer KMS key costs $1/month and adds key management.
  #checkov:skip=CKV2_AWS_62:No consumer for event notifications in this course.
  bucket = "zero2ai-tfstate-${data.aws_caller_identity.current.account_id}-${var.aws_region}"

  # Versioning is on, so a plain destroy would fail with BucketNotEmpty.
  # force_destroy lets `make down-state` clean up a course account.
  # Never set this on a team's real state bucket.
  force_destroy = var.allow_destroy
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "state" {
  bucket = aws_s3_bucket.state.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# Refuse any request that isn't encrypted in transit.
data "aws_iam_policy_document" "tls_only" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.state.arn,
      "${aws_s3_bucket.state.arn}/*",
    ]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "state" {
  bucket = aws_s3_bucket.state.id
  policy = data.aws_iam_policy_document.tls_only.json

  depends_on = [aws_s3_bucket_public_access_block.state]
}

# Old state versions are kept 90 days, then deleted, so storage stays tiny.
resource "aws_s3_bucket_lifecycle_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    id     = "expire-old-state-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 90
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}
