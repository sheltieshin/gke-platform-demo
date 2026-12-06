#!/usr/bin/env bash
# 在叢集內開一個 Pod 持續打 API，觀察 HPA 擴展。Ctrl+C 結束後會自動刪除 Pod。
set -euo pipefail

echo "開始壓測，另開一個終端機執行：kubectl -n carbon get hpa -w"
kubectl run loadgen -n carbon --rm -i --tty --restart=Never \
  --image=busybox:1.36 \
  --overrides='{"spec":{"securityContext":{"runAsNonRoot":true,"runAsUser":10002,"seccompProfile":{"type":"RuntimeDefault"}},"containers":[{"name":"loadgen","image":"busybox:1.36","stdin":true,"tty":true,"command":["/bin/sh","-c","while true; do for i in $(seq 1 50); do wget -q -O- \"http://carbon-api/api/v1/emissions/electricity?kwh=$i\" >/dev/null & done; wait; done"],"securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]}}}]}}'
