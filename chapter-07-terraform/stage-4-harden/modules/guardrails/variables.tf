variable "name" {
  description = "Prefix for the budget, alarms and topic."
  type        = string
}

variable "chapter" {
  description = "Value of the Chapter tag to budget for, e.g. 07."
  type        = string
}

variable "instance_id" {
  description = "Server to watch."
  type        = string
}

variable "alert_email" {
  description = "Where alerts go. Pass it with TF_VAR_alert_email; never commit it. Empty = no email."
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Monthly budget for this chapter's resources, in US dollars."
  type        = number
  default     = 5
}

variable "cpu_alarm_percent" {
  description = "CPU percent that counts as too busy."
  type        = number
  default     = 80
}
