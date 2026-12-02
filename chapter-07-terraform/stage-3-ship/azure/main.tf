###############################################################################
# Stage 3 (Azure alternative): the same server on Azure.
#
# AWS word         -> Azure word
# EC2 instance     -> Virtual Machine (VM)
# Security group   -> Network Security Group (NSG)
# Default VPC      -> (none) so we make a small Virtual Network here
# user_data        -> custom_data (same startup script)
# SSM shell        -> Azure Bastion or `az ssh vm` (Stage 4 notes)
#
# State stays on your laptop for this alternative path. See the README for the
# azurerm backend (Storage Account) when you want shared state.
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
  # Set ARM_SUBSCRIPTION_ID in your shell (make ship CLOUD=azure does this
  # from `az account show`). Never write the ID into this file.
}

locals {
  name = "zero2ai-ch07-${var.environment}"
  tags = {
    Project     = "zero2ai"
    Chapter     = "07"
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
  address_space       = ["10.70.0.0/16"]
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags
}

resource "azurerm_subnet" "this" {
  name                 = "app"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.70.1.0/24"]
}

# Firewall: port 80 from your IP only. No SSH rule at all.
resource "azurerm_network_security_group" "this" {
  name                = "${local.name}-nsg"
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
}

resource "azurerm_subnet_network_security_group_association" "this" {
  subnet_id                 = azurerm_subnet.this.id
  network_security_group_id = azurerm_network_security_group.this.id
}

resource "azurerm_public_ip" "this" {
  name                = "${local.name}-ip"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_network_interface" "this" {
  #checkov:skip=CKV_AZURE_119:Chapter 07 serves the API straight from the VM. Chapter 08 moves it behind a load balancer.
  name                = "${local.name}-nic"
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  tags                = local.tags

  ip_configuration {
    name                          = "primary"
    subnet_id                     = azurerm_subnet.this.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.this.id
  }
}

# Azure insists every Linux VM has a login method. We generate a key and never
# open port 22, so nobody can use it from the internet.
resource "tls_private_key" "admin" {
  algorithm = "ED25519"
}

resource "azurerm_linux_virtual_machine" "this" {
  name                  = "${local.name}-vm"
  resource_group_name   = azurerm_resource_group.this.name
  location              = azurerm_resource_group.this.location
  size                  = var.vm_size
  admin_username        = "zero2ai"
  network_interface_ids = [azurerm_network_interface.this.id]
  tags                  = local.tags

  disable_password_authentication = true
  allow_extension_operations      = false
  admin_ssh_key {
    username   = "zero2ai"
    public_key = tls_private_key.admin.public_key_openssh
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  # Same first-boot script as AWS (it detects apt vs dnf).
  custom_data = base64encode(templatefile("${path.module}/../../stage-2-cloud-ready/modules/app-server/templates/user_data.sh.tftpl", {
    repo_url    = "https://github.com/Here2ServeU/zero-2-ai-systems-engineer.git"
    repo_ref    = var.app_repo_ref
    app_dir     = "chapter-06-docker"
    app_version = "ch07-azure-${var.environment}"
  }))

  boot_diagnostics {}
}
