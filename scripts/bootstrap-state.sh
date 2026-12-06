#!/usr/bin/env bash
# 建立放 Terraform state 的 GCS bucket（雞生蛋問題：state bucket 本身不由這份 Terraform 管）
set -euo pipefail

PROJECT_ID="${1:?用法: ./scripts/bootstrap-state.sh <project-id>}"
BUCKET="${PROJECT_ID}-tfstate"
REGION="asia-east1"

gcloud config set project "$PROJECT_ID"

if gcloud storage buckets describe "gs://${BUCKET}" >/dev/null 2>&1; then
  echo "bucket gs://${BUCKET} 已存在，略過"
else
  gcloud storage buckets create "gs://${BUCKET}" \
    --location="$REGION" \
    --uniform-bucket-level-access \
    --public-access-prevention
  gcloud storage buckets update "gs://${BUCKET}" --versioning
fi

echo
echo "接著執行："
echo "  cd terraform && terraform init -backend-config=\"bucket=${BUCKET}\""
