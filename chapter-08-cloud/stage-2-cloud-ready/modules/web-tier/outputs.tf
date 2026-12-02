output "url" {
  description = "Front door address."
  value       = "${var.certificate_arn != "" ? "https" : "http"}://${aws_lb.this.dns_name}"
}

output "alb_arn_suffix" {
  description = "Load balancer ID used by CloudWatch metrics."
  value       = aws_lb.this.arn_suffix
}

output "target_group_arn_suffix" {
  description = "Target group ID used by CloudWatch metrics."
  value       = aws_lb_target_group.app.arn_suffix
}

output "asg_name" {
  description = "Auto Scaling group name."
  value       = aws_autoscaling_group.app.name
}

output "app_security_group_id" {
  description = "Firewall of the app servers."
  value       = aws_security_group.app.id
}

output "app_role_name" {
  description = "IAM role the app servers wear."
  value       = aws_iam_role.app.name
}
