output "ecr_repository_url" {
  description = "Where released images go."
  value       = aws_ecr_repository.app.repository_url
}

output "github_variables" {
  description = "Paste these into GitHub: Settings -> Secrets and variables -> Actions -> Variables. None of them is a secret."
  value = {
    AWS_REGION           = var.aws_region
    AWS_RELEASE_ROLE_ARN = aws_iam_role.release.arn
    AWS_PLAN_ROLE_ARN    = aws_iam_role.plan.arn
    AWS_APPLY_ROLE_ARN   = aws_iam_role.apply.arn
    ECR_REPOSITORY       = aws_ecr_repository.app.name
    TF_STATE_BUCKET      = var.state_bucket
  }
}
