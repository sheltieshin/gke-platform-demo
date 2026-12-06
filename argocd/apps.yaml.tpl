# 由 `make argocd-apps` 填入 __REPO_URL__ 與 __ENV__ 後套用，不要直接 kubectl apply 這個檔
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: carbon-api
  namespace: argocd
spec:
  project: default
  source:
    repoURL: __REPO_URL__
    targetRevision: main
    path: k8s/overlays/__ENV__
  destination:
    server: https://kubernetes.default.svc
    namespace: carbon
  syncPolicy:
    automated:
      prune: true    # Git 裡刪掉的資源，叢集也刪
      selfHeal: true # 有人手動 kubectl 改了，自動改回 Git 的狀態
    syncOptions:
      - CreateNamespace=true
    retry:
      limit: 5
      backoff:
        duration: 10s
        factor: 2
        maxDuration: 3m
---
# 監控設定（ServiceMonitor / 告警 / Dashboard）也走 GitOps
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: carbon-monitoring
  namespace: argocd
spec:
  project: default
  source:
    repoURL: __REPO_URL__
    targetRevision: main
    path: monitoring/manifests
  destination:
    server: https://kubernetes.default.svc
    namespace: carbon
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
