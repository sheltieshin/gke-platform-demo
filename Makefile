.PHONY: test run docker kind-up local-image metrics-server monitoring logging vault vault-setup vault-ui vault-check scan argocd argocd-apps argocd-ui grafana chaos kind-down destroy

KIND_CLUSTER ?= platform-demo
ENV          ?= local        # local 或 gke
REPO         ?=              # 例：https://github.com/<你的帳號>/gke-platform-demo.git

# ---------- 本機開發 ----------
test:
	pip install -q -r app/requirements-dev.txt
	ruff check app
	pytest -q app/tests

run:
	uvicorn app.main:app --reload --port 8080

docker:
	docker build -f app/Dockerfile -t carbon-api:local .

# ---------- 本機 kind 叢集（免費路線）----------
kind-up:
	kind create cluster --config local/kind-config.yaml
	kubectl get nodes

# build image 並直接載入 kind 節點，不需要 registry
local-image: docker
	kind load docker-image carbon-api:local --name $(KIND_CLUSTER)

# kind 沒有內建 metrics-server，HPA 需要它才能讀 CPU 使用率
metrics-server:
	helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
	helm repo update
	helm upgrade --install metrics-server metrics-server/metrics-server -n kube-system \
	  --set 'args={--kubelet-insecure-tls}' --wait

kind-down:
	kind delete cluster --name $(KIND_CLUSTER)

# ---------- 平台元件（kind 和 GKE 共用）----------
# kube-prometheus-stack：要先裝，Argo CD 才能同步 ServiceMonitor / PrometheusRule（需要它的 CRD）
monitoring:
	helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
	helm repo update
	kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
	kubectl -n monitoring get secret grafana-admin >/dev/null 2>&1 || \
	  kubectl -n monitoring create secret generic grafana-admin \
	    --from-literal=admin-user=admin \
	    --from-literal=admin-password="$$(openssl rand -base64 18)"
	helm upgrade --install kps prometheus-community/kube-prometheus-stack \
	  -n monitoring -f monitoring/values.yaml --wait --timeout 10m

# Loki（存日誌）+ Alloy（收集 Pod 日誌）
logging:
	helm repo add grafana https://grafana.github.io/helm-charts
	helm repo update
	helm upgrade --install loki grafana/loki -n logging --create-namespace \
	  -f logging/loki-values.yaml --wait --timeout 10m
	helm upgrade --install alloy grafana/alloy -n logging \
	  -f logging/alloy-values.yaml --wait

# Vault（dev 模式）+ Agent Injector
vault:
	helm repo add hashicorp https://helm.releases.hashicorp.com
	helm repo update
	helm upgrade --install vault hashicorp/vault -n vault --create-namespace \
	  -f vault/values.yaml --wait

vault-setup:
	./scripts/vault-setup.sh

# Vault UI：http://localhost:8200，token 是 root
vault-ui:
	kubectl -n vault port-forward svc/vault 8200:8200

# 查看注入到 Pod 裡的機密檔案（驗證 Vault 注入成功）
vault-check:
	kubectl -n carbon exec deploy/carbon-api -c carbon-api -- cat /vault/secrets/config

# Trivy：本機掃描 image（需先安裝 trivy）
scan:
	trivy image --severity HIGH,CRITICAL carbon-api:local

argocd:
	helm repo add argo https://argoproj.github.io/argo-helm
	helm repo update
	helm upgrade --install argocd argo/argo-cd -n argocd --create-namespace \
	  -f argocd/values.yaml --wait --timeout 10m

# 建立 Argo CD Application：make argocd-apps ENV=local REPO=https://github.com/xxx/gke-platform-demo.git
argocd-apps:
	@test -n "$(REPO)" || (echo "請指定 REPO=https://github.com/<帳號>/<repo>.git" && exit 1)
	sed -e 's#__REPO_URL__#$(strip $(REPO))#g' -e 's#__ENV__#$(strip $(ENV))#g' argocd/apps.yaml.tpl | kubectl apply -f -
	kubectl -n argocd get applications

# Argo CD UI：http://localhost:8081
argocd-ui:
	@echo "帳號 admin，密碼：$$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)"
	kubectl -n argocd port-forward svc/argocd-server 8081:80

# Grafana：http://localhost:3000
grafana:
	@echo "帳號 admin，密碼：$$(kubectl -n monitoring get secret grafana-admin -o jsonpath='{.data.admin-password}' | base64 -d)"
	kubectl -n monitoring port-forward svc/kps-grafana 3000:80

# 製造 5xx 觸發告警
chaos:
	kubectl run chaos -n carbon --rm -i --restart=Never --image=curlimages/curl:8.10.1 \
	  --overrides='{"spec":{"securityContext":{"runAsNonRoot":true,"runAsUser":10003,"seccompProfile":{"type":"RuntimeDefault"}},"containers":[{"name":"chaos","image":"curlimages/curl:8.10.1","command":["/bin/sh","-c","for i in $$(seq 1 600); do curl -s -o /dev/null http://carbon-api/api/v1/chaos; sleep 0.5; done"],"securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]}}}]}}'

# ---------- GKE 清理（避免燒錢）----------
destroy:
	helm uninstall vault -n vault || true
	helm uninstall alloy -n logging || true
	helm uninstall loki -n logging || true
	helm uninstall argocd -n argocd || true
	helm uninstall kps -n monitoring || true
	cd terraform && terraform destroy
