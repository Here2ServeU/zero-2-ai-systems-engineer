###############################################################################
# Stage 3 (Azure alternative): an AKS cluster + a private image registry.
#
# AWS (main path)                    -> Azure
# EKS cluster + managed node group   -> AKS cluster + system node pool
# ECR                                -> Azure Container Registry (ACR)
# Node role with ECR read            -> AcrPull role for the kubelet identity
# EKS Pod Identity                   -> Workload Identity (turned on, ready for later chapters)
# NetworkPolicy via VPC CNI          -> Azure CNI overlay + Azure network policy
#
# The SAME Helm chart and values deploy onto it (see the README, Stage 3).
###############################################################################

terraform {
  required_version = ">= 1.6"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.15"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  name = "zero2ai-ch10-${var.environment}"
  tags = {
    Project     = "zero2ai"
    Chapter     = "10"
    Environment = var.environment
    Owner       = var.owner
    ManagedBy   = "terraform"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "${local.name}-rg"
  location = var.location
  tags     = local.tags
}

resource "azurerm_container_registry" "this" {
  #checkov:skip=CKV_AZURE_139:Basic SKU has no private endpoints; images are pulled over the public endpoint with Entra ID auth.
  #checkov:skip=CKV_AZURE_165:Geo-replication needs the Premium SKU.
  #checkov:skip=CKV_AZURE_166:Image quarantine needs the Premium SKU.
  #checkov:skip=CKV_AZURE_163:Vulnerability scanning is Microsoft Defender for Containers (paid); Chapter 09's CI scans every image.
  #checkov:skip=CKV_AZURE_164:Content trust (Notary v1) is retired; Chapter 09 signs images with cosign.
  #checkov:skip=CKV_AZURE_167:Untagged-manifest retention policy needs the Premium SKU.
  #checkov:skip=CKV_AZURE_233:Zone redundancy needs the Premium SKU.
  #checkov:skip=CKV_AZURE_237:Dedicated data endpoints need the Premium SKU.
  # Registry names are global: letters and digits only.
  name                = replace("zero2ai${var.environment}${substr(sha1(azurerm_resource_group.this.id), 0, 6)}", "-", "")
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = "Basic"
  admin_enabled       = false # no shared password: people and clusters use Entra ID
  tags                = local.tags
}

resource "azurerm_kubernetes_cluster" "this" {
  #checkov:skip=CKV_AZURE_115:A private cluster needs a VPN or jump box; the API is limited by authorized_ip_ranges instead (Stage 4).
  #checkov:skip=CKV_AZURE_117:Customer-managed disk encryption keys add Key Vault management; disks are encrypted with platform keys.
  #checkov:skip=CKV_AZURE_116:Azure Policy add-on is a Stage 4 extra; Kyverno plays this role in the course.
  #checkov:skip=CKV_AZURE_226:Ephemeral OS disks need larger VM sizes than the course uses.
  #checkov:skip=CKV_AZURE_227:Host encryption needs a one-time subscription feature registration.
  #checkov:skip=CKV_AZURE_168:Max pods per node default (250 with overlay) is fine for the course.
  #checkov:skip=CKV_AZURE_170:The Free tier has no uptime SLA; Stage 4 notes switch to Standard.
  #checkov:skip=CKV_AZURE_141:Local accounts stay on so beginners can use az aks get-credentials without Entra ID group setup.
  #checkov:skip=CKV_AZURE_172:The Key Vault secrets provider is introduced with secrets in Chapter 16.
  #checkov:skip=CKV_AZURE_4:Container Insights (Log Analytics) costs money; Chapter 11 adds Prometheus.
  #checkov:skip=CKV_AZURE_6:API server access is restricted with authorized_ip_ranges when api_allowed_cidrs is set (Stage 4).
  #checkov:skip=CKV_AZURE_232:A separate system pool is a Stage 4 extra; dev runs apps on the system pool to save cost.
  name                = "${local.name}-aks"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  dns_prefix          = local.name
  kubernetes_version  = var.kubernetes_version
  sku_tier            = var.sku_tier

  # Patch versions are applied automatically, inside a maintenance window Azure picks.
  automatic_upgrade_channel = "patch"
  tags                      = local.tags

  oidc_issuer_enabled               = true
  workload_identity_enabled         = true
  role_based_access_control_enabled = true

  default_node_pool {
    name                 = "system"
    vm_size              = var.node_vm_size
    node_count           = var.node_count
    zones                = var.zones
    auto_scaling_enabled = false
    upgrade_settings {
      max_surge = "10%"
    }
  }

  identity {
    type = "SystemAssigned"
  }

  # Required since azurerm 5.0. "Manual" = we size the node pool ourselves
  # (node_count above). "Auto" would turn on Node Auto-Provisioning (Karpenter).
  node_provisioning_profile {
    mode = "Manual"
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "azure" # NetworkPolicy objects are enforced (Stage 4)
    load_balancer_sku   = "standard"
  }

  dynamic "api_server_access_profile" {
    for_each = length(var.api_allowed_cidrs) > 0 ? [1] : []
    content {
      authorized_ip_ranges = var.api_allowed_cidrs
    }
  }
}

# The cluster's nodes may PULL from this registry, nothing more.
resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                            = azurerm_container_registry.this.id
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_kubernetes_cluster.this.kubelet_identity[0].object_id
  skip_service_principal_aad_check = true
}
