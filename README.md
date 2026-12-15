# GKE Platform Demo — Carbon API
![CI](https://github.com/sheltieshin/gke-platform-demo/actions/workflows/ci.yml/badge.svg)

一個雲原生平台的實作範例：用 Terraform 定義 GKE 基礎設施，GitHub Actions 做 CI，Argo CD 以 GitOps 方式部署，再加上 Prometheus + Grafana 監控與告警。

部署的應用是一個小型 API，把用電量（kWh）換算成碳排放量（kgCO2e）。應用本身刻意保持簡單，重點放在平台這一層：怎麼部署、怎麼觀測、怎麼擴展。

## 架構（本機 kind 環境）

```mermaid
flowchart LR
    Dev["開發者"] -->|git push| Git["GitHub"]
    Git --> CI["GitHub Actions<br/>測試與掃描"]
    Argo["Argo CD"] -->|監看| Git
    subgraph K["kind 叢集"]
        Argo -->|同步| API["carbon-api Pods"]
        HPA["HPA 3 到 6"] -->|調整數量| API
        Prom["Prometheus"] -->|抓指標| API
        Prom --> AM["Alertmanager"]
        Alloy["Alloy"] -->|收集日誌| API
        Alloy --> Loki["Loki"]
        Graf["Grafana"] -->|查詢| Prom
        Graf -->|查詢| Loki
    end
```

## 技術組成

| 層 | 技術 |
|---|---|
| IaC | Terraform（GCS remote state）：VPC、secondary ranges、Cloud NAT、GKE、Artifact Registry、Workload Identity Federation |
| 容器平台 | GKE Standard、Spot node pool、Workload Identity、private nodes、Pod Security restricted；本機使用 kind |
| CI | pytest、ruff、terraform fmt/validate、tflint、Trivy（config + image） |
| CD（GitOps） | Argo CD（automated sync、selfHeal、prune）；Kustomize base + overlays（local / gke） |
| 機密管理 | CI 透過 Workload Identity Federation 存取 GCP，不使用服務帳戶金鑰；本機以 Vault + Kubernetes 驗證 + Agent Injector 注入機密 |
| 可觀測性 | kube-prometheus-stack、ServiceMonitor、PrometheusRule、Grafana dashboard；Loki + Alloy 收集日誌 |
| 安全掃描 | Trivy：CI 掃描 IaC 與 K8s 設定；image 在本機以 `make scan` 掃描，release workflow 啟用後納入 CI |
| 設計決策 | [docs/adr](docs/adr) 0001–0004 |

## 目錄結構

```
app/                     FastAPI 服務、測試、Dockerfile
k8s/base/                共用的 Kubernetes manifests
k8s/overlays/local/      kind 環境
k8s/overlays/local-vault/ kind + Vault 機密注入
k8s/overlays/gke/        GKE 環境（image tag 由 CI 更新）
argocd/                  Argo CD values 與 Application 樣板
monitoring/              kube-prometheus-stack values、ServiceMonitor、告警規則、dashboard
logging/                 Loki + Alloy values
vault/                   Vault values（dev 模式）
terraform/               GCP 基礎設施
docs/adr/                架構決策紀錄
```

## 目前進度

- [x] 應用程式容器化，單元測試與 lint 納入 CI
- [x] 本機 kind 叢集部署，Argo CD 自動同步（Git 變更後自動部署、selfHeal、prune、rollback）
- [x] HPA 依 CPU 自動擴展
- [x] Prometheus 指標、告警規則與 Grafana dashboard
- [x] Trivy 掃描並修補相依套件弱點
- [x] Terraform 定義 GKE 與相關 GCP 資源
- [ ] 部署到 GKE，並啟用 CI 自動發版（release workflow 目前先停用）

## 在本機執行（kind）

需要：Docker（可用記憶體 6 GB 以上）、kind、kubectl、helm、Python 3.12、trivy

```bash
# 應用程式
python -m venv .venv && source .venv/bin/activate
make test
make run                  # http://localhost:8080/docs

# 叢集與平台元件
make kind-up
make metrics-server
make monitoring           # 需先於 Argo CD apps 安裝（ServiceMonitor 需要 CRD）
make logging
make argocd
make local-image
make argocd-apps ENV=local REPO=https://github.com/sheltieshin/gke-platform-demo.git

# UI
make argocd-ui            # http://localhost:8081
make grafana              # http://localhost:3000

# 其他
./scripts/loadtest.sh     # 壓測，觀察 HPA
make chaos                # 製造錯誤，觸發 CarbonApiHighErrorRate 告警
make scan                 # Trivy 掃描
make kind-down            # 刪除叢集
```

### Vault 機密注入（選用）

```bash
make vault && make vault-setup
make argocd-apps ENV=local-vault REPO=https://github.com/sheltieshin/gke-platform-demo.git
make vault-check
```

Vault 在此使用 dev 模式，只用於本機展示。正式環境需要 HA、持久化儲存與 auto-unseal。

## 部署到 GKE

需要：gcloud（含 gke-gcloud-auth-plugin）、Terraform ≥ 1.6、kubectl、helm

```bash
./scripts/bootstrap-state.sh <PROJECT_ID>
cd terraform
cp terraform.tfvars.example terraform.tfvars   # 填入 project_id、github_repo
terraform init -backend-config="bucket=<PROJECT_ID>-tfstate"
terraform apply
$(terraform output -raw get_credentials_command)
cd ..
make monitoring && make argocd
make argocd-apps ENV=gke REPO=https://github.com/sheltieshin/gke-platform-demo.git
```

接著在 GitHub Actions Variables 設定 `GCP_PROJECT_ID`、`GCP_REGION`、`AR_REPO`、`WIF_PROVIDER`、`DEPLOYER_SA`。之後每次 push 到 main，CI 會建置 image、掃描、推到 Artifact Registry，並更新 `k8s/overlays/gke` 的 image tag，再由 Argo CD 同步。

GKE 的節點、NAT 與磁碟會計費，不使用時執行 `make destroy`。

## 執行畫面

> 以下畫面來自本機 kind 叢集，尚未部署至 GKE。
> 截圖攝於 2026 年 11 月。儲存庫公開前曾重新整理，因此畫面中的 commit 編號與目前的歷史紀錄不同。

### Argo CD：GitOps 部署

![Argo CD 兩個應用程式皆為 Healthy 與 Synced](docs/images/01-argocd-apps-synced.png)

應用程式（`carbon-api`）與監控設定（`carbon-monitoring`）由 Argo CD 從 Git 儲存庫同步到叢集。

![Argo CD 自動同步紀錄](docs/images/02-argocd-auto-sync-history.png)

Prune 測試：在 Git 移除 PodDisruptionBudget（PDB）後再還原，兩次變更都由 Argo CD 自動同步。

### HPA：自動擴展

![HPA 將 Pod 從 3 個擴展到 6 個](docs/images/03-hpa-scale-out-cli.png)

壓力測試時 CPU 使用率超過 60% 目標值，HPA 將 Pod 從 3 個增加到上限 6 個。

![Grafana 顯示壓力測試期間的流量、延遲與 Pod 數量](docs/images/04-grafana-load-test-scale-out.png)

壓力測試期間，Grafana 上的流量、P50／P95 延遲與 Pod 數量變化。

### 監控與告警

![Grafana 顯示 5xx 錯誤率上升後恢復](docs/images/05-grafana-error-injection.png)

透過 `/api/v1/chaos` 端點模擬錯誤，5xx 錯誤率上升到約 70%，停止後恢復為 0%；下方可對照 Loki 日誌。

![Prometheus 告警 CarbonApiHighErrorRate 為 Firing](docs/images/06-prometheus-alert-firing.png)

錯誤率過高時觸發 `CarbonApiHighErrorRate` 告警。


## 後續規劃

- 修正 Trivy config scan 的 HIGH 項目後，將 CI 改為發現 HIGH 即中止
- App of Apps：用一個 root Application 管理所有 Application
- 將監控元件也改由 Argo CD 安裝
- 拆出獨立的 config repo，CI 改為開 PR 升版
- Alertmanager 通知接到 Slack 或 Email
- Vault 動態資料庫帳號，或改用 External Secrets Operator
- 在 PR 顯示 Terraform 成本變化（infracost）

