# Chapter 14: the Test Kitchen (progressive delivery)
#   make local / good / bad / slow / bluegreen / reset / local-down     Stage 1  free
#   make check                                                         Stage 2  free
#   make ship / traffic / release VERSION=v2 / watch / promote / abort / undo   Stage 3  Chapter 10 platform (costs money)
#   make harden, then release VERSION=v3 [BROKEN=bad|slow]             Stage 4  same platform
#   make down / down-controller                                        Always finish with these
#
# New here? Every stage in README.md has a "Do it by hand first" block with the
# real commands each target runs. Type them once; then let make do it.

SHELL   := /bin/bash
ROOT    := $(abspath .)
APP     := $(ROOT)/app
S1      := $(ROOT)/stage-1-local
S2      := $(ROOT)/stage-2-cloud-ready
S3      := $(ROOT)/stage-3-ship/aws
S4      := $(ROOT)/stage-4-harden
CHART   := $(abspath ../chapter-10-kubernetes/helm/zero2ai-app)
CLOUDSH := $(S3)/cloud.sh
COMPOSE := docker compose -f $(S1)/docker-compose.yml
VENV    := $(ROOT)/.venv
PY      := $(VENV)/bin
K8SVER  := 1.32.0
IMGSET  := --set image.repository=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/metrics-api --set image.tag=check
# The laptop conductor needs only Python's standard library.
CONDUCT := cd $(APP) && PROMETHEUS_URL=http://localhost:9014 ROUTER_CONF=$(S1)/router/nginx.conf \
           RELOAD_CMD="$(COMPOSE) exec -T router nginx -s reload" python3 -m kitchen.conductor
ENV     ?= dev
export ENV

.PHONY: help tools local good bad slow bluegreen reset split local-down venv check \
        controller ship traffic release watch promote abort undo harden down down-controller

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-16s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools each stage needs
	@for t in docker python3 curl; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@for t in helm kubeconform kubectl aws; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t"; fi; done
	@if kubectl argo rollouts version >/dev/null 2>&1; then echo "  ok      kubectl argo rollouts"; else echo "  later   kubectl argo rollouts (plugin, Stage 3)"; fi

# ---------------------------------------------------------------- Stage 1
$(S1)/router/nginx.conf:
	cd $(APP) && python3 -c "from kitchen import router; print(router.render(0), end='')" > $@

local: $(S1)/router/nginx.conf ## Stage 1: stable v1 + canary v2 + router + Prometheus + customers
	$(COMPOSE) up -d --build
	@echo ""
	@echo "  Customers:  http://localhost:8014/predict   (header X-Kitchen says who cooked it)"
	@echo "  Stable v1:  http://localhost:8001   Canary v2: http://localhost:8002   Prometheus: http://localhost:9014"
	@echo "  Next: make good   (wait ~30 s first so Prometheus has numbers)"

good: ## Stage 1: a healthy v2 goes 10% -> 25% -> 50% -> 100%. Expect PROMOTED
	CANARY_ERROR_RATE=0 CANARY_DELAY_MS=0 $(COMPOSE) up -d canary
	$(CONDUCT) reset && sleep 20 && $(CONDUCT) canary

bad: ## Stage 1: v2 fails 20% of calls. Expect ROLLED BACK at 10%
	CANARY_ERROR_RATE=0.2 CANARY_DELAY_MS=0 $(COMPOSE) up -d canary
	-$(CONDUCT) reset && sleep 20 && $(CONDUCT) canary

slow: ## Stage 1: v2 takes 400 ms per call. Expect ROLLED BACK on p95 latency
	CANARY_ERROR_RATE=0 CANARY_DELAY_MS=400 $(COMPOSE) up -d canary
	-$(CONDUCT) reset && sleep 20 && $(CONDUCT) canary

bluegreen: ## Stage 1: test green alone, switch 100% at once, switch back if it misbehaves
	CANARY_ERROR_RATE=$(or $(GREEN_ERROR_RATE),0) CANARY_DELAY_MS=0 $(COMPOSE) up -d canary
	-$(CONDUCT) reset && sleep 10 && $(CONDUCT) bluegreen

