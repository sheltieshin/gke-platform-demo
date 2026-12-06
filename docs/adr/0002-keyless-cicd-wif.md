# ADR 0002：CI/CD 使用 Workload Identity Federation，不使用 Service Account Key

- 狀態：Accepted
- 日期：2026-11-02

## 背景
GitHub Actions 需要推 image 到 Artifact Registry 並部署到 GKE。傳統做法是建立 SA JSON 金鑰存在 GitHub Secrets。

## 決策
使用 Workload Identity Federation：GitHub 簽發 OIDC token，GCP STS 驗證後換成短效 access token，模擬 `github-deployer` SA。

- `attribute_condition` 限定只有指定 repo 能換 token。
- deployer SA 只給 `artifactregistry.writer`（限單一 repo）。原本也有 `container.developer`，改採 Argo CD 後已移除（見 ADR 0004）。

## 後果
- 優點：沒有長效金鑰可外洩，也不需要輪替；權限可追溯到 repo / branch。
- 缺點：設定較多，pool 刪除後 30 天內不能重用同名 ID。
- 延伸：可再用 `attribute.ref` 限定只有 `refs/heads/main` 能部署。

## 範圍說明
Terraform 的 apply 目前在本機執行；CI 只做 fmt / validate / tflint / 安全掃描。若要 CI 跑 plan/apply，需另建權限較大的 SA，並搭配 environment approval。
