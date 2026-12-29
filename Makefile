APP_DIR := app
CHART_DIR := gitops/charts/gitops-demo
ARGO_DIR := gitops/argocd

.PHONY: help test vet build docker-build helm-lint helm-template helm-dev helm-prod install-argocd apply-gitops

help: ## Show available targets
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  %-16s %s\n", $$1, $$2}'

test: ## Run app unit tests
	cd $(APP_DIR) && go test ./...

vet: ## Vet app code
	cd $(APP_DIR) && go vet ./...

build: ## Build static binary
	cd $(APP_DIR) && CGO_ENABLED=0 go build -trimpath -o ../bin/server .

docker-build: ## Build container image locally
	docker build --build-arg VERSION=dev -t gitops-demo:dev $(APP_DIR)

helm-lint: ## Lint Helm chart
	helm lint $(CHART_DIR)

helm-template: ## Render chart with default values
	helm template gitops-demo $(CHART_DIR)

helm-dev: ## Render chart with dev values
	helm template gitops-demo $(CHART_DIR) -f $(CHART_DIR)/values-dev.yaml

helm-prod: ## Render chart with prod values
	helm template gitops-demo $(CHART_DIR) -f $(CHART_DIR)/values-prod.yaml

install-argocd: ## Install Argo CD into the current cluster
	./bootstrap/install-argocd.sh

apply-gitops: ## Apply Argo CD project and applications
	./bootstrap/bootstrap-gitops.sh
