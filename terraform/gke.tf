# 節點用的最小權限 SA（不用 Compute default SA，那個預設是 Editor）
resource "google_service_account" "gke_nodes" {
  account_id   = "${var.cluster_name}-nodes"
  display_name = "GKE node service account"
}

locals {
  node_roles = [
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/stackdriver.resourceMetadata.writer",
    "roles/artifactregistry.reader",
  ]
}

resource "google_project_iam_member" "gke_nodes" {
  for_each = toset(local.node_roles)
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${google_service_account.gke_nodes.email}"
}

resource "google_container_cluster" "this" {
  name     = var.cluster_name
  location = var.zone # zonal：控制平面管理費可被 GKE free tier 抵掉

  network    = google_compute_network.vpc.id
  subnetwork = google_compute_subnetwork.gke.id

  # 不用預設 node pool，改用下面自己管理的
  remove_default_node_pool = true
  initial_node_count       = 1

  deletion_protection = false # demo 用，方便 destroy；正式環境要 true

  release_channel {
    channel = "REGULAR"
  }

  ip_allocation_policy {
    cluster_secondary_range_name  = "pods"
    services_secondary_range_name = "services"
  }

  # 節點不拿外部 IP；控制平面保留公開端點讓 GitHub Actions 連得到
  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false
    master_ipv4_cidr_block  = "172.16.0.0/28"
  }

  # Pod 用 Workload Identity 取得 GCP 權限，不掛金鑰
  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  # 監控自己架 kube-prometheus-stack（見 docs/adr/0003），關掉 Managed Prometheus 避免重複
  monitoring_config {
    enable_components = ["SYSTEM_COMPONENTS"]
    managed_prometheus {
      enabled = false
    }
  }

  depends_on = [google_project_service.this]
}

resource "google_container_node_pool" "spot" {
  name     = "spot-pool"
  cluster  = google_container_cluster.this.id
  location = var.zone

  autoscaling {
    min_node_count = var.node_min_count
    max_node_count = var.node_max_count
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  node_config {
    machine_type    = var.node_machine_type
    spot            = true # Spot VM 便宜很多，demo 可接受被回收
    disk_type       = "pd-standard"
    disk_size_gb    = 50
    service_account = google_service_account.gke_nodes.email
    oauth_scopes    = ["https://www.googleapis.com/auth/cloud-platform"]

    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    labels = {
      env = "demo"
    }
  }
}
