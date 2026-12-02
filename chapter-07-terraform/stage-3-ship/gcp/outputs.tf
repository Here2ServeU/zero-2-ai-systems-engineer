output "api_url" {
  description = "Fraud API address (allow 3-5 minutes* for the first boot)."
  value       = "http://${google_compute_instance.this.network_interface[0].access_config[0].nat_ip}"
}

output "instance_name" {
  description = "VM name."
  value       = google_compute_instance.this.name
}
