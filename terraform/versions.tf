terraform {
  required_version = ">= 1.6"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }

  # 狀態檔放 GCS，bucket 名稱在 init 時用 -backend-config 傳入
  # terraform init -backend-config="bucket=<你的 state bucket>"
  backend "gcs" {
    prefix = "gke-platform-demo"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
