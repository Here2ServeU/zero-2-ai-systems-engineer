variable "aws_region" {
  description = "Region for the state bucket. Keep it the same as your stacks."
  type        = string
  default     = "us-east-1"
}

variable "allow_destroy" {
  description = "Let `terraform destroy` delete the bucket even when it holds state versions. True only for a personal course account."
  type        = bool
  default     = true
}
