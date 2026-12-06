# 這些值要填到 GitHub repo 的 Settings > Secrets and variables > Actions > Variables

output "GCP_PROJECT_ID" {
  value = var.project_id
}

output "GCP_REGION" {
  value = var.region
}

output "GKE_CLUSTER" {
  value = google_container_cluster.this.name
}

output "GKE_LOCATION" {
  value = google_container_cluster.this.location
}

output "AR_REPO" {
  value = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.app.repository_id}"
}

output "WIF_PROVIDER" {
  value = google_iam_workload_identity_pool_provider.github.name
}

output "DEPLOYER_SA" {
  value = google_service_account.deployer.email
}

output "get_credentials_command" {
  value = "gcloud container clusters get-credentials ${google_container_cluster.this.name} --zone ${var.zone} --project ${var.project_id}"
}
