output "api_url" {
  description = "The front door. Servers need 4-6 minutes* to boot before it answers."
  value       = module.web_tier.url
}

output "asg_name" {
  description = "Auto Scaling group: watch it in EC2 -> Auto Scaling Groups."
  value       = module.web_tier.asg_name
}

output "azs" {
  description = "Availability Zones in use."
  value       = module.network.azs
}

output "nat_gateway_count" {
  description = "NAT gateways running (each costs ~$33/month*)."
  value       = module.network.nat_gateway_count
}

output "alarm_names" {
  description = "Stage 4 alarms (empty until Stage 4)."
  value       = var.enable_alarms ? module.alarms[0].alarm_names : []
}
