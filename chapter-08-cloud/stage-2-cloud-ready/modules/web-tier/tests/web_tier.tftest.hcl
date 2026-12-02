# Unit tests with a mock AWS: free, no account needed.
#   cd stage-2-cloud-ready/modules/web-tier && terraform init && terraform test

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
  mock_resource "aws_iam_instance_profile" {
    defaults = {
      arn = "arn:aws:iam::123456789012:instance-profile/test"
    }
  }
  mock_resource "aws_lb" {
    defaults = {
      arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/test/abc"
      dns_name = "test-123.us-east-1.elb.amazonaws.com"
    }
  }
  mock_resource "aws_launch_template" {
    defaults = {
      id             = "lt-0123456789abcdef0"
      latest_version = 1
    }
  }
  mock_resource "aws_security_group" {
    defaults = {
      id = "sg-0123456789abcdef0"
    }
  }
  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/test/abc"
    }
  }
}

variables {
  name               = "zero2ai-ch08-test"
  vpc_id             = "vpc-12345678"
  alb_subnet_ids     = ["subnet-aaaa1111", "subnet-bbbb2222"]
  app_subnet_ids     = ["subnet-aaaa1111", "subnet-bbbb2222"]
  allowed_http_cidrs = ["203.0.113.10/32"]
}

run "servers_only_trust_the_front_door" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  assert {
    condition     = aws_vpc_security_group_ingress_rule.app_from_alb.cidr_ipv4 == null
    error_message = "App servers must accept traffic from the ALB's security group, not from an address range."
  }

  assert {
    condition     = aws_autoscaling_group.app.health_check_type == "ELB"
    error_message = "The ASG must replace servers that fail the load balancer's /health check."
  }

  assert {
    condition     = aws_lb_target_group.app.health_check[0].path == "/health"
    error_message = "Health checks must call /health."
  }

  assert {
    condition     = aws_launch_template.app.metadata_options[0].http_tokens == "required"
    error_message = "IMDSv2 must be required."
  }

  assert {
    condition     = aws_launch_template.app.block_device_mappings[0].ebs[0].encrypted == "true"
    error_message = "Disks must be encrypted."
  }

  assert {
    condition     = aws_lb.this.drop_invalid_header_fields == true
    error_message = "The ALB must drop invalid headers."
  }
}

run "dev_is_http_and_has_no_autoscaling_policy" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  assert {
    condition     = length(aws_lb_listener.https) == 0 && aws_lb_listener.http.default_action[0].type == "forward"
    error_message = "Without a certificate, port 80 forwards to the app."
  }

  assert {
    condition     = length(aws_autoscaling_policy.cpu) == 0
    error_message = "Autoscaling policy is a Stage 4 setting."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.ecr_read) == 0
    error_message = "No registry access unless an image_uri is given."
  }
}

run "prod_settings" {
  command = apply # with a mock provider, "apply" is pretend: free and instant

  variables {
    certificate_arn    = "arn:aws:acm:us-east-1:123456789012:certificate/abc"
    cpu_target_percent = 50
    image_uri          = "123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai/fraud-api:sha-abc"
  }

  assert {
    condition     = aws_lb_listener.http.default_action[0].type == "redirect"
    error_message = "With a certificate, HTTP must redirect to HTTPS."
  }

  assert {
    condition     = length(aws_lb_listener.https) == 1
    error_message = "With a certificate, an HTTPS listener must exist."
  }

  assert {
    condition     = length(aws_autoscaling_policy.cpu) == 1
    error_message = "cpu_target_percent must create a target-tracking policy."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.ecr_read) == 1
    error_message = "Pulling from ECR needs read-only registry access."
  }
}

run "rejects_bad_capacity" {
  command = plan

  variables {
    min_size         = 3
    desired_capacity = 2
  }

  expect_failures = [aws_autoscaling_group.app]
}
