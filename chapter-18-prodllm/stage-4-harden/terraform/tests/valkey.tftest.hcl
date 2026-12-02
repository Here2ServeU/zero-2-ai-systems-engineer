# Unit tests with a mock AWS: free, no account needed.
#   cd stage-4-harden/terraform && terraform init -backend=false && terraform test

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
  mock_resource "aws_elasticache_replication_group" {
    defaults = {
      primary_endpoint_address = "master.zero2ai-frontdoor-dev.abc123.use1.cache.amazonaws.com"
    }
  }
}

mock_provider "random" {
  mock_resource "random_password" {
    defaults = {
      result = "testtesttesttesttesttesttesttest" # fake: only for the mock
    }
  }
}

run "dev_is_private_encrypted_and_password_protected" {
  command = apply

  assert {
    condition     = aws_elasticache_replication_group.valkey.engine == "valkey"
    error_message = "Valkey, the open-source Redis."
  }
  assert {
    condition     = aws_elasticache_replication_group.valkey.at_rest_encryption_enabled && aws_elasticache_replication_group.valkey.transit_encryption_enabled
    error_message = "Encrypted at rest and in transit."
  }
  assert {
    condition     = aws_vpc_security_group_ingress_rule.valkey_from_vpc.cidr_ipv4 == "10.40.0.0/16" && aws_vpc_security_group_ingress_rule.valkey_from_vpc.from_port == 6379
    error_message = "Only port 6379, only from inside the platform VPC."
  }
  assert {
    condition     = aws_elasticache_replication_group.valkey.num_cache_clusters == 1 && !aws_elasticache_replication_group.valkey.automatic_failover_enabled
    error_message = "dev: one node, no standby."
  }
  assert {
    condition     = aws_secretsmanager_secret.valkey.name == "zero2ai/dev/frontdoor-redis"
    error_message = "The secret must sit under zero2ai/<env>/ where External Secrets may read it."
  }
  assert {
    condition     = startswith(jsondecode(aws_secretsmanager_secret_version.valkey.secret_string).REDIS_URL, "rediss://:")
    error_message = "The connection string uses TLS (rediss://) and a password."
  }
}

run "prod_has_a_standby_in_another_zone" {
  command = apply

  variables {
    environment   = "prod"
    replicas      = 2
    snapshot_days = 7
  }

  assert {
    condition     = aws_elasticache_replication_group.valkey.automatic_failover_enabled && aws_elasticache_replication_group.valkey.multi_az_enabled
    error_message = "prod: automatic failover to a standby in another zone."
  }
  assert {
    condition     = aws_secretsmanager_secret.valkey.recovery_window_in_days == 30
    error_message = "prod secrets can be recovered for 30 days after a delete."
  }
}

run "four_replicas_is_refused" {
  command = plan

  variables {
    replicas = 4
  }

  expect_failures = [var.replicas]
}
