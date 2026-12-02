# Chapter 15: the Control Room (dashboards as code)
#   make dashboards                                    regenerate the JSON from app/control_room (after editing it)
#   make local / break / fix / local-down              Stage 1  free
#   make check                                         Stage 2  free
#   make ship / test / grafana                         Stage 3  needs the Chapter 10 platform (costs money)
#   make harden / cost-ui                              Stage 4  same platform
#   make down                                          Always finish with this (then Chapter 10's platform-down)
#
# New here? Every stage in README.md has a "Do it by hand first" block with the
# real commands each target runs. Type them once; then let make do it.

SHELL   := /bin/bash
ROOT    := $(abspath .)
APP     := $(ROOT)/app
S1      := $(ROOT)/stage-1-local
S2      := $(ROOT)/stage-2-cloud-ready
S4      := $(ROOT)/stage-4-harden
CLOUDSH := $(ROOT)/stage-3-ship/aws/cloud.sh
COMPOSE := docker compose -f $(S1)/docker-compose.yml
VENV    := $(ROOT)/.venv
PY      := $(VENV)/bin
K8SVER  := 1.32.0
ENV     ?= dev
export ENV

.PHONY: help tools dashboards local break fix local-down venv check ship test grafana harden cost-ui down

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools each stage needs
	@for t in docker python3 curl; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@for t in promtool kubeconform kubectl helm aws; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t"; fi; done

dashboards: ## Turn app/control_room (Python) into stage-2-cloud-ready/dashboards/*.json
	cd $(APP) && python3 -m control_room.build $(S2)/dashboards

# ---------------------------------------------------------------- Stage 1
$(S1)/.env:
	@umask 077; printf 'GRAFANA_ADMIN_PASSWORD=%s\n' "$$(python3 -c 'import secrets; print(secrets.token_urlsafe(18))')" > $@
	@echo "Wrote $@ (a random Grafana admin password; git ignores it)"

local: $(S1)/.env ## Stage 1: fraud API + Prometheus + Grafana (the control room) + customers
	$(COMPOSE) up -d --build
	@echo ""
	@echo "  Control room: http://localhost:3015   (opens on it; read-only without logging in)"
	@echo "  Prometheus:   http://localhost:9015   Fraud API: http://localhost:8015"

break: ## Stage 1 drill: 20% of fraud checks fail. Watch the control room turn red
	CHAOS_ERROR_RATE=0.2 $(COMPOSE) up -d fraud-api

fix: ## Stage 1: end the drill
	CHAOS_ERROR_RATE=0 $(COMPOSE) up -d fraud-api

local-down: ## Stage 1: stop everything
	$(COMPOSE) down

# ---------------------------------------------------------------- Stage 2
venv:
	@test -x $(PY)/python || python3 -m venv $(VENV)
	@$(PY)/pip install -q -r $(APP)/requirements-dev.txt

check: venv ## Stage 2: dashboard tests, PromQL syntax, alert-rule tests, manifests, compose file
	cd $(APP) && $(PY)/ruff check . && $(PY)/ruff format --check . && $(PY)/pytest
	cd $(APP) && $(PY)/python -m control_room.build --promql-check $(S4)/tests/dashboard-queries.plain.yaml
	promtool check rules $(S4)/tests/dashboard-queries.plain.yaml && rm -f $(S4)/tests/dashboard-queries.plain.yaml
	$(PY)/python -c "import yaml,sys; print(yaml.safe_dump(yaml.safe_load(open(sys.argv[1]))['spec'], sort_keys=False), end='')" \
	  $(S4)/control-room-rules.yaml > $(S4)/tests/control-room-rules.plain.yaml
	promtool check rules $(S4)/tests/control-room-rules.plain.yaml
	cd $(S4)/tests && promtool test rules control-room-rules.test.yaml
	@if command -v kubectl >/dev/null; then \
	  for k in $(S2) $(S4); do out=$$(kubectl kustomize $$k) || exit 1; \
	    if command -v kubeconform >/dev/null; then echo "$$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version $(K8SVER) || exit 1; fi; \
	    echo "$$out" | grep -q 'grafana_dashboard: "1"' || { echo "[ERROR] dashboards must carry the grafana_dashboard label"; exit 1; }; \
	    echo "[OK] kustomize renders $$(basename $$k)"; done; \
	else echo "kubectl not installed: kustomize render skipped"; fi
	@GRAFANA_ADMIN_PASSWORD=check $(COMPOSE) config -q && echo "[OK] docker-compose.yml is valid"
	@echo "Stage 2 checks: GREEN"

# ---------------------------------------------------------------- Stage 3
ship: ## Stage 3: dashboards into the platform's Grafana (deploys Chapter 11's app if nothing is running)
	bash $(CLOUDSH) ship

test: ## Stage 3: ask Grafana's API: both dashboards loaded, read-only?
	bash $(CLOUDSH) test

grafana: ## Stage 3/4: open the platform Grafana on http://localhost:3015
	bash $(CLOUDSH) grafana

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4: + alerts for the control room itself + OpenCost (real prices)
	bash $(CLOUDSH) harden

cost-ui: ## Stage 4: open OpenCost's UI on http://localhost:9091
	bash $(CLOUDSH) cost-ui

# ---------------------------------------------------------------- Clean up
down: ## Remove the dashboards, alerts and OpenCost from the cluster
	bash $(CLOUDSH) down
