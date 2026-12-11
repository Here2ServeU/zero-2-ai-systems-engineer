###############################################################################
# Stage 3 (AWS): your own network + a load balancer + servers in several AZs.
#
#   network   (Stage 2 module)  VPC, public + private subnets, optional NAT
#   web_tier  (Stage 2 module)  ALB -> Auto Scaling group of fraud API servers
#   alarms    (Stage 4 module)  switched on by prod.tfvars
#
# State: the same bucket Chapter 07 made, key ch08/<env>/terraform.tfstate.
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

locals {
  name = "zero2ai-ch08-${var.environment}"
  tags = {
    Project     = "zero2ai"
    Chapter     = "08"
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
  # Dev keeps servers in public subnets so they can download the app without
  # a NAT gateway (~$33/month*). Their firewall still only accepts the ALB.
  app_subnet_ids = var.app_in_private_subnets ? module.network.private_subnet_ids : module.network.public_subnet_ids
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = local.tags
  }
}

module "network" {
  source = "../../stage-2-cloud-ready/modules/network"

  name                = local.name
  cidr_block          = var.vpc_cidr
  az_count            = var.az_count
  nat_mode            = var.nat_mode
  public_ip_on_launch = !var.app_in_private_subnets
  flow_logs           = var.flow_logs
}

module "web_tier" {
  source = "../../stage-2-cloud-ready/modules/web-tier"

  name               = local.name
  tags               = local.tags
  vpc_id             = module.network.vpc_id
  alb_subnet_ids     = module.network.public_subnet_ids
  app_subnet_ids     = local.app_subnet_ids
  allowed_http_cidrs = var.allowed_http_cidrs

  instance_type    = var.instance_type
  min_size         = var.min_size
  max_size         = var.max_size
  desired_capacity = var.desired_capacity

  app_repo_ref   = var.app_repo_ref
  app_version    = "ch08-${var.environment}"
  image_uri      = var.image_uri
  container_port = var.image_uri == "" ? 5000 : 8000

  certificate_arn     = var.certificate_arn
  deletion_protection = var.deletion_protection
  detailed_monitoring = var.detailed_monitoring
  cpu_target_percent  = var.cpu_target_percent
}

module "alarms" {
  source = "../../stage-4-harden/modules/alarms"
  count  = var.enable_alarms ? 1 : 0

  name                    = local.name
  alb_arn_suffix          = module.web_tier.alb_arn_suffix
  target_group_arn_suffix = module.web_tier.target_group_arn_suffix
  alert_email             = var.alert_email
  min_healthy_hosts       = var.min_size
  monthly_budget_usd      = var.monthly_budget_usd
}
