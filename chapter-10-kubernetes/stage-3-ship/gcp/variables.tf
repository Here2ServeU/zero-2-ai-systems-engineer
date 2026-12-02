variable "project_id" {
  description = "Google Cloud project ID (make ship CLOUD=gcp reads it from gcloud)."
  type        = string
}

variable "region" {
  description = "Region; Autopilot spreads pods across its zones."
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

variable "deletion_protection" {
  description = "Block `terraform destroy` of the cluster. Stage 4 turns it on for prod."
  type        = bool
  default     = false
}

variable "api_allowed_cidrs" {
  description = "Who may reach the Kubernetes API. Empty = anyone with credentials (dev). Stage 4: your IP."
  type        = list(string)
  default     = []
}
