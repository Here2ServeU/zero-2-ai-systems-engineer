variable "aws_region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "dev or prod."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "owner" {
  description = "Team or role responsible for these resources."
  type        = string
  default     = "zero2ai-student"
}

variable "vpc_cidr" {
  description = "Address range for this environment's VPC."
  type        = string
  default     = "10.80.0.0/16"
}

variable "az_count" {
  description = "Availability Zones to spread across (2 or 3)."
  type        = number
  default     = 2
}

variable "nat_mode" {
  description = "none | single | per_az."
  type        = string
  default     = "none"
}

variable "app_in_private_subnets" {
  description = "Put servers in private subnets (needs nat_mode single or per_az)."
  type        = bool
  default     = false

  validation {
    condition     = !var.app_in_private_subnets || var.nat_mode != "none"
    error_message = "Servers in private subnets need a NAT gateway to download the app. Set nat_mode to single or per_az."
  }
}

variable "flow_logs" {
  description = "Record rejected connections (Stage 4)."
  type        = bool
  default     = false
}

variable "allowed_http_cidrs" {
  description = "Who may reach the load balancer. `make ship` fills in your IP."
  type        = list(string)
}

variable "instance_type" {
  description = "Server size."
  type        = string
  default     = "t3.micro"
}

variable "min_size" {
  description = "Fewest servers."
  type        = number
  default     = 2
}

variable "max_size" {
  description = "Most servers."
  type        = number
  default     = 3
}

variable "desired_capacity" {
  description = "Servers to run now."
  type        = number
  default     = 2
}

variable "app_repo_ref" {
  description = "Git branch or tag to build."
  type        = string
  default     = "main"
}

variable "image_uri" {
  description = "Chapter 09: ECR image to run instead of building from Git."
  type        = string
  default     = ""
}

variable "certificate_arn" {
  description = "ACM certificate ARN for HTTPS (needs your own domain). Empty = HTTP."
  type        = string
  default     = ""
}

variable "deletion_protection" {
  description = "Protect the load balancer from accidental deletes (Stage 4)."
  type        = bool
  default     = false
}

variable "detailed_monitoring" {
  description = "1-minute server metrics (Stage 4)."
  type        = bool
  default     = false
}

variable "cpu_target_percent" {
  description = "Autoscale to keep CPU near this (Stage 4). null = off."
  type        = number
  default     = null
}

variable "enable_alarms" {
  description = "Stage 4: alarms, alert email, and budget."
  type        = bool
  default     = false
}

variable "alert_email" {
  description = "Where Stage 4 alerts go. Set TF_VAR_alert_email; never commit it."
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Stage 4 monthly budget for this chapter, in US dollars."
  type        = number
  default     = 60
}
