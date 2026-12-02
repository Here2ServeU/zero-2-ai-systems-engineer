variable "location" {
  description = "Azure region (must support availability zones)."
  type        = string
  default     = "eastus"
}

variable "zones" {
  description = "Availability zones to spread servers across."
  type        = list(string)
  default     = ["1", "2"]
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

variable "vm_size" {
  description = "Server size."
  type        = string
  default     = "Standard_B1s"
}

variable "instances" {
  description = "How many servers."
  type        = number
  default     = 2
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
  description = "Git branch or tag to build."
  type        = string
  default     = "main"
}
