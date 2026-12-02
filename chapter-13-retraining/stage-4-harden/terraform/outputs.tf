output "db_endpoint" {
  description = "Private DNS name of the database."
  value       = aws_db_instance.mlflow.address
}

output "secret_name" {
  description = "Where the MLflow connection string lives (External Secrets reads it)."
  value       = aws_secretsmanager_secret.mlflow_db.name
}

output "subnets_used" {
  description = "Subnets the database may live in (private when the platform has them)."
  value       = local.subnet_ids
}
