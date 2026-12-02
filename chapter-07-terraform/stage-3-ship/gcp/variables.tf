variable "project_id" {
  description = "Your Google Cloud project ID (make ship CLOUD=gcp reads it from gcloud)."
  type        = string
}

variable "region" {
  description = "Region. us-central1, us-west1 and us-east1 have an always-free e2-micro*."
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = "Zone inside the region."
  type        = string
  default     = "us-central1-a"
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
  description = "VM size."
  type        = string
  default     = "e2-micro"
}

variable "allowed_http_cidrs" {
  description = "Who may reach the API, e.g. [\"203.0.113.10/32\"]."
  type        = list(string)

  validation {
    condition     = length(var.allowed_http_cidrs) > 0 && alltrue([for c in var.allowed_http_cidrs : can(cidrhost(c, 0))])
    error_message = "List at least one CIDR like 203.0.113.10/32."
  }
}

variable "app_repo_ref" {
  description = "Git branch or tag of the course repo to run."
  type        = string
  default     = "main"
}
