variable "aws_region" {
  description = "AWS region to build in."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "dev or prod. Each has its own state file and its own server."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "owner" {
  description = "Who to ask about these resources. A team or role name, never a real person's email."
  type        = string
  default     = "zero2ai-student"
}

variable "instance_type" {
  description = "Server size."
  type        = string
  default     = "t3.micro"
}

variable "allowed_http_cidrs" {
  description = "Who may reach the API. `make ship` fills in your own IP as x.x.x.x/32."
  type        = list(string)
}

variable "app_repo_ref" {
  description = "Git branch or tag of the course repo to run."
  type        = string
  default     = "main"
}

variable "detailed_monitoring" {
  description = "1-minute metrics (Stage 4 turns this on)."
  type        = bool
  default     = false
}

variable "termination_protection" {
  description = "Block accidental deletes (Stage 4 turns this on for prod)."
  type        = bool
  default     = false
}

variable "enable_guardrails" {
  description = "Stage 4: add the budget, self-healing alarms and alert email."
  type        = bool
  default     = false
}

variable "alert_email" {
  description = "Where Stage 4 alerts go. Set TF_VAR_alert_email in your shell; never commit it."
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Stage 4 monthly budget for this chapter, in US dollars."
  type        = number
  default     = 5
}
