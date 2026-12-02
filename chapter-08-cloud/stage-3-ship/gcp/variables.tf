variable "project_id" {
  description = "Google Cloud project ID (make ship CLOUD=gcp reads it from gcloud)."
  type        = string
}

variable "region" {
  description = "Region. The managed instance group spreads across its zones."
  type        = string
  default     = "us-central1"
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

variable "machine_type" {
  description = "Server size."
  type        = string
  default     = "e2-small"
}

variable "instances" {
  description = "How many servers (spread across zones)."
  type        = number
  default     = 2
}

variable "allowed_http_cidrs" {
  description = "Who may reach the load balancer, e.g. [\"203.0.113.10/32\"]."
  type        = list(string)

  validation {
    condition     = length(var.allowed_http_cidrs) > 0 && alltrue([for c in var.allowed_http_cidrs : can(cidrhost(c, 0))])
    error_message = "List at least one CIDR like 203.0.113.10/32."
  }
}

variable "app_repo_ref" {
  description = "Git branch or tag to build."
  type        = string
  default     = "main"
}
