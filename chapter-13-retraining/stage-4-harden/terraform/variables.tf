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

variable "postgres_version" {
  type        = string
  default     = "17"
  description = "Major version; RDS picks the newest minor and keeps it patched."
}

variable "instance_class" {
  description = "Database size. db.t4g.micro is the smallest Graviton class."
  type        = string
  default     = "db.t4g.micro"
}

variable "max_storage_gb" {
  description = "Storage autoscaling ceiling in GB."
  type        = number
  default     = 50
}

variable "multi_az" {
  type        = bool
  default     = false
  description = "A standby copy in a second zone (about double the price). On in prod."
}

variable "backup_days" {
  description = "Days of automatic backups (point-in-time restore window)."
  type        = number
  default     = 7
  validation {
    condition     = var.backup_days >= 1 && var.backup_days <= 35
    error_message = "backup_days must be 1-35: the registry is the record of what served customers."
  }
}

variable "deletion_protection" {
  description = "Refuse to delete the database until this is turned off. On in prod."
  type        = bool
  default     = false
}

variable "final_snapshot" {
  type        = bool
  default     = false
  description = "Take one last backup when the database is destroyed. On in prod."
}
