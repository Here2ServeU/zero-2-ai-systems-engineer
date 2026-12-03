###############################################################################
# Stage 4 (AWS): a real database for the model registry.
#
# Until now MLflow kept its notebook (every run, every model version, every
# "champion" label) in a SQLite file on the pod's scratch disk: one restart and
# the bank forgets which model is serving. This adds:
#
#   - PostgreSQL on Amazon RDS, inside the platform's VPC, reachable only from
#     inside that VPC, encrypted, with 7 days of automatic backups
#   - a random password, generated here and stored in Secrets Manager under the
#     prefix the platform's External Secrets controller may read
#     (zero2ai/<env>/...), so no human ever types or sees it
#
# It reads the platform (VPC, subnets) from the running cluster, so it doesn't
# need the Chapter 10 state file. Remove it with: make down-db
###############################################################################

terraform {
  required_version = ">= 1.10"

  backend "s3" {}

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.40, < 6.75"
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
      Chapter     = "13"
      Environment = var.environment
      Owner       = var.owner
      ManagedBy   = "terraform"
    }
  }
}

locals {
  name         = "${var.project_name}-mlflow-${var.environment}"
  cluster_name = "${var.project_name}-eks-${var.environment}"
  secret_name  = "${var.project_name}/${var.environment}/mlflow-db"
  # Private subnets when the platform has them (qa/prod); dev has public
  # subnets only, and the database still gets no public address.
  subnet_ids = length(data.aws_subnets.private.ids) > 0 ? data.aws_subnets.private.ids : data.aws_subnets.all.ids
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

resource "aws_db_subnet_group" "mlflow" {
  name       = local.name
  subnet_ids = local.subnet_ids
}

resource "aws_security_group" "mlflow_db" {
  name        = "${local.name}-db"
  description = "PostgreSQL for MLflow: only from inside the platform VPC"
  vpc_id      = data.aws_vpc.platform.id
}

resource "aws_vpc_security_group_ingress_rule" "postgres_from_vpc" {
  security_group_id = aws_security_group.mlflow_db.id
  description       = "PostgreSQL from pods and nodes in the platform VPC"
  cidr_ipv4         = data.aws_vpc.platform.cidr_block
  from_port         = 5432
  to_port           = 5432
  ip_protocol       = "tcp"
}

resource "random_password" "db" {
  length  = 32
  special = false # letters and digits only: safe inside a connection URL
}

resource "aws_db_instance" "mlflow" {
  identifier     = local.name
  engine         = "postgres"
  engine_version = var.postgres_version
  instance_class = var.instance_class

  db_name  = "mlflow"
  username = "mlflow"
  password = random_password.db.result

  allocated_storage     = 20
  max_allocated_storage = var.max_storage_gb # grows by itself, up to this
  storage_type          = "gp3"
  storage_encrypted     = true

  db_subnet_group_name   = aws_db_subnet_group.mlflow.name
  vpc_security_group_ids = [aws_security_group.mlflow_db.id]
  publicly_accessible    = false
  multi_az               = var.multi_az

  backup_retention_period    = var.backup_days
  backup_window              = "02:00-02:30" # before the Monday 03:00 retrain
  maintenance_window         = "sun:04:00-sun:04:30"
  auto_minor_version_upgrade = true
  copy_tags_to_snapshot      = true

  enabled_cloudwatch_logs_exports     = ["postgresql"]
  iam_database_authentication_enabled = true

  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = !var.final_snapshot
  final_snapshot_identifier = var.final_snapshot ? "${local.name}-final" : null

  #checkov:skip=CKV_AWS_118:Enhanced monitoring needs an extra IAM role and costs extra; CloudWatch basic metrics + logs are enough for a course database
  #checkov:skip=CKV_AWS_354:Performance Insights is off (see CKV_AWS_353), so there is nothing to encrypt
  #checkov:skip=CKV_AWS_353:Performance Insights is a paid extra on this instance class; turn it on for a busy registry
  #checkov:skip=CKV_AWS_157:Multi-AZ is a variable: off in dev (half the price), on in prod.tfvars
  #checkov:skip=CKV_AWS_293:Deletion protection is a variable: off in dev so `make down-db` works, on in prod.tfvars
  #checkov:skip=CKV2_AWS_30:Query logging would record every MLflow query; the postgresql log export already captures errors and slow statements
}

# The connection string the MLflow server needs, in the one place that holds secrets.
resource "aws_secretsmanager_secret" "mlflow_db" {
  name                    = local.secret_name
  description             = "MLflow backend store (PostgreSQL) connection string, Chapter 13"
  recovery_window_in_days = var.environment == "prod" ? 30 : 0

  #checkov:skip=CKV_AWS_149:Encrypted with the AWS-managed key; a customer-managed KMS key adds cost and key policy work beyond this chapter
  #checkov:skip=CKV2_AWS_57:Rotating would need a rotation Lambda that also restarts MLflow; see docs/adr/0003 for the trade-off
}

resource "aws_secretsmanager_secret_version" "mlflow_db" {
  secret_id = aws_secretsmanager_secret.mlflow_db.id
  secret_string = jsonencode({
    MLFLOW_BACKEND_STORE_URI = "postgresql://${aws_db_instance.mlflow.username}:${random_password.db.result}@${aws_db_instance.mlflow.address}:${aws_db_instance.mlflow.port}/${aws_db_instance.mlflow.db_name}?sslmode=require"
  })
}
