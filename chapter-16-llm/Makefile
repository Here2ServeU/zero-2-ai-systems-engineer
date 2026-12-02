# Chapter 16: the Translator's Desk (LLM gateway)
#   make local [PROVIDER=anthropic|openai|gemini] / ask / metrics / local-down   Stage 1  free with the fake provider
#   make check                                                                   Stage 2  free
#   make build / ship [PROVIDER=...] / test                                      Stage 3  needs the Chapter 10 platform (costs money)
#   make harden                                                                  Stage 4  same platform
#   make down                                                                    Always finish with this
#
# New here? Every stage in README.md has a "Do it by hand first" block with the
# real commands each target runs. Type them once; then let make do it.

SHELL    := /bin/bash
ROOT     := $(abspath .)
APP      := $(ROOT)/app
S1       := $(ROOT)/stage-1-local
S2       := $(ROOT)/stage-2-cloud-ready
S3       := $(ROOT)/stage-3-ship/aws
S4       := $(ROOT)/stage-4-harden
CHART    := $(abspath ../chapter-10-kubernetes/helm/zero2ai-app)
CLOUDSH  := $(S3)/cloud.sh
COMPOSE  := docker compose -f $(S1)/docker-compose.yml
VENV     := $(ROOT)/.venv
PY       := $(VENV)/bin
K8SVER   := 1.32.0
IMGSET   := --set image.repository=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/llm-api --set image.tag=check
PROVIDER ?= fake
Q        ?= In one sentence: what does KYC mean at a bank?
ENV      ?= dev
export ENV

.PHONY: help tools local ask metrics local-down venv check image build ship test harden down

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools each stage needs
	@for t in docker python3 curl; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@for t in promtool helm kubeconform kubectl aws; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t"; fi; done

# ---------------------------------------------------------------- Stage 1
local: ## Stage 1: the gateway on http://localhost:8016 (PROVIDER=fake is free; others read the key from your shell)
	@if [ "$(PROVIDER)" != fake ]; then var=$$(echo $(PROVIDER) | tr a-z A-Z)_API_KEY; \
	  [ -n "$${!var}" ] || { echo "Set $$var in this terminal first (export $$var=...). Never put it in a file."; exit 1; }; fi
	LLM_PROVIDER=$(PROVIDER) $(COMPOSE) up -d --build --wait
	curl -fsS http://localhost:8016/ready && echo

ask: ## Stage 1: ask it something (Q="...")
	@curl -fsS -X POST http://localhost:8016/v1/chat -H 'Content-Type: application/json' \
	  -d "$$(python3 -c 'import json,sys; print(json.dumps({"question": sys.argv[1], "max_tokens": 120}))' "$(Q)")" | python3 -m json.tool

metrics: ## Stage 1: calls, tokens and estimated cost so far
	@curl -fsS http://localhost:8016/metrics | grep -E '^llm_(requests|tokens|cost_usd|retries)_total'

local-down: ## Stage 1: stop it
	$(COMPOSE) down

# ---------------------------------------------------------------- Stage 2
venv:
	@test -x $(PY)/python || python3 -m venv $(VENV)
	@$(PY)/pip install -q -r $(APP)/requirements-dev.txt pyyaml==6.0.2

check: venv ## Stage 2: tests (fake HTTP for every provider), audit, alert-rule tests, chart renders
	cd $(APP) && $(PY)/ruff check . && $(PY)/ruff format --check . && $(PY)/pytest && $(PY)/pip-audit -r requirements.txt
	$(PY)/python -c "import yaml,sys; d=yaml.safe_load(open(sys.argv[1])); print(yaml.safe_dump({'groups': d['prometheusRule']['groups']}, sort_keys=False), end='')" \
	  $(S4)/values.yaml > $(S4)/tests/llm-gateway-rules.plain.yaml
	promtool check rules $(S4)/tests/llm-gateway-rules.plain.yaml
	cd $(S4)/tests && promtool test rules llm-gateway-rules.test.yaml
	@for vals in "-f $(S2)/values.yaml" "-f $(S2)/values.yaml -f $(S3)/values.yaml" \
	             "-f $(S2)/values.yaml -f $(S3)/values.yaml -f $(S4)/values.yaml"; do \
	  out=$$(helm template llm-api $(CHART) -n zero2ai $$vals $(IMGSET)) || exit 1; \
	  if command -v kubeconform >/dev/null; then echo "$$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version $(K8SVER) || exit 1; fi; \
	  ! echo "$$out" | grep -q 'kind: Ingress' || { echo "[ERROR] the gateway must not get a public entrance"; exit 1; }; \
	  echo "[OK] llm-api renders with: $$(echo $$vals | grep -o 'stage-[^ ]*' | tr '\n' ' ')"; \
	done
	@out=$$(helm template llm-api $(CHART) -f $(S2)/values.yaml -f $(S3)/values.yaml $(IMGSET) --set externalSecret.enabled=true --set 'externalSecret.keys[0]=ANTHROPIC_API_KEY'); \
	  echo "$$out" | grep -q 'kind: ExternalSecret' && ! echo "$$out" | grep -qi 'sk-' \
	  && echo "[OK] the key comes from Secrets Manager; none in the chart" || { echo "[ERROR] key wiring"; exit 1; }
	@$(COMPOSE) config -q && echo "[OK] docker-compose.yml is valid"
	@echo "Stage 2 checks: GREEN"

image: ## Stage 2: build the container locally
	docker build -t zero2ai-llm-api:ch16-local $(APP)

# ---------------------------------------------------------------- Stage 3
build: ## Stage 3: build for linux/amd64 and push to ECR (repository llm-api)
	bash $(CLOUDSH) build

ship: ## Stage 3: the gateway inside the cluster (PROVIDER=fake is free; others need put-llm-secret.sh first)
	bash $(CLOUDSH) ship $(PROVIDER)

test: ## Stage 3/4: ask it through a tunnel, show its numbers
	bash $(CLOUDSH) test

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4: 2+ copies, zone spread, NetworkPolicy, alerts (same provider as ship)
	bash $(CLOUDSH) harden

# ---------------------------------------------------------------- Clean up
down: ## Remove the gateway from the cluster
	bash $(CLOUDSH) down
