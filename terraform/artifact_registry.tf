resource "google_artifact_registry_repository" "app" {
  location      = var.region
  repository_id = "apps"
  format        = "DOCKER"
  description   = "Container images for platform demo"

  # 只保留最近 10 個版本，控制儲存成本（FinOps）
  cleanup_policies {
    id     = "keep-recent"
    action = "KEEP"
    most_recent_versions {
      keep_count = 10
    }
  }

  depends_on = [google_project_service.this]
}
