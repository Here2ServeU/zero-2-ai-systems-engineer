output "api_url" {
  description = "The front door. A new Google load balancer can take 5-10 minutes* to start answering."
  value       = "http://${google_compute_global_address.lb.address}"
}

output "instance_group" {
  description = "Managed instance group."
  value       = google_compute_region_instance_group_manager.app.name
}
