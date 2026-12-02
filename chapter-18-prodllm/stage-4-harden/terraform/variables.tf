variable "project_name" {
  description = "Prefix for every name; must match the Chapter 10 platform."
  type        = string
  default     = "zero2ai"
}

variable "environment" {
  description = "dev | qa | prod: which platform cluster to attach to."
  type        = string
  default     = "dev"
  validation {
    condition     = contains(["dev", "qa", "prod"], var.environment)
    error_message = "environment must be dev, qa or prod."
  }
}

variable "aws_region" {
  description = "Region of the Chapter 10 platform."
  type        = string
  default     = "us-east-1"
}

variable "owner" {
  description = "Owner tag on every resource."
  type        = string
  default     = "student"
}

variable "engine_version" {
  description = "Valkey major.minor version."
  type        = string
  default     = "8.0"
}

variable "node_type" {
  description = "Cache node size. cache.t4g.micro is the smallest Graviton type."
  type        = string
  default     = "cache.t4g.micro"
}

variable "replicas" {
  description = "Nodes: 1 = no standby (dev); 2+ = a standby in another zone with automatic failover (prod)."
  type        = number
  default     = 1
  validation {
    condition     = var.replicas >= 1 && var.replicas <= 3
    error_message = "replicas must be 1-3."
  }
}

variable "snapshot_days" {
  description = "Days of daily backups. Budgets and cache can be rebuilt, so dev keeps 1."
  type        = number
  default     = 1
}
