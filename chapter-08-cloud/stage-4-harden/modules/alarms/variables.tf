variable "name" {
  description = "Prefix for alarms, topic and budget."
  type        = string
}

variable "chapter" {
  description = "Value of the Chapter tag to budget for."
  type        = string
  default     = "08"
}

variable "alb_arn_suffix" {
  description = "Load balancer ID for CloudWatch (web-tier output)."
  type        = string
}

variable "target_group_arn_suffix" {
  description = "Target group ID for CloudWatch (web-tier output)."
  type        = string
}

variable "alert_email" {
  description = "Where alerts go. Set TF_VAR_alert_email; never commit it. Empty = no email."
  type        = string
  default     = ""
}

variable "max_5xx_per_5min" {
  description = "Server errors allowed in 5 minutes before alarming."
  type        = number
  default     = 5
}

variable "p95_latency_seconds" {
  description = "Slowest-5% response time that counts as too slow."
  type        = number
  default     = 1
}

variable "min_healthy_hosts" {
  description = "Alarm below this many healthy servers."
  type        = number
  default     = 2
}

variable "monthly_budget_usd" {
  description = "Monthly budget for this chapter's resources, in US dollars."
  type        = number
  default     = 60
}