reset: ## Stage 1: everyone back to stable
	$(CONDUCT) reset

split: ## Stage 1: who is answering right now? (20 calls through the router)
	@for i in $$(seq 1 20); do curl -s -o /dev/null -D - -X POST http://localhost:8014/predict -H 'Content-Type: application/json' \
	  -d '{"amount":42,"hour":14,"is_weekend":0,"amount_vs_avg":1,"is_large_txn":0,"is_late_night":0,"merch_txn_ct":12}' \
	  | grep -i '^x-kitchen'; done | sort | uniq -c

local-down: ## Stage 1: stop everything
	$(COMPOSE) down
	rm -f $(S1)/router/nginx.conf

# ---------------------------------------------------------------- Stage 2
venv:
	@test -x $(PY)/python || python3 -m venv $(VENV)
	@$(PY)/pip install -q -r $(APP)/requirements-dev.txt

check: venv ## Stage 2: conductor tests, chart renders for every stage, Rollout files, compose file
	cd $(APP) && $(PY)/ruff check . && $(PY)/ruff format --check . && $(PY)/pytest
	@for vals in "-f $(S2)/values.yaml" "-f $(S2)/values.yaml -f $(S3)/values.yaml" \
	             "-f $(S2)/values.yaml -f $(S3)/values.yaml -f $(S4)/values.yaml"; do \
	  out=$$(helm template fraud-live $(CHART) -n zero2ai $$vals $(IMGSET) --set 'networkPolicy.allowCidrs[0]=10.40.0.0/16') || exit 1; \
	  if command -v kubeconform >/dev/null; then echo "$$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version $(K8SVER) || exit 1; fi; \
	  echo "$$out" | grep -q '^  replicas: 0' || { echo "[ERROR] the Deployment must have 0 copies (the Rollout runs the pods)"; exit 1; }; \
	  echo "$$out" | grep -q -- '- role' || { echo "[ERROR] the ServiceMonitor must copy the role label"; exit 1; }; \
	  echo "[OK] fraud-live renders with: $$(echo $$vals | grep -o 'stage-[^ ]*' | tr '\n' ' ')"; \
	done
	@$(PY)/python $(ROOT)/stage-2-cloud-ready/check_rollouts.py $(S2)/rollout.yaml $(S4)/rollout.yaml $(S4)/analysis-template.yaml
	@$(COMPOSE) config -q && echo "[OK] docker-compose.yml is valid"
	@echo "Stage 2 checks: GREEN"

# ---------------------------------------------------------------- Stage 3
controller: ## Stage 3: install Argo Rollouts on the platform (make ship does it if needed)
	bash $(CLOUDSH) controller

ship: ## Stage 3: fraud-live v1, run by a Rollout, door on the platform ALB :8014
	bash $(CLOUDSH) ship

traffic: ## Stage 3/4: 10 minutes of customers inside the cluster
	bash $(CLOUDSH) traffic

release: ## Stage 3/4: ship a new version (VERSION=v2, optional BROKEN=bad|slow)
	bash $(CLOUDSH) release $(or $(VERSION),v2) $(BROKEN)

watch: ## Stage 3/4: live view of the Rollout
	bash $(CLOUDSH) watch

promote: ## Stage 3: a human says "next step"
	bash $(CLOUDSH) promote

abort: ## Stage 3/4: stop the release now; customers back on stable
	bash $(CLOUDSH) abort

undo: ## Stage 3/4: put the recipe back to the last good release (after an abort)
	bash $(CLOUDSH) undo

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4: Prometheus judges every step; automatic abort; PDB, zones, NetworkPolicy
	bash $(CLOUDSH) harden

# ---------------------------------------------------------------- Clean up
down: ## Remove fraud-live and its Rollout
	bash $(CLOUDSH) down

down-controller: ## Remove Argo Rollouts from the platform
	bash $(CLOUDSH) down-controller
