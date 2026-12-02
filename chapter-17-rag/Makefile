# Chapter 17: the Library (RAG: answers from the bank's own policies)
#   make index / search Q=... / eval                              Stage 1  free, no Docker needed
#   make local [PROVIDER=...] / ask Q=... / local-down            Stage 1  free with the practice provider
#   make check                                                    Stage 2  free
#   make build / ship / test                                      Stage 3  needs the Chapter 10 platform (costs money)
#   make harden                                                   Stage 4  same platform
#   make down                                                     Always finish with this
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
IMGSET   := --set image.repository=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/rag-api --set image.tag=check
PROVIDER ?= fake
Q        ?= How fast must we file a SAR?
ENV      ?= dev
export ENV

.PHONY: help tools venv index search eval local ask local-down check image build ship test harden down

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools each stage needs
	@for t in python3 docker curl; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@for t in promtool helm kubeconform kubectl aws; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t"; fi; done

venv:
	@test -x $(PY)/python || python3 -m venv $(VENV)
	@$(PY)/pip install -q -r $(APP)/requirements-dev.txt

# ---------------------------------------------------------------- Stage 1
index: venv ## Stage 1: cut the books into passages and build the search index (app/index/)
	cd $(APP) && $(PY)/python -m rag.index build corpus index

search: index ## Stage 1: search only, no robot (Q="...")
	cd $(APP) && $(PY)/python -m rag.index search index "$(Q)"

eval: index ## Stage 1: the library exam (does search find the right policy? refuse the rest?)
	cd $(APP) && $(PY)/python -m rag.evaluate index eval/golden.yaml

local: ## Stage 1: library + Chapter 16's gateway in Docker (PROVIDER=fake is free)
	@if [ "$(PROVIDER)" != fake ]; then var=$$(echo $(PROVIDER) | tr a-z A-Z)_API_KEY; \
	  [ -n "$${!var}" ] || { echo "Set $$var in this terminal first (export $$var=...). Never put it in a file."; exit 1; }; fi
	LLM_PROVIDER=$(PROVIDER) $(COMPOSE) up -d --build --wait
	curl -fsS http://localhost:8017/ready && echo

ask: ## Stage 1: ask the library (Q="...")
	@curl -fsS -X POST http://localhost:8017/ask -H 'Content-Type: application/json' \
	  -d "$$(python3 -c 'import json,sys; print(json.dumps({"question": sys.argv[1]}))' "$(Q)")" | python3 -m json.tool

local-down: ## Stage 1: stop it
	$(COMPOSE) down

# ---------------------------------------------------------------- Stage 2
check: index ## Stage 2: tests, the library exam, audit, alert-rule tests, chart renders
	cd $(APP) && $(PY)/ruff check . && $(PY)/ruff format --check . && $(PY)/pytest && $(PY)/pip-audit -r requirements.txt
	cd $(APP) && $(PY)/python -m rag.evaluate index eval/golden.yaml
	$(PY)/python -c "import yaml,sys; d=yaml.safe_load(open(sys.argv[1])); print(yaml.safe_dump({'groups': d['prometheusRule']['groups']}, sort_keys=False), end='')" \
	  $(S4)/values.yaml > $(S4)/tests/rag-rules.plain.yaml
	promtool check rules $(S4)/tests/rag-rules.plain.yaml
	cd $(S4)/tests && promtool test rules rag-rules.test.yaml
	@for vals in "-f $(S2)/values.yaml" "-f $(S2)/values.yaml -f $(S3)/values.yaml" \
	             "-f $(S2)/values.yaml -f $(S3)/values.yaml -f $(S4)/values.yaml"; do \
	  out=$$(helm template rag-api $(CHART) -n zero2ai $$vals $(IMGSET)) || exit 1; \
	  if command -v kubeconform >/dev/null; then echo "$$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version $(K8SVER) || exit 1; fi; \
	  ! echo "$$out" | grep -q 'kind: Ingress' || { echo "[ERROR] the library must not get a public entrance"; exit 1; }; \
	  ! echo "$$out" | grep -q '_API_KEY' || { echo "[ERROR] the library must never see an LLM key"; exit 1; }; \
	  echo "[OK] rag-api renders with: $$(echo $$vals | grep -o 'stage-[^ ]*' | tr '\n' ' ')"; \
	done
	@$(COMPOSE) config -q && echo "[OK] docker-compose.yml is valid"
	@echo "Stage 2 checks: GREEN"

image: ## Stage 2: build the container locally (the index is built inside it)
	docker build -t zero2ai-rag-api:ch17-local $(APP)

# ---------------------------------------------------------------- Stage 3
build: ## Stage 3: build for linux/amd64 and push to ECR (repository rag-api)
	bash $(CLOUDSH) build

ship: ## Stage 3: the library inside the cluster (deploys Chapter 16's gateway if needed)
	bash $(CLOUDSH) ship

test: ## Stage 3/4: one answerable and one out-of-scope question, through a tunnel
	bash $(CLOUDSH) test

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4: 2+ copies, zone spread, NetworkPolicy, alerts
	bash $(CLOUDSH) harden

# ---------------------------------------------------------------- Clean up
down: ## Remove the library from the cluster
	bash $(CLOUDSH) down
