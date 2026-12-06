variable "project_id" {
  description = "GCP 專案 ID"
  type        = string
}

variable "region" {
  description = "區域，asia-east1 = 彰化機房"
  type        = string
  default     = "asia-east1"
}

variable "zone" {
  description = "Zonal cluster 所在 zone（zonal cluster 可用 GKE free tier 抵管理費）"
  type        = string
  default     = "asia-east1-b"
}

variable "cluster_name" {
  type    = string
  default = "platform-demo"
}

variable "node_machine_type" {
  type    = string
  default = "e2-standard-2"
}

variable "node_min_count" {
  type    = number
  default = 1
}

variable "node_max_count" {
  type    = number
  default = 3
}

variable "github_repo" {
  description = "允許部署的 GitHub repo，格式 owner/repo，例如 jia/gke-platform-demo"
  type        = string
}

variable "wif_pool_id" {
  description = "Workload Identity Pool ID。刪除後 30 天內不能重用同名，重建時請換名字"
  type        = string
  default     = "github-pool"
}
