output "cluster_name" {
  description = "GKE cluster name."
  value       = google_container_cluster.this.name
}

output "registry" {
  description = "Push images here, e.g. <registry>/fraud-api:ch10."
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.this.repository_id}"
}

output "get_credentials" {
  description = "Points kubectl at this cluster."
  value       = "gcloud container clusters get-credentials ${google_container_cluster.this.name} --region ${var.region} --project ${var.project_id}"
}
