variable "location" {
  description = "Azure region."
  type        = string
  default     = "eastus"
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

variable "kubernetes_version" {
  description = "AKS Kubernetes version. null = Azure's current default."
  type        = string
  default     = null
}

variable "sku_tier" {
  description = "Free (no uptime SLA) or Standard (SLA, ~$73/month*). Stage 4 uses Standard."
  type        = string
  default     = "Free"
}

variable "node_vm_size" {
  description = "Node size."
  type        = string
  default     = "Standard_B2s"
}

variable "node_count" {
  description = "Number of nodes."
  type        = number
  default     = 2
}

variable "zones" {
  description = "Availability zones for the nodes. Empty = no zone pinning (dev). Stage 4: [\"1\", \"2\", \"3\"]."
  type        = list(string)
  default     = []
}

variable "api_allowed_cidrs" {
  description = "Who may reach the Kubernetes API. Empty = anyone with credentials (dev). Stage 4: your IP."
  type        = list(string)
  default     = []
}
