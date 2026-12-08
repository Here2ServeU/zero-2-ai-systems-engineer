###############################################################################
# Stage 3 (AWS): one real server running the fraud API.
#
# Thin on purpose: the real work is in the Stage 2 module. This file only
# picks the network, sets the tags, and passes settings in.
#
# State lives in S3 (made once by ./bootstrap-state). The bucket name and key
# come from backend.hcl at init time, so the same code serves dev and prod.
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

  # Every resource gets these tags, so you can always find (and pay for)
  # exactly what this chapter built.
  default_tags {
    tags = {
      Project     = "zero2ai"
      Chapter     = "07"
      Environment = var.environment
      Owner       = var.owner
      ManagedBy   = "terraform"
    }
  }
}

# Chapter 07 uses the default network every AWS account starts with.
# Chapter 08 replaces it with a network you design yourself.
data "aws_vpc" "default" {
  default = true
}

module "app_server" {
  source = "../../stage-2-cloud-ready/modules/app-server"

  name               = "zero2ai-ch07-${var.environment}"
  vpc_id             = data.aws_vpc.default.id
  instance_type      = var.instance_type
  allowed_http_cidrs = var.allowed_http_cidrs

  app_repo_ref = var.app_repo_ref
  app_version  = "ch07-${var.environment}"

  detailed_monitoring    = var.detailed_monitoring
  termination_protection = var.termination_protection
}

# Stage 4 switches this on (prod.tfvars): budget, self-healing alarms, alerts.
module "guardrails" {
  source = "../../stage-4-harden/modules/guardrails"
  count  = var.enable_guardrails ? 1 : 0

  name               = "zero2ai-ch07-${var.environment}"
  chapter            = "07"
  instance_id        = module.app_server.instance_id
  alert_email        = var.alert_email
  monthly_budget_usd = var.monthly_budget_usd
}
