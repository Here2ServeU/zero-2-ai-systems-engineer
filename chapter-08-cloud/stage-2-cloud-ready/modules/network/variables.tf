variable "name" {
  description = "Prefix for every network resource, e.g. zero2ai-ch08-dev."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9-]{3,32}$", var.name))
    error_message = "Use 3-32 lowercase letters, numbers, or dashes."
  }
}

variable "cidr_block" {
  description = "Address range for the whole VPC. Each environment gets its own so they never overlap."
  type        = string
  default     = "10.80.0.0/16"

  validation {
    condition     = can(cidrhost(var.cidr_block, 0)) && tonumber(split("/", var.cidr_block)[1]) <= 16
    error_message = "Use a /16 (or larger) range like 10.80.0.0/16."
  }
}

variable "az_count" {
  description = "How many Availability Zones (data centers) to spread across. 2 minimum for a load balancer; 3 for prod."
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "nat_mode" {
  description = "Outbound internet for private subnets: none (free), single (~$33/month*), per_az (~$33/month* each, survives an AZ outage)."
  type        = string
  default     = "none"

  validation {
    condition     = contains(["none", "single", "per_az"], var.nat_mode)
    error_message = "nat_mode must be none, single, or per_az."
  }
}

variable "public_ip_on_launch" {
  description = "Give servers in public subnets a public IP. Dev servers need it to download the app when there is no NAT."
  type        = bool
  default     = false
}

variable "flow_logs" {
  description = "Record rejected connections in CloudWatch Logs. Stage 4 turns this on."
  type        = bool
  default     = false
}

variable "flow_log_retention_days" {
  description = "Days to keep flow logs."
  type        = number
  default     = 30
}

variable "public_subnet_tags" {
  description = "Extra tags for public subnets (Chapter 10 adds Kubernetes discovery tags here)."
  type        = map(string)
  default     = {}
}

variable "private_subnet_tags" {
  description = "Extra tags for private subnets."
  type        = map(string)
  default     = {}
}
