###############################################################################
# Stage 4 (AWS): one shared memory for every copy of the front door.
#
# Budgets, rate limits and the answer cache must be the same for every copy,
# or a caller gets 3x the budget by hitting 3 copies. This adds:
#
#   - Valkey (open-source Redis) on Amazon ElastiCache, inside the platform VPC,
#     reachable only from inside it, encrypted at rest and in transit, with a
#     password; a standby copy in another zone in prod
#   - the connection string, password included, in Secrets Manager under the
#     prefix External Secrets may read (zero2ai/<env>/frontdoor-redis)
#
# Remove it with: make down-redis
###############################################################################

terraform {
  required_version = ">= 1.10"

  backend "s3" {}

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.80, < 6.75"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6, < 4.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = {
      Project     = var.project_name
      Chapter     = "18"
      Environment = var.environment
      Owner       = var.owner
      ManagedBy   = "terraform"
    }
  }
}

locals {
  name         = "${var.project_name}-frontdoor-${var.environment}"
  cluster_name = "${var.project_name}-eks-${var.environment}"
  secret_name  = "${var.project_name}/${var.environment}/frontdoor-redis"
  subnet_ids   = length(data.aws_subnets.private.ids) > 0 ? data.aws_subnets.private.ids : data.aws_subnets.all.ids
  ha           = var.replicas > 1
}

data "aws_eks_cluster" "platform" {
  name = local.cluster_name
}

data "aws_vpc" "platform" {
  id = data.aws_eks_cluster.platform.vpc_config[0].vpc_id
}

data "aws_subnets" "all" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.platform.id]
  }
}

data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.platform.id]
  }
  filter {
    name   = "tag:Name"
    values = ["*-private-*"]
  }
}

resource "aws_elasticache_subnet_group" "valkey" {
  name       = local.name
  subnet_ids = local.subnet_ids
}

resource "aws_security_group" "valkey" {
  name        = "${local.name}-valkey"
  description = "Valkey for the front door: only from inside the platform VPC"
  vpc_id      = data.aws_vpc.platform.id
}

resource "aws_vpc_security_group_ingress_rule" "valkey_from_vpc" {
  security_group_id = aws_security_group.valkey.id
  description       = "Valkey from pods and nodes in the platform VPC"
  cidr_ipv4         = data.aws_vpc.platform.cidr_block
  from_port         = 6379
  to_port           = 6379
  ip_protocol       = "tcp"
}

resource "random_password" "auth" {
  length  = 32
  special = false # letters and digits only: safe inside a connection URL
}

resource "aws_elasticache_replication_group" "valkey" {
  replication_group_id = local.name
  description          = "Front door budgets, rate limits and cache (Chapter 18)"
  engine               = "valkey"
  engine_version       = var.engine_version
  node_type            = var.node_type
  port                 = 6379

  num_cache_clusters         = var.replicas
  automatic_failover_enabled = local.ha
  multi_az_enabled           = local.ha

  subnet_group_name  = aws_elasticache_subnet_group.valkey.name
  security_group_ids = [aws_security_group.valkey.id]

  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
  auth_token                 = random_password.auth.result

  snapshot_retention_limit   = var.snapshot_days
  auto_minor_version_upgrade = true
  apply_immediately          = true

  #checkov:skip=CKV_AWS_191:Encrypted at rest with the AWS-managed key; a customer-managed KMS key adds cost and key-policy work beyond this chapter
  #checkov:skip=CKV2_AWS_50:Multi-AZ follows var.replicas: one node in dev (half the price), two in prod.tfvars
}

resource "aws_secretsmanager_secret" "valkey" {
  name                    = local.secret_name
  description             = "Front door Valkey connection string (Chapter 18)"
  recovery_window_in_days = var.environment == "prod" ? 30 : 0

  #checkov:skip=CKV_AWS_149:Encrypted with the AWS-managed key; see the Valkey note above
  #checkov:skip=CKV2_AWS_57:Rotating the auth token needs a coordinated ElastiCache change and restart; see docs/runbook.md
}

resource "aws_secretsmanager_secret_version" "valkey" {
  secret_id = aws_secretsmanager_secret.valkey.id
  secret_string = jsonencode({
    # rediss:// = TLS. The front door's client verifies the server's certificate.
    REDIS_URL = "rediss://:${random_password.auth.result}@${aws_elasticache_replication_group.valkey.primary_endpoint_address}:6379/0"
  })
}
