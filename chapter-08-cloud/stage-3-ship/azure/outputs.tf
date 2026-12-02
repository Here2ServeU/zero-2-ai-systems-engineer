output "api_url" {
  description = "The front door (allow 5-8 minutes* for first boot)."
  value       = "http://${azurerm_public_ip.lb.ip_address}"
}

output "resource_group" {
  description = "Deleting this group deletes everything in this stack."
  value       = azurerm_resource_group.this.name
}
