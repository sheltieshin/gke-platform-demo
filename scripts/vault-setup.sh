#!/usr/bin/env bash
# 設定 Vault：開 Kubernetes 驗證 → 寫一筆機密 → 建最小權限 policy → 綁定 carbon-api 的 ServiceAccount
set -euo pipefail

kubectl -n vault exec -i vault-0 -- env VAULT_TOKEN=root sh -s <<'SCRIPT'
set -e

# 1. 開啟 Kubernetes 驗證：Pod 用自己的 ServiceAccount token 向 Vault 證明身分
vault auth enable kubernetes 2>/dev/null || echo "kubernetes auth 已啟用"
vault write auth/kubernetes/config \
  kubernetes_host="https://${KUBERNETES_PORT_443_TCP_ADDR}:443"

# 2. 寫入一筆機密（dev 模式預設已開好 KV v2 在 secret/）
vault kv put secret/carbon-api/config api_key="demo-not-a-real-secret"

# 3. Policy：只能讀 carbon-api 自己的路徑（最小權限）
vault policy write carbon-api - <<'EOF'
path "secret/data/carbon-api/*" {
  capabilities = ["read"]
}
EOF

# 4. Role：只有 carbon namespace 裡名為 carbon-api 的 ServiceAccount 能拿到上面的 policy
vault write auth/kubernetes/role/carbon-api \
  bound_service_account_names=carbon-api \
  bound_service_account_namespaces=carbon \
  policies=carbon-api \
  ttl=1h

echo
echo "完成。驗證：vault kv get secret/carbon-api/config"
SCRIPT
