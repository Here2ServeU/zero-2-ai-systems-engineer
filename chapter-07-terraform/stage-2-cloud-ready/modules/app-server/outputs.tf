output "instance_id" {
  description = "Server ID (starts with i-). Use it with SSM: aws ssm start-session --target <id>."
  value       = aws_instance.this.id
}

output "public_ip" {
  description = "Server address on the internet."
  value       = aws_instance.this.public_ip
}

output "api_url" {
  description = "Fraud API address."
  value       = "http://${aws_instance.this.public_ip}"
}

output "security_group_id" {
  description = "Firewall ID."
  value       = aws_security_group.this.id
}

output "role_name" {
  description = "The server's IAM role."
  value       = aws_iam_role.this.name
}

output "ami_id" {
  description = "Image the server was built from."
  value       = data.aws_ami.this.id
}
