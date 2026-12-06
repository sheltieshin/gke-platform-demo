# ADR 0004：以 Argo CD（GitOps pull 模式）取代 CI 直接 kubectl apply

- 狀態：Accepted（取代 ADR 0002 中「CI 部署到 GKE」的部分）
- 日期：2026-11-02

## 背景
原本 GitHub Actions 拿到 GKE 憑證後直接 `kubectl apply`（push 模式）。問題：
- CI 需要叢集寫入權限，CI 被入侵 = 叢集被入侵。
- 有人手動 `kubectl edit`，叢集狀態就跟 Git 不一致（drift），沒人知道。
- 回滾要重跑 pipeline。

## 決策
採 GitOps pull 模式：
- **CI（GitHub Actions）**：測試、build、Trivy 掃描、push image，最後把新 tag commit 到 `k8s/overlays/gke`。
- **CD（Argo CD，在叢集內）**：監看 Git，發現差異就同步；`selfHeal` 自動修正手動變更，`prune` 清掉 Git 已刪除的資源。
- 環境差異用 Kustomize overlay（`local` / `gke`）表達，同一份 base。

## 後果
- 優點：CI 的 SA 移除 `container.developer`，只剩推 image 權限；Git 成為唯一真實來源；回滾 = `git revert`；Argo CD UI 可看到同步狀態與差異。
- 缺點：多一套元件要維運；CI 需要 `contents: write` 推回 repo（若 main 有 branch protection 需另外放行 bot）。
- 正式環境考量：設定檔放獨立的 config repo，避免應用程式 repo 被 bot commit 洗版；Argo CD 接 SSO + RBAC；用 Argo CD Image Updater 或 PR 方式升版並加人工審核。
