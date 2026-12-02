variable "aws_region" {
  description = "AWS region."
  type        = string
  default     = "us-east-1"
}

variable "owner" {
  description = "Team or role responsible for these resources."
  type        = string
  default     = "zero2ai-student"
}

variable "github_repository" {
  description = "Your repository as owner/name, e.g. your-username/zero-2-ai-systems-engineer. Only this repo may use the roles."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "Use the form owner/name, with no URL and no spaces."
  }
}

variable "state_bucket" {
  description = "The Chapter 07 state bucket (make ship fills this in)."
  type        = string
}

variable "create_oidc_provider" {
  description = "Create the GitHub OIDC provider. Set false if your account already has one (only one is allowed)."
  type        = bool
  default     = true
}

variable "ecr_repository" {
  description = "ECR repository name for the fraud API image."
  type        = string
  default     = "zero2ai/fraud-api"
}

variable "keep_images" {
  description = "How many images to keep in ECR before the oldest are deleted."
  type        = number
  default     = 20
}

variable "allow_destroy" {
  description = "Let `make down` delete the ECR repository even when it holds images (course accounts only)."
  type        = bool
  default     = true
}
