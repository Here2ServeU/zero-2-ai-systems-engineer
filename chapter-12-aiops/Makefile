# Chapter 12: the Night Guard (AIOps)
#   make demo / watch-local                     Stage 1  free (watch-local needs Chapter 11's `make local`)
#   make check                                  Stage 2  free
#   make build / ship / run                     Stage 3  needs the Chapter 10 platform (costs money)
#   make harden / load / run / pause / resume   Stage 4  same platform
#   make down                                   Always finish with this

SHELL  := /bin/bash
ROOT   := $(abspath .)
APP    := $(ROOT)/app
CHART  := $(abspath ../chapter-10-kubernetes/helm/zero2ai-app)
CLOUDSH:= $(ROOT)/stage-3-ship/aws/cloud.sh
VENV   := $(ROOT)/.venv
PY     := $(VENV)/bin
IMGSET := --set image.repository=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/aiops --set image.tag=check
K8SVER := 1.32.0
ENV    ?= dev
export ENV

.PHONY: help venv demo watch-local check image build ship run harden load pause resume down

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

venv:
	@test -x $(PY)/python || python3 -m venv $(VENV)
	@$(PY)/pip install -q -r $(APP)/requirements-dev.txt

# ---------------------------------------------------------------- Stage 1
demo: venv ## Stage 1: the guard on made-up numbers (quiet night, busy night, spike, at the cap)
	cd $(APP) && $(PY)/python -m aiops.demo

watch-local: venv ## Stage 1: the guard reads YOUR laptop Prometheus (run `make local` in Chapter 11 first)
	@curl -fsS http://localhost:9090/-/ready >/dev/null || { echo "No Prometheus on :9090. Run: cd ../chapter-11-monitoring && make local"; exit 1; }
	cd $(APP) && PROMETHEUS_URL=http://localhost:9090 SIGNALS=app LOOKBACK_MINUTES=10 MODE=report \
	  $(PY)/python -m aiops.watcher | $(PY)/python -m json.tool

# ---------------------------------------------------------------- Stage 2
check: venv ## Stage 2: lint, unit tests (with fakes), audit, render the chart for every stage
	cd $(APP) && $(PY)/ruff check . && $(PY)/ruff format --check . && $(PY)/pytest && $(PY)/pip-audit -r requirements.txt
	@for vals in "-f $(ROOT)/stage-2-cloud-ready/values.yaml" \
	             "-f $(ROOT)/stage-2-cloud-ready/values.yaml -f $(ROOT)/stage-3-ship/aws/values.yaml" \
	             "-f $(ROOT)/stage-2-cloud-ready/values.yaml -f $(ROOT)/stage-3-ship/aws/values.yaml -f $(ROOT)/stage-4-harden/values.yaml"; do \
	  out=$$(helm template aiops $(CHART) -n zero2ai $$vals $(IMGSET)) || exit 1; \
	  if command -v kubeconform >/dev/null; then echo "$$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version $(K8SVER) || exit 1; fi; \
	  echo "[OK] chart renders with: $$(echo $$vals | grep -o 'stage-[^ ]*' | tr '\n' ' ')"; \
	done
	@out=$$(helm template aiops $(CHART) -f $(ROOT)/stage-2-cloud-ready/values.yaml -f $(ROOT)/stage-4-harden/values.yaml $(IMGSET) -s templates/rbac.yaml); \
	  echo "$$out" | grep -q 'resourceNames:' && ! echo "$$out" | grep -q '"\*"' \
	  && echo "[OK] RBAC is limited to named objects, no wildcards" || { echo "[ERROR] RBAC is too broad"; exit 1; }
	@echo "Stage 2 checks: GREEN"

image: ## Stage 2: build the container locally and run the demo inside it
	docker build -t zero2ai-aiops:ch12-local $(APP)
	docker run --rm zero2ai-aiops:ch12-local

# ---------------------------------------------------------------- Stage 3
build: ## Stage 3: build for linux/amd64 and push to ECR (repository aiops)
	bash $(CLOUDSH) build

ship: ## Stage 3: the guard as a report-only CronJob, watching Chapter 11's metrics-api
	bash $(CLOUDSH) ship

run: ## Stage 3/4: run the guard now; show its report and the Event it left
	bash $(CLOUDSH) run

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4: may act, inside guardrails
	bash $(CLOUDSH) harden

load: ## Stage 4: make metrics-api busy for 4 minutes
	bash $(CLOUDSH) load

pause: ## Stage 4: kill switch ON (the guard only reports)
	bash $(CLOUDSH) pause

resume: ## Stage 4: kill switch OFF
	bash $(CLOUDSH) resume

# ---------------------------------------------------------------- Clean up
down: ## Remove the guard from the cluster (Chapter 11's app and the platform stay)
	bash $(CLOUDSH) down
