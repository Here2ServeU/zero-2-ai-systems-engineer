# Unit tests with a mock AWS: free, no account needed.
#   cd stage-2-cloud-ready/modules/network && terraform init && terraform test

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/test-flow-logs"
    }
  }
  mock_resource "aws_cloudwatch_log_group" {
    defaults = {
      arn = "arn:aws:logs:us-east-1:123456789012:log-group:test"
    }
  }
}

variables {
  name = "zero2ai-ch08-test"
}

run "dev_defaults_are_free_of_nat" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  assert {
    condition     = length(aws_nat_gateway.this) == 0
    error_message = "Dev must not create NAT gateways (they cost money every hour)."
  }

  assert {
    condition     = length(aws_subnet.public) == 2 && length(aws_subnet.private) == 2
    error_message = "Default is one public and one private subnet in each of 2 AZs."
  }

  assert {
    condition     = aws_subnet.public[0].availability_zone != aws_subnet.public[1].availability_zone
    error_message = "Subnets must be in different AZs."
  }

  assert {
    condition     = length(aws_flow_log.this) == 0
    error_message = "Flow logs are a Stage 4 setting."
  }
}

run "subnets_never_overlap" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  variables {
    az_count = 3
  }

  assert {
    condition     = length(distinct(concat(aws_subnet.public[*].cidr_block, aws_subnet.private[*].cidr_block))) == 6
    error_message = "All six subnets must have different address ranges."
  }

  assert {
    condition     = aws_subnet.private[0].cidr_block == "10.80.100.0/24"
    error_message = "Private subnets start at 10.x.100.0/24."
  }
}

run "prod_has_one_nat_per_az" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  variables {
    az_count  = 3
    nat_mode  = "per_az"
    flow_logs = true
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 3
    error_message = "per_az must create one NAT gateway in each AZ."
  }

  assert {
    condition     = length(aws_route.private_nat) == 3
    error_message = "Each private route table needs a route to a NAT."
  }

  assert {
    condition     = length(aws_flow_log.this) == 1
    error_message = "Flow logs must be on."
  }
}

run "single_nat_is_shared" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  variables {
    nat_mode = "single"
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 1 && length(aws_route.private_nat) == 2
    error_message = "single mode: one NAT gateway, used by every private subnet."
  }
}

run "rejects_one_az" {
  command = plan

  variables {
    az_count = 1
  }

  expect_failures = [var.az_count]
}
