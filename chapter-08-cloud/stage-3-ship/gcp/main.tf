###############################################################################
# Stage 3 (Google Cloud alternative): network + load balancer + instance group.
#
# AWS (main path)                -> Google Cloud
# VPC + subnets                  -> VPC network (custom mode) + regional subnet
# ALB                            -> Global external Application Load Balancer
# Security group on the ALB      -> Cloud Armor policy: allow your IP, deny the rest
# Auto Scaling group             -> Regional managed instance group (MIG) over zones
# ELB health check replacement   -> MIG autohealing with a health check
# NAT gateway                    -> Cloud NAT (servers have no public IP)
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

  default_labels = {
    project     = "zero2ai"
    chapter     = "08"
    environment = var.environment
    managed-by  = "terraform"
  }
}

locals {
  name = "zero2ai-ch08-${var.environment}"
}

# ---------------------------------------------------------------- network
resource "google_compute_network" "this" {
  name                    = "${local.name}-vpc"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "app" {
  name                     = "${local.name}-app"
  network                  = google_compute_network.this.id
  region                   = var.region
  ip_cidr_range            = "10.83.100.0/24"
  private_ip_google_access = true

  log_config {
    aggregation_interval = "INTERVAL_5_MIN"
    flow_sampling        = 0.5
  }
}

resource "google_compute_router" "this" {
  name    = "${local.name}-router"
  network = google_compute_network.this.id
  region  = var.region
}

resource "google_compute_router_nat" "this" {
  name                               = "${local.name}-nat"
  router                             = google_compute_router.this.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"
}

# Google's load balancer and health checkers come from these two ranges.
resource "google_compute_firewall" "lb_to_app" {
  name          = "${local.name}-lb-to-app"
  network       = google_compute_network.this.name
  direction     = "INGRESS"
  source_ranges = ["130.211.0.0/22", "35.191.0.0/16"]
  target_tags   = ["zero2ai-app"]

  allow {
    protocol = "tcp"
    ports    = ["80"]
  }
}

# ---------------------------------------------------------------- tellers
resource "google_service_account" "app" {
  account_id   = "${local.name}-app"
  display_name = "Chapter 08 fraud API servers"
}

resource "google_compute_instance_template" "app" {
  name_prefix  = "${local.name}-"
  machine_type = var.machine_type
  tags         = ["zero2ai-app"]

  disk {
    source_image = "debian-cloud/debian-12"
    disk_size_gb = 10
    boot         = true
    auto_delete  = true
  }

  network_interface {
    subnetwork = google_compute_subnetwork.app.id
    # No access_config: no public IP. Outbound goes through Cloud NAT.
  }

  service_account {
    email  = google_service_account.app.email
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
    startup-script = templatefile("${path.module}/../../../chapter-07-terraform/stage-2-cloud-ready/modules/app-server/templates/user_data.sh.tftpl", {
      repo_url    = "https://github.com/Here2ServeU/zero-2-ai-systems-engineer.git"
      repo_ref    = var.app_repo_ref
      app_dir     = "chapter-06-docker"
      app_version = "ch08-gcp-${var.environment}"
    })
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "google_compute_health_check" "http" {
  name                = "${local.name}-health"
  check_interval_sec  = 15
  timeout_sec         = 5
  healthy_threshold   = 2
  unhealthy_threshold = 2

  http_health_check {
    port         = 80
    request_path = "/health"
  }
}

resource "google_compute_region_instance_group_manager" "app" {
  name               = "${local.name}-mig"
  region             = var.region
  base_instance_name = "${local.name}-app"
  target_size        = var.instances

  version {
    instance_template = google_compute_instance_template.app.id
  }

  named_port {
    name = "http"
    port = 80
  }

  auto_healing_policies {
    health_check      = google_compute_health_check.http.id
    initial_delay_sec = 600
  }

  update_policy {
    type                  = "PROACTIVE"
    minimal_action        = "REPLACE"
    max_surge_fixed       = 3
    max_unavailable_fixed = 0
  }
}

# ---------------------------------------------------------------- front door
resource "google_compute_security_policy" "allow_list" {
  #checkov:skip=CKV_GCP_73:The app is Python (no Log4j); the policy already denies everyone except the allow list.
  name = "${local.name}-allow-list"

  rule {
    action   = "allow"
    priority = 1000
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = var.allowed_http_cidrs
      }
    }
    description = "Allowed visitors"
  }

  rule {
    action   = "deny(403)"
    priority = 2147483647
    match {
      versioned_expr = "SRC_IPS_V1"
      config {
        src_ip_ranges = ["*"]
      }
    }
    description = "Everyone else"
  }
}

resource "google_compute_backend_service" "app" {
  name                  = "${local.name}-backend"
  protocol              = "HTTP"
  port_name             = "http"
  load_balancing_scheme = "EXTERNAL_MANAGED"
  timeout_sec           = 10
  health_checks         = [google_compute_health_check.http.id]
  security_policy       = google_compute_security_policy.allow_list.id

  backend {
    group           = google_compute_region_instance_group_manager.app.instance_group
    balancing_mode  = "UTILIZATION"
    capacity_scaler = 1.0
  }

  log_config {
    enable = true
  }
}

resource "google_compute_url_map" "this" {
  name            = "${local.name}-urlmap"
  default_service = google_compute_backend_service.app.id
}

resource "google_compute_target_http_proxy" "this" {
  name    = "${local.name}-http-proxy"
  url_map = google_compute_url_map.this.id
}

resource "google_compute_global_address" "lb" {
  name = "${local.name}-lb-ip"
}

resource "google_compute_global_forwarding_rule" "http" {
  name                  = "${local.name}-http"
  target                = google_compute_target_http_proxy.this.id
  ip_address            = google_compute_global_address.lb.id
  port_range            = "80"
  load_balancing_scheme = "EXTERNAL_MANAGED"
}
