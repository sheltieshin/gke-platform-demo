# ADR 0003：自建 kube-prometheus-stack，不使用 Google Managed Prometheus

- 狀態：Accepted
- 日期：2026-11-02

## 背景
需要指標收集、告警與儀表板。GKE 提供 Managed Service for Prometheus，也可以自建開源堆疊。

## 考慮的選項
1. **Google Managed Prometheus + Cloud Monitoring**：免維運，但依 ingest 量計費，綁定 GCP。
2. **kube-prometheus-stack（Prometheus Operator + Grafana + Alertmanager）**（選擇）

## 決策
選 2。Prometheus + Grafana 是常見的開源監控組合，且自建可在不同雲上一致使用。

## 後果
- 優點：可攜、免費、可展示 ServiceMonitor / PrometheusRule 等 Operator 模式。
- 缺點：需自行維運（儲存、升級、高可用）；demo 只保留 3 天資料。
- 正式環境考量：長期儲存可接 Thanos 或改用 Managed Prometheus；日誌可加 Loki。
