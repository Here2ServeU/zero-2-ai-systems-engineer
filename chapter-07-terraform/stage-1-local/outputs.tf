output "api_url" {
  description = "Open this, or curl it, to talk to the fraud API."
  value       = "http://localhost:${var.host_port}"
}

output "health_check" {
  description = "Copy and run this to check the API is alive."
  value       = "curl -s http://localhost:${var.host_port}/health"
}
