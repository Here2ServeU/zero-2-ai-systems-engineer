output "api_url" {
  description = "Fraud API address (allow 3-5 minutes* for the first boot)."
  value       = "http://${azurerm_public_ip.this.ip_address}"
}

output "resource_group" {
  description = "Everything lives in this group. Deleting it deletes all of it."
  value       = azurerm_resource_group.this.name
}
