output "api_url" {
  description = "Fraud API address (give it 3-5 minutes* after apply to finish building)."
  value       = module.app_server.api_url
}

output "instance_id" {
  description = "Server ID, for SSM: aws ssm start-session --target <id>."
  value       = module.app_server.instance_id
}

output "shell_command" {
  description = "Copy and run this to open a shell on the server (no SSH needed)."
  value       = "aws ssm start-session --target ${module.app_server.instance_id} --region ${var.aws_region}"
}

output "ami_id" {
  description = "Image the server was built from."
  value       = module.app_server.ami_id
}

output "alarm_names" {
  description = "Stage 4 alarms watching the server (empty until Stage 4)."
  value       = var.enable_guardrails ? module.guardrails[0].alarm_names : []
}
