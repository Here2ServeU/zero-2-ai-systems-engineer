# Chapter 10: the Apartment Building (Kubernetes)
#   make cluster / local (or local-up) / local-test / heal / local-down     Stage 1  free
#   make check / local-helm / local-helm-down                 Stage 2  free
#   make check-aws / platform-up / build / ship / test        Stage 3  costs money while it runs
#   make harden / harden-policy / test4                       Stage 4  costs money while it runs
#   make down / platform-down                                 Always finish with these

SHELL  := /bin/bash
CLOUD  ?= aws
ENV    ?= dev
TF     ?= terraform

ROOT   := $(abspath .)
CHART  := $(ROOT)/helm/zero2ai-app
APPSRC := $(ROOT)/app
CLOUDSH:= $(ROOT)/stage-3-ship/aws/cloud.sh
V2     := -f $(ROOT)/stage-2-cloud-ready/values.yaml
V3     := $(V2) -f $(ROOT)/stage-3-ship/aws/values.yaml
V4     := $(V3) -f $(ROOT)/stage-4-harden/values.yaml
IMGSET := --set image.repository=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/fraud-api --set image.tag=check
K8SVER := 1.32.0
TAG    ?= $(shell git rev-parse --short HEAD 2>/dev/null || echo manual)
GITHUB_REPOSITORY ?= $(shell git config --get remote.origin.url | sed -E 's#^(git@github.com:|https://github.com/)##; s#\.git$$##')

export ENV

.PHONY: help tools cluster local local-up local-test heal local-down check local-helm local-helm-down \
        check-aws platform-up platform-down build ship test harden harden-policy test4 down urls

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-16s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools each stage needs
	@for t in docker kubectl; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@for t in kind helm kubeconform aws $(TF) az gcloud; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t"; fi; done

# ---------------------------------------------------------------- Stage 1
cluster: ## Stage 1: create a 3-node practice cluster with kind (skip if you use Docker Desktop's Kubernetes)
	kind create cluster --name zero2ai --config $(ROOT)/stage-1-local/kind-config.yaml
	kubectl get nodes -L topology.kubernetes.io/zone

local: ## Stage 1: build this chapter's app, deploy 2 copies with plain YAML, wait for Ready
	bash $(ROOT)/scripts/local-up.sh

local-up: local ## Stage 1: same as 'make local'

local-test: ## Stage 1: call /health, /ready, /predict through the Service
	bash $(ROOT)/scripts/local-test.sh

heal: ## Stage 1: delete a copy on purpose and watch Kubernetes replace it
	kubectl get pods -l app=zero2ai-fraud-api
	kubectl delete pod $$(kubectl get pods -l app=zero2ai-fraud-api -o jsonpath='{.items[0].metadata.name}') --wait=false
	sleep 3; kubectl get pods -l app=zero2ai-fraud-api
	kubectl rollout status deployment/zero2ai-fraud-api --timeout=120s

local-down: ## Stage 1: remove the YAML deployment
	bash $(ROOT)/scripts/local-down.sh

# ---------------------------------------------------------------- Stage 2
check: ## Stage 2: lint and render the chart for every stage, schema-check everything (no cluster needed)
	helm lint $(CHART) $(V4) $(IMGSET)
	@for vals in "$(V2)" "$(V3)" "$(V4)" "$(V4) -f $(ROOT)/stage-4-harden/values-prod.yaml"; do \
	  out=$$(helm template fraud-api $(CHART) -n zero2ai $$vals $(IMGSET) --set 'networkPolicy.allowCidrs[0]=10.40.0.0/16') || exit 1; \
	  if command -v kubeconform >/dev/null; then echo "$$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version $(K8SVER) || exit 1; fi; \
	  echo "[OK] rendered: $$(echo "$$vals" | grep -o 'stage-[0-9][^ ]*' | tr '\n' ' ')"; \
	done
	@if command -v kubeconform >/dev/null; then kubeconform -strict -summary -kubernetes-version $(K8SVER) $(ROOT)/stage-1-local/deployment.yaml $(ROOT)/stage-1-local/service.yaml; fi
	@out=$$(helm template fraud-api $(CHART) $(V4) $(IMGSET) -s templates/deployment.yaml); \
	  echo "$$out" | grep -q 'path: /ready' && echo "$$out" | grep -q 'runAsUser: 10001' && echo "$$out" | grep -q 'topology.kubernetes.io/zone' \
	  && echo "[OK] Stage 4 deployment: /ready readiness, user 10001, zone spread" || { echo "[ERROR] Stage 4 deployment is missing a safety net"; exit 1; }
	@for d in stage-3-ship/azure stage-3-ship/gcp; do (cd $(ROOT)/$$d && $(TF) fmt -check && $(TF) init -backend=false -input=false >/dev/null && $(TF) validate) || exit 1; done
	@if command -v checkov >/dev/null; then checkov -d $(ROOT)/stage-3-ship --framework terraform --quiet --compact --skip-download; fi
	@echo "Stage 2 checks: GREEN"

