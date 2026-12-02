output "resource_group" {
  description = "Everything lives here; deleting it deletes everything."
  value       = azurerm_resource_group.this.name
}

output "cluster_name" {
  description = "AKS cluster name."
  value       = azurerm_kubernetes_cluster.this.name
}

output "acr_login_server" {
  description = "Push images here, e.g. <server>/fraud-api:ch10."
  value       = azurerm_container_registry.this.login_server
}

output "acr_name" {
  description = "Registry name (for az acr login)."
  value       = azurerm_container_registry.this.name
}

output "get_credentials" {
  description = "Points kubectl at this cluster."
  value       = "az aks get-credentials --resource-group ${azurerm_resource_group.this.name} --name ${azurerm_kubernetes_cluster.this.name} --overwrite-existing"
}
