###############################################################################
# Stage 3 (Google Cloud alternative): the same server on Google Cloud.
#
# AWS word         -> Google Cloud word
# EC2 instance     -> Compute Engine VM instance
# Security group   -> VPC firewall rule (matched by network tag)
# Default VPC      -> "default" network (new projects have one)
# user_data        -> metadata_startup_script (same startup script)
# Instance role    -> Service account
# SSM shell        -> IAP TCP forwarding + OS Login (Stage 4 notes)
###############################################################################

terraform {
  required_version = ">= 1.6"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone

  default_labels = {
    project     = "zero2ai"
    chapter     = "07"
    environment = var.environment
    managed-by  = "terraform"
  }
}

locals {
  name = "zero2ai-ch07-${var.environment}"
}

data "google_compute_network" "default" {
  name = "default"
}

# The VM's own identity, with no roles at all: it can't touch other resources.
resource "google_service_account" "vm" {
  account_id   = "${local.name}-vm"
  display_name = "Chapter 07 fraud API VM"
}

# Firewall: port 80 from your IP only, to VMs tagged "zero2ai-api".
resource "google_compute_firewall" "http" {
  name          = "${local.name}-allow-http"
  network       = data.google_compute_network.default.name
  direction     = "INGRESS"
  source_ranges = var.allowed_http_cidrs
  target_tags   = ["zero2ai-api"]

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }
}

resource "google_compute_instance" "this" {
  #checkov:skip=CKV_GCP_40:Chapter 07 serves the API straight from the VM. Chapter 08 moves it behind a load balancer.
  #checkov:skip=CKV_GCP_38:Google encrypts every disk by default; customer-supplied keys are for regulated data.
  name         = "${local.name}-vm"
  machine_type = var.machine_type
  tags         = ["zero2ai-api"]

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 10
      type  = "pd-standard"
    }
  }

  network_interface {
    network = data.google_compute_network.default.name
    access_config {} # gives the VM a public IP
  }

  service_account {
    email  = google_service_account.vm.email
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot          = true
    enable_vtpm                 = true
    enable_integrity_monitoring = true
  }

  metadata = {
    enable-oslogin         = "TRUE"
    block-project-ssh-keys = "TRUE"
  }

  # Same first-boot script as AWS (it detects apt vs dnf).
  metadata_startup_script = templatefile("${path.module}/../../stage-2-cloud-ready/modules/app-server/templates/user_data.sh.tftpl", {
    repo_url    = "https://github.com/Here2ServeU/zero-2-ai-systems-engineer.git"
    repo_ref    = var.app_repo_ref
    app_dir     = "chapter-06-docker"
    app_version = "ch07-gcp-${var.environment}"
  })
}
