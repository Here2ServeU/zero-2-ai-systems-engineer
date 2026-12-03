###############################################################################
# Stage 3 (Google Cloud alternative): a GKE Autopilot cluster + a registry.
#
# AWS (main path)                    -> Google Cloud
# EKS cluster + managed node group   -> GKE Autopilot (Google runs the nodes; you pay per pod)
# ECR                                -> Artifact Registry (Docker format)
# Node role with ECR read            -> artifactregistry.reader for the node service account
# EKS Pod Identity                   -> Workload Identity Federation for GKE (on by default in Autopilot)
# NetworkPolicy via VPC CNI          -> Dataplane V2 (on by default in Autopilot)
#
# The SAME Helm chart and values deploy onto it (see the README, Stage 3).
###############################################################################

terraform {
  required_version = ">= 1.6"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region

  default_labels = {
    project     = "zero2ai"
    chapter     = "10"
    environment = var.environment
    managed-by  = "terraform"
  }
}

locals {
  name = "zero2ai-ch10-${var.environment}"
}

data "google_project" "this" {}

resource "google_artifact_registry_repository" "this" {
  #checkov:skip=CKV_GCP_84:Google encrypts every repository by default; customer-managed keys are for regulated data.
  location      = var.region
  repository_id = "zero2ai-${var.environment}"
  format        = "DOCKER"
  description   = "Zero2AI course images (Chapter 10+)"

  docker_config {
    immutable_tags = var.environment == "prod"
  }
}

resource "google_container_cluster" "this" {
  #checkov:skip=CKV_GCP_64:Private nodes need Cloud NAT for pulling public images; Autopilot nodes have no SSH and no public services.
  #checkov:skip=CKV_GCP_25:A private cluster needs Cloud NAT and a bastion; Stage 4 adds master_authorized_networks instead.
  #checkov:skip=CKV_GCP_18:Master authorized networks are set when api_allowed_cidrs is not empty (Stage 4).
  #checkov:skip=CKV_GCP_20:Same as CKV_GCP_18.
  #checkov:skip=CKV_GCP_24:PodSecurityPolicy no longer exists in Kubernetes; Autopilot enforces its own pod security baseline.
  #checkov:skip=CKV_GCP_65:Google Groups for RBAC needs Google Workspace.
  #checkov:skip=CKV_GCP_66:Binary Authorization is the Stage 4 alternative to Kyverno; see the README swap table.
  #checkov:skip=CKV_GCP_12:Network policy is always on in Autopilot (Dataplane V2).
  #checkov:skip=CKV_GCP_23:Alias IP (VPC-native) is always on in Autopilot.
  #checkov:skip=CKV_GCP_61:VPC flow logs belong to the subnet; Chapter 08 covers them.
  #checkov:skip=CKV_GCP_13:Client certificate auth is off by default in current GKE.
  #checkov:skip=CKV_GCP_69:Workload Identity metadata server is on by default in Autopilot.
  #checkov:skip=CKV_GCP_21:Labels come from the provider's default_labels.
  name     = "${local.name}-gke"
  location = var.region # regional: nodes spread across the region's zones

  enable_autopilot    = true
  deletion_protection = var.deletion_protection

  release_channel {
    channel = "REGULAR"
  }

  dynamic "master_authorized_networks_config" {
    for_each = length(var.api_allowed_cidrs) > 0 ? [1] : []
    content {
      dynamic "cidr_blocks" {
        for_each = var.api_allowed_cidrs
        content {
          cidr_block   = cidr_blocks.value
          display_name = "allowed"
        }
      }
    }
  }
}

# Autopilot nodes run as the project's default compute service account.
# Let them pull from this registry only.
resource "google_artifact_registry_repository_iam_member" "nodes_pull" {
  location   = google_artifact_registry_repository.this.location
  repository = google_artifact_registry_repository.this.name
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${data.google_project.this.number}-compute@developer.gserviceaccount.com"
}
