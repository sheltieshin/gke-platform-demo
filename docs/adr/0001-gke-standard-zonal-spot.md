# ADR 0001：使用 GKE Standard（Zonal）+ Spot 節點

- 狀態：Accepted
- 日期：2026-11-02

## 背景
這是個人 demo 平台，需要實際操作節點、node pool、自動擴展等 K8s 細節，同時要把成本壓到最低。

## 考慮的選項
1. **GKE Autopilot**：免管節點、按 Pod 計費，但看不到節點層，較難展示 node pool / 節點擴展設計。
2. **GKE Standard Regional**：控制平面高可用，但管理費無法用 free tier 抵，且節點數乘以 zone 數。
3. **GKE Standard Zonal + Spot node pool**（選擇）

## 決策
選 3。Zonal cluster 的控制平面管理費可由 GKE free tier 抵用；Spot VM 價格遠低於一般 VM。

## 後果
- 優點：成本最低；可完整展示 node pool、autoscaling、Workload Identity、private nodes。
- 缺點：單一 zone，無 zone 級容錯；Spot 節點可能被回收。
- 緩解：PodDisruptionBudget + 2 個以上 replica；正式環境應改 Regional cluster，並將 Spot 只用在可中斷工作負載，另配 on-demand node pool。
