output "state_bucket" {
  description = "Bucket that holds Terraform state for Chapters 07-09."
  value       = aws_s3_bucket.state.bucket
}

output "region" {
  description = "Region of the state bucket."
  value       = var.aws_region
}