local-helm: ## Stage 2: install the SAME chart on your laptop cluster and run helm test
	@docker image inspect zero2ai-fraud-api:ch10-local >/dev/null 2>&1 || bash $(ROOT)/scripts/local-up.sh
	helm upgrade --install fraud-api $(CHART) $(V2) -f $(ROOT)/stage-2-cloud-ready/values-local.yaml --wait --timeout 5m
	helm test fraud-api --logs
	APP=fraud-api SVC=fraud-api bash $(ROOT)/scripts/local-test.sh

local-helm-down: ## Stage 2: remove the local Helm release
	helm uninstall fraud-api --wait || true

# ---------------------------------------------------------------- Stage 3
check-aws: ## Stage 3 (AWS): check your AWS login may build the platform (free, changes nothing)
	bash $(ROOT)/scripts/check-aws-permissions.sh $(ENV)

platform-up: ## Stage 3 (AWS): build the shared EKS platform (~20 min*, see PLATFORM.md)
	bash $(ROOT)/scripts/platform-up.sh $(ENV)

urls: ## Stage 3 (AWS): print every platform address
	bash $(ROOT)/scripts/urls.sh

build: ## Stage 3 (AWS): build this chapter's app for linux/amd64 and push it to ECR
	bash $(CLOUDSH) build

ship: ## Stage 3: deploy (CLOUD=aws|azure|gcp)
ifeq ($(CLOUD),aws)
	bash $(CLOUDSH) ship
else ifeq ($(CLOUD),azure)
	cd $(ROOT)/stage-3-ship/azure && $(TF) init -input=false && \
	  ARM_SUBSCRIPTION_ID=$$(az account show --query id -o tsv) $(TF) apply -var='environment=$(ENV)'
	cd $(ROOT)/stage-3-ship/azure && eval "$$($(TF) output -raw get_credentials)" && \
	  az acr login --name "$$($(TF) output -raw acr_name)" && \
	  IMG="$$($(TF) output -raw acr_login_server)/fraud-api:$(TAG)" && \
	  docker buildx build --platform linux/amd64 -t "$$IMG" --push $(APPSRC) && \
	  helm upgrade --install fraud-api $(CHART) -n zero2ai --create-namespace $(V2) \
	    --set image.repository="$${IMG%:*}" --set image.tag=$(TAG) --set env.APP_VERSION=ch10-aks --wait --timeout 10m
	$(MAKE) --no-print-directory test-generic
else ifeq ($(CLOUD),gcp)
	cd $(ROOT)/stage-3-ship/gcp && $(TF) init -input=false && \
	  $(TF) apply -var="project_id=$$(gcloud config get-value project 2>/dev/null)" -var='environment=$(ENV)'
	cd $(ROOT)/stage-3-ship/gcp && eval "$$($(TF) output -raw get_credentials)" && \
	  REG="$$($(TF) output -raw registry)" && gcloud auth configure-docker "$${REG%%/*}" --quiet && \
	  docker buildx build --platform linux/amd64 -t "$$REG/fraud-api:$(TAG)" --push $(APPSRC) && \
	  helm upgrade --install fraud-api $(CHART) -n zero2ai --create-namespace $(V2) \
	    --set image.repository="$$REG/fraud-api" --set image.tag=$(TAG) --set env.APP_VERSION=ch10-gke --wait --timeout 15m
	$(MAKE) --no-print-directory test-generic
else
	@echo "CLOUD must be aws, azure or gcp"; exit 1
endif

test: ## Stage 3 (AWS): tunnel, helm test, and the platform load balancer
	bash $(CLOUDSH) test

test-generic:
	helm test fraud-api -n zero2ai --logs
	NAMESPACE=zero2ai APP=fraud-api SVC=fraud-api bash $(ROOT)/scripts/local-test.sh

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4 (AWS): production values. Set SIGNED_IMAGE=<Chapter 09 release image> first
	bash $(CLOUDSH) harden

harden-policy: ## Stage 4 (AWS): install Kyverno and refuse unsigned images
	GITHUB_REPOSITORY=$(GITHUB_REPOSITORY) bash $(CLOUDSH) policy

test4: ## Stage 4 (AWS): load balancer, safety nets, zone spread, unsigned image refused
	bash $(CLOUDSH) test4

# ---------------------------------------------------------------- Clean up
down: ## Remove this chapter's app (CLOUD=aws keeps the shared platform; azure/gcp delete the cluster)
ifeq ($(CLOUD),aws)
	bash $(CLOUDSH) down
else ifeq ($(CLOUD),azure)
	-helm uninstall fraud-api -n zero2ai --wait
	cd $(ROOT)/stage-3-ship/azure && ARM_SUBSCRIPTION_ID=$$(az account show --query id -o tsv) $(TF) destroy -var='environment=$(ENV)'
else
	-helm uninstall fraud-api -n zero2ai --wait
	cd $(ROOT)/stage-3-ship/gcp && $(TF) destroy -var="project_id=$$(gcloud config get-value project 2>/dev/null)" -var='environment=$(ENV)'
endif

platform-down: ## Destroy the whole AWS platform for ENV (every chapter's apps too)
	bash $(ROOT)/scripts/platform-down.sh $(ENV)
