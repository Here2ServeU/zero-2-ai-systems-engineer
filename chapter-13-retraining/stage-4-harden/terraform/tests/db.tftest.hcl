# Unit tests with a mock AWS: free, no account needed.
#   cd stage-4-harden/terraform && terraform init -backend=false && terraform test
# They protect the promises: private, encrypted, backed up, secret in the right place.

mock_provider "aws" {
  mock_data "aws_eks_cluster" {
    defaults = {
      vpc_config = [{ vpc_id = "vpc-0123456789abcdef0", subnet_ids = [], security_group_ids = [], cluster_security_group_id = "sg-0123456789abcdef0", endpoint_private_access = true, endpoint_public_access = true, public_access_cidrs = [] }]
    }
  }
  mock_data "aws_vpc" {
    defaults = {
      cidr_block = "10.40.0.0/16"
    }
  }
  mock_data "aws_subnets" {
    defaults = {
      ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"]
    }
  }
  mock_resource "aws_security_group" {
    defaults = {
      id = "sg-0bbbbbbbbbbbbbbb1"
    }
  }
  mock_resource "aws_db_instance" {
    defaults = {
      address = "zero2ai-mlflow-dev.abc123.us-east-1.rds.amazonaws.com"
      port    = 5432
    }
  }
}

mock_provider "random" {}

run "dev_database_is_private_encrypted_and_backed_up" {
  command = apply

  assert {
    condition     = aws_db_instance.mlflow.publicly_accessible == false
    error_message = "The registry database must never get a public address."
  }
  assert {
    condition     = aws_db_instance.mlflow.storage_encrypted
    error_message = "The database must be encrypted at rest."
  }
  assert {
    condition     = aws_db_instance.mlflow.backup_retention_period == 7
    error_message = "dev keeps 7 days of automatic backups."
  }
  assert {
    condition     = aws_vpc_security_group_ingress_rule.postgres_from_vpc.cidr_ipv4 == "10.40.0.0/16" && aws_vpc_security_group_ingress_rule.postgres_from_vpc.from_port == 5432
    error_message = "Only PostgreSQL, only from inside the platform VPC."
  }
  assert {
    condition     = aws_secretsmanager_secret.mlflow_db.name == "zero2ai/dev/mlflow-db"
    error_message = "The secret must sit under zero2ai/<env>/ where External Secrets may read it."
  }
  assert {
    condition     = startswith(jsondecode(aws_secretsmanager_secret_version.mlflow_db.secret_string).MLFLOW_BACKEND_STORE_URI, "postgresql://mlflow:")
    error_message = "The secret holds the MLflow connection string."
  }
  assert {
    condition     = endswith(jsondecode(aws_secretsmanager_secret_version.mlflow_db.secret_string).MLFLOW_BACKEND_STORE_URI, "sslmode=require")
    error_message = "MLflow must talk to the database over TLS."
  }
}

run "prod_has_a_standby_and_cannot_be_deleted_by_accident" {
  command = apply

  variables {
    environment         = "prod"
    multi_az            = true
    backup_days         = 14
    deletion_protection = true
    final_snapshot      = true
  }

  assert {
    condition     = aws_db_instance.mlflow.multi_az && aws_db_instance.mlflow.deletion_protection
    error_message = "prod: standby in a second zone and deletion protection."
  }
  assert {
    condition     = aws_db_instance.mlflow.final_snapshot_identifier == "zero2ai-mlflow-prod-final"
    error_message = "prod takes a final backup on destroy."
  }
  assert {
    condition     = aws_secretsmanager_secret.mlflow_db.recovery_window_in_days == 30
    error_message = "prod secrets can be recovered for 30 days after a delete."
  }
}

run "backups_cannot_be_turned_off" {
  command = plan

  variables {
    backup_days = 0
  }

  expect_failures = [var.backup_days]
}
