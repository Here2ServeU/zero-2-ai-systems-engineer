###############################################################################
# Stage 3 (Azure alternative): network + load balancer + scale set across zones.
#
# AWS (main path)                 -> Azure
# VPC + subnets                   -> Virtual Network + subnet
# ALB                             -> Standard Load Balancer (layer 4) with an HTTP health probe
# Auto Scaling group              -> Virtual Machine Scale Set (VMSS), spread over zones
# Security groups (ALB -> app)    -> NSG allowing your IP + the AzureLoadBalancer probe
# NAT gateway                     -> Load balancer outbound rule (free with Standard LB)
#
# A Standard Load Balancer passes your own IP through to the servers, so the
# NSG on the subnet is where "only my IP" is enforced.
###############################################################################

terraform {
  required_version = ">= 1.6"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
}

locals {
  name = "zero2ai-ch08-${var.environment}"
  tags = {
    Project     = "zero2ai"
    Chapter     = "08"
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

resource "azurerm_virtual_network" "this" {
  name                = "${local.name}-vnet"
  address_space       = ["10.82.0.0/16"]
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags
}

resource "azurerm_subnet" "app" {
  name                            = "app"
  resource_group_name             = azurerm_resource_group.this.name
  virtual_network_name            = azurerm_virtual_network.this.name
  address_prefixes                = ["10.82.100.0/24"]
  default_outbound_access_enabled = false
}

resource "azurerm_network_security_group" "app" {
  name                = "${local.name}-app-nsg"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags

  security_rule {
    name                       = "allow-http-from-allowed"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefixes    = var.allowed_http_cidrs
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "allow-lb-health-probe"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "AzureLoadBalancer"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "app" {
  subnet_id                 = azurerm_subnet.app.id
  network_security_group_id = azurerm_network_security_group.app.id
}

# ---------------------------------------------------------------- front door
resource "azurerm_public_ip" "lb" {
  name                = "${local.name}-lb-ip"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.zones
  tags                = local.tags
}

resource "azurerm_lb" "this" {
  name                = "${local.name}-lb"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  sku                 = "Standard"
  tags                = local.tags

  frontend_ip_configuration {
    name                 = "public"
    public_ip_address_id = azurerm_public_ip.lb.id
  }
}

resource "azurerm_lb_backend_address_pool" "app" {
  name            = "app"
  loadbalancer_id = azurerm_lb.this.id
}

resource "azurerm_lb_probe" "health" {
  name                = "http-health"
  loadbalancer_id     = azurerm_lb.this.id
  protocol            = "Http"
  port                = 80
  request_path        = "/health"
  interval_in_seconds = 15
  number_of_probes    = 2
}

resource "azurerm_lb_rule" "http" {
  name                           = "http"
  loadbalancer_id                = azurerm_lb.this.id
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 80
  frontend_ip_configuration_name = "public"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.app.id]
  probe_id                       = azurerm_lb_probe.health.id
  disable_outbound_snat          = true
}

# Outbound internet for the servers (to download the app), through the LB.
resource "azurerm_lb_outbound_rule" "app" {
  name                     = "outbound"
  loadbalancer_id          = azurerm_lb.this.id
  protocol                 = "All"
  backend_address_pool_id  = azurerm_lb_backend_address_pool.app.id
  allocated_outbound_ports = 1024

  frontend_ip_configuration {
    name = "public"
  }
}

# ---------------------------------------------------------------- tellers
resource "tls_private_key" "admin" {
  algorithm = "ED25519"
}

resource "azurerm_linux_virtual_machine_scale_set" "app" {
  #checkov:skip=CKV_AZURE_97:Encryption at host needs a one-time subscription feature registration; Azure already encrypts managed disks at rest.
  name                = "${local.name}-vmss"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  sku                 = var.vm_size
  instances           = var.instances
  zones               = var.zones
  zone_balance        = true
  upgrade_mode        = "Rolling"
  health_probe_id     = azurerm_lb_probe.health.id
  admin_username      = "zero2ai"
  tags                = local.tags

  disable_password_authentication = true
  admin_ssh_key {
    username   = "zero2ai"
    public_key = tls_private_key.admin.public_key_openssh
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  network_interface {
    name    = "nic"
    primary = true

    ip_configuration {
      name                                   = "internal"
      primary                                = true
      subnet_id                              = azurerm_subnet.app.id
      load_balancer_backend_address_pool_ids = [azurerm_lb_backend_address_pool.app.id]
    }
  }

  # Replace servers that fail /health (like an ASG with ELB health checks).
  automatic_instance_repair {
    enabled      = true
    grace_period = "PT10M"
  }

  rolling_upgrade_policy {
    max_batch_instance_percent              = 34
    max_unhealthy_instance_percent          = 34
    max_unhealthy_upgraded_instance_percent = 34
    pause_time_between_batches              = "PT1M"
  }

  custom_data = base64encode(templatefile("${path.module}/../../../chapter-07-terraform/stage-2-cloud-ready/modules/app-server/templates/user_data.sh.tftpl", {
    repo_url    = "https://github.com/Here2ServeU/zero-2-ai-systems-engineer.git"
    repo_ref    = var.app_repo_ref
    app_dir     = "chapter-06-docker"
    app_version = "ch08-azure-${var.environment}"
  }))

  boot_diagnostics {}

  depends_on = [azurerm_lb_rule.http, azurerm_lb_outbound_rule.app]
}
