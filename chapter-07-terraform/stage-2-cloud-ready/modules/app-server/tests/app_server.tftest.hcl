# Unit tests for the app-server module. They use a MOCK AWS provider, so they
# run on your laptop with no AWS account and cost nothing:
#   cd stage-2-cloud-ready/modules/app-server && terraform init && terraform test

mock_provider "aws" {
  mock_data "aws_ami" {
    defaults = {
      id = "ami-0123456789abcdef0"
    }
  }
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  name               = "zero2ai-ch07-test"
  vpc_id             = "vpc-12345678"
  allowed_http_cidrs = ["203.0.113.10/32"]
}

run "secure_defaults" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  assert {
    condition     = aws_instance.this.metadata_options[0].http_tokens == "required"
    error_message = "IMDSv2 must be required."
  }

  assert {
    condition     = aws_instance.this.root_block_device[0].encrypted == true
    error_message = "The disk must be encrypted."
  }

  assert {
    condition     = aws_instance.this.instance_type == "t3.micro"
    error_message = "The default size must stay Free Tier eligible."
  }

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.http) == 1
    error_message = "Only the listed addresses may reach port 80."
  }

  assert {
    condition     = alltrue([for r in aws_vpc_security_group_ingress_rule.http : r.from_port == 80 && r.to_port == 80])
    error_message = "The only open port must be 80 (no SSH)."
  }
}

run "user_data_runs_the_requested_version" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  variables {
    app_repo_ref = "v0.7.0"
  }

  assert {
    condition     = strcontains(aws_instance.this.user_data, "--branch \"v0.7.0\"")
    error_message = "The startup script must check out the requested tag."
  }
}

run "rejects_bad_names" {
  command = plan

  variables {
    name = "Zero2AI_Bad Name"
  }

  expect_failures = [var.name]
}

run "rejects_empty_allow_list" {
  command = plan

  variables {
    allowed_http_cidrs = []
  }

  expect_failures = [aws_instance.this]
}
