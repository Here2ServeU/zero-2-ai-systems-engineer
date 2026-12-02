# Chapter 11: the Health Monitor (Observability)
#   make local / break / slow / fix / alerts / local-down     Stage 1  free
#   make check                                                Stage 2  free
#   make build / ship / test                                  Stage 3  needs the Chapter 10 platform (costs money)
#   make harden / drill / alerts-cloud / undrill              Stage 4  same platform
#   make down                                                 Always finish with this (then Chapter 10's platform-down)

SHELL  := /bin/bash
ROOT   := $(abspath .)
APP    := $(ROOT)/app
S1     := $(ROOT)/stage-1-local
S2     := $(ROOT)/stage-2-cloud-ready
CHART  := $(abspath ../chapter-10-kubernetes/helm/zero2ai-app)
CLOUDSH:= $(ROOT)/stage-3-ship/aws/cloud.sh
SMOKE  := $(abspath ../chapter-07-terraform/tests/smoke.sh)
VENV   := $(ROOT)/.venv
PY     := $(VENV)/bin
IMGSET := --set image.repository=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/metrics-api --set image.tag=check
K8SVER := 1.32.0
ENV    ?= dev
export ENV

.PHONY: help tools rules local break slow fix alerts local-down venv check build ship test harden drill alerts-cloud undrill down

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-14s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools each stage needs
	@for t in docker python3 curl; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@for t in promtool helm kubeconform kubectl aws; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t"; fi; done

rules: ## Turn stage-2-cloud-ready/slo-rules.yaml into the laptop Prometheus rule file
	python3 $(S2)/render_rules.py > $(S1)/rules.generated.yaml

# ---------------------------------------------------------------- Stage 1
local: rules ## Stage 1: app + Prometheus + Grafana + Jaeger + steady traffic on your laptop
	cd $(S1) && docker compose up -d --build
	WAIT_SECONDS=120 bash $(SMOKE) http://localhost:8000
	@echo ""
	@echo "  Metrics:     http://localhost:8000/metrics"
	@echo "  Prometheus:  http://localhost:9090   (Status > Targets, then Alerts)"
	@echo "  Grafana:     http://localhost:3000   (Dashboards > Zero2AI > Fraud API: golden signals & SLO)"
	@echo "  Jaeger:      http://localhost:16686  (Service: fraud-api)"

break: ## Stage 1 drill: 20% of /predict calls fail. Watch the fast-burn alert fire
	cd $(S1) && CHAOS_ERROR_RATE=0.2 docker compose up -d metrics-api
	@echo "Errors are flowing. In ~3 minutes: make alerts"

slow: ## Stage 1 drill: every /predict call takes 400 ms. Watch the latency alert fire
	cd $(S1) && CHAOS_DELAY_MS=400 docker compose up -d metrics-api
	@echo "Calls are slow. In ~3 minutes: make alerts"

fix: ## Stage 1: end the drill
	cd $(S1) && CHAOS_ERROR_RATE=0 CHAOS_DELAY_MS=0 docker compose up -d metrics-api

alerts: ## Stage 1: which FraudApi alerts are pending or firing in the laptop Prometheus?
	@curl -fsS http://localhost:9090/api/v1/alerts | python3 -c 'import json,sys; a=[x for x in json.load(sys.stdin)["data"]["alerts"] if x["labels"]["alertname"].startswith("FraudApi")]; [print("  %-8s %s" % (x["state"], x["labels"]["alertname"])) for x in a] or print("  (none pending or firing)")'

local-down: ## Stage 1: stop everything
	cd $(S1) && docker compose down

# ---------------------------------------------------------------- Stage 2
venv:
	@test -x $(PY)/python || python3 -m venv $(VENV)
	@$(PY)/pip install -q -r $(APP)/requirements-dev.txt pyyaml

check: venv ## Stage 2: test the app, unit-test the alert rules, render the chart for every stage
	cd $(APP) && $(PY)/ruff check . && $(PY)/ruff format --check . && $(PY)/pytest && $(PY)/pip-audit -r requirements.txt
	$(PY)/python $(S2)/render_rules.py | diff -q - $(S1)/rules.generated.yaml \
	  || { echo "rules.generated.yaml is out of date: run 'make rules'"; exit 1; }
	promtool check rules $(S1)/rules.generated.yaml
	promtool test rules $(S2)/tests/slo-rules.test.yaml
	@for vals in "-f $(S2)/values.yaml" \
	             "-f $(S2)/values.yaml -f $(ROOT)/stage-3-ship/aws/values.yaml -f $(S2)/slo-rules.yaml" \
	             "-f $(S2)/values.yaml -f $(ROOT)/stage-3-ship/aws/values.yaml -f $(S2)/slo-rules.yaml -f $(ROOT)/stage-4-harden/values.yaml"; do \
	  out=$$(helm template metrics-api $(CHART) -n zero2ai $$vals $(IMGSET) --set-file grafanaDashboard.json=$(S2)/dashboard.json --set 'networkPolicy.allowCidrs[0]=10.40.0.0/16') || exit 1; \
	  if command -v kubeconform >/dev/null; then echo "$$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version $(K8SVER) || exit 1; fi; \
	  echo "[OK] chart renders with: $$(echo $$vals | grep -o '[a-z0-9-]*/[a-z-]*\.yaml' | tr '\n' ' ')"; \
	done
	cd $(S1) && docker compose config -q && echo "[OK] docker-compose.yml is valid"
	@echo "Stage 2 checks: GREEN"

# ---------------------------------------------------------------- Stage 3
build: ## Stage 3: build this app for linux/amd64 and push it to ECR (repository metrics-api)
	bash $(CLOUDSH) build

ship: ## Stage 3: release + ServiceMonitor + SLO rules + dashboard (needs Chapter 10's platform)
	bash $(CLOUDSH) ship

test: ## Stage 3: app, /metrics, Prometheus is scraping, rules loaded, load balancer
	bash $(CLOUDSH) test

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4: + autoscaling, PDB, zone spread, NetworkPolicy
	bash $(CLOUDSH) harden

drill: ## Stage 4 drill: 20% failures in the cloud; the page fires in a few minutes
	bash $(CLOUDSH) break

alerts-cloud: ## Stage 4: which FraudApi alerts are pending or firing in the cluster?
	bash $(CLOUDSH) alerts

undrill: ## Stage 4: roll back the drill
	bash $(CLOUDSH) fix

# ---------------------------------------------------------------- Clean up
down: ## Remove this chapter's app from the cluster (the platform stays)
	bash $(CLOUDSH) down
