output "endpoint" {
  description = "Private DNS name of the Valkey primary."
  value       = aws_elasticache_replication_group.valkey.primary_endpoint_address
}

output "secret_name" {
  description = "Where the connection string lives (External Secrets reads it)."
  value       = aws_secretsmanager_secret.valkey.name
}
