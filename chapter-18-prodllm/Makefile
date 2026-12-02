# Chapter 18: the Open-for-Business Sign (capstone: the assistant's public front door)
#   make local [PROVIDER=...] / demo / load / chaos / local-down     Stage 1  free with the practice provider
#   make check                                                       Stage 2  free
#   make build / keys / ship / test                                  Stage 3  needs the Chapter 10 platform (costs money)
#   make redis / harden / load-cloud / release NAME=v2 [BROKEN=bad]  Stage 4  same platform + a small Valkey
#   make down / down-redis                                           Always finish with these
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
TF_DIR   := $(S4)/terraform
CHART    := $(abspath ../chapter-10-kubernetes/helm/zero2ai-app)
CLOUDSH  := $(S3)/cloud.sh
COMPOSE  := docker compose -f $(S1)/docker-compose.yml
VENV     := $(ROOT)/.venv
PY       := $(VENV)/bin
TF       ?= terraform
K8SVER   := 1.32.0
IMGSET   := --set image.repository=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/prod-llm --set image.tag=check
PROVIDER ?= fake
ENV      ?= dev
export ENV TF

.PHONY: help tools local demo load chaos local-down venv dashboard check build keys ship test redis harden \
        load-cloud release down down-redis

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools each stage needs
	@for t in docker python3 curl; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@for t in promtool helm kubeconform kubectl aws $(TF) tflint checkov; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t"; fi; done

# ---------------------------------------------------------------- Stage 1
$(S1)/.env:
	@cd $(APP) && umask 077 && table=$$(python3 -m frontdoor.keys $(S1)/keys.txt alice:20000 bob:600 carol:20000 loadtest:1000000:6000) \
	  && printf "API_KEYS_JSON='%s'\n" "$$table" > $(S1)/.env
	@echo "Wrote $(S1)/.env (key HASHES for the front door) and $(S1)/keys.txt (your test keys). Git ignores both."

local: $(S1)/.env ## Stage 1: front door + library + desk + Valkey (PROVIDER=fake is free)
	@if [ "$(PROVIDER)" != fake ]; then var=$$(echo $(PROVIDER) | tr a-z A-Z)_API_KEY; \
	  [ -n "$${!var}" ] || { echo "Set $$var in this terminal first (export $$var=...). Never put it in a file."; exit 1; }; fi
	LLM_PROVIDER=$(PROVIDER) $(COMPOSE) up -d --build --wait
	curl -fsS http://localhost:8018/ready && echo

demo: ## Stage 1: walk through every guardrail (keys, cache, redaction, injection, refusal, budget, rate limit)
	cd $(APP) && python3 -m frontdoor.demo http://localhost:8018 $(S1)/keys.txt

load: ## Stage 1: 400 questions, 16 at a time, with the loadtest key
	cd $(APP) && python3 -m frontdoor.loadtest http://localhost:8018 "$$(awk '$$1=="loadtest"{print $$2}' $(S1)/keys.txt)" 400 16

chaos: ## Stage 1 drill: stop Valkey; the door must refuse (fail closed), then recover
	$(COMPOSE) stop valkey
	@sleep 2; curl -s -o /dev/null -w "with Valkey down: HTTP %{http_code} (503 = closed safely)\n" -X POST http://localhost:8018/v1/assist \
	  -H "Authorization: Bearer $$(awk '$$1=="alice"{print $$2}' $(S1)/keys.txt)" -H 'Content-Type: application/json' -d '{"question":"What is KYC?"}'
	$(COMPOSE) start valkey
	@sleep 3; curl -fsS http://localhost:8018/ready && echo "  <- back"

local-down: ## Stage 1: stop everything
	$(COMPOSE) down

# ---------------------------------------------------------------- Stage 2
venv:
	@test -x $(PY)/python || python3 -m venv $(VENV)
	@$(PY)/pip install -q -r $(APP)/requirements-dev.txt

dashboard: ## Regenerate stage-4-harden/dashboard.json (uses Chapter 15's builder)
	python3 $(S4)/dashboard.py > $(S4)/dashboard.json

check: venv ## Stage 2: tests, audit, alert-rule tests, dashboard, Terraform tests, renders
	cd $(APP) && $(PY)/ruff check . && $(PY)/ruff format --check . && $(PY)/pytest && $(PY)/pip-audit -r requirements.txt
	python3 $(S4)/dashboard.py | diff -q - $(S4)/dashboard.json || { echo "dashboard.json is out of date: make dashboard"; exit 1; }
	python3 $(S4)/dashboard.py --promql-check $(S4)/tests/dashboard-queries.plain.yaml && promtool check rules $(S4)/tests/dashboard-queries.plain.yaml
	$(PY)/python -c "import yaml,sys; d=yaml.safe_load(open(sys.argv[1])); print(yaml.safe_dump({'groups': d['prometheusRule']['groups']}, sort_keys=False), end='')" \
	  $(S4)/values.yaml > $(S4)/tests/assistant-rules.plain.yaml
	promtool check rules $(S4)/tests/assistant-rules.plain.yaml
	cd $(S4)/tests && promtool test rules assistant-rules.test.yaml
	cd $(TF_DIR) && $(TF) fmt -check -recursive && $(TF) init -backend=false -input=false >/dev/null && $(TF) validate && $(TF) test
	@if command -v tflint >/dev/null; then (cd $(TF_DIR) && tflint --init >/dev/null && tflint) && echo "tflint: clean"; else echo "tflint not installed: skipped"; fi
	@if command -v checkov >/dev/null; then checkov -d $(TF_DIR) --quiet --compact --framework terraform; else echo "checkov not installed: skipped"; fi
	@for vals in "-f $(S2)/values.yaml" "-f $(S2)/values.yaml -f $(S3)/values.yaml" \
	             "-f $(S2)/values.yaml -f $(S3)/values.yaml -f $(S4)/values.yaml --set-file grafanaDashboard.json=$(S4)/dashboard.json"; do \
	  out=$$(helm template prod-llm $(CHART) -n zero2ai $$vals $(IMGSET) --set 'networkPolicy.allowCidrs[0]=10.40.0.0/16') || exit 1; \
	  if command -v kubeconform >/dev/null; then echo "$$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version $(K8SVER) || exit 1; fi; \
	  ! echo "$$out" | grep -q '_API_KEY' || { echo "[ERROR] the front door must never see an LLM key"; exit 1; }; \
	  echo "[OK] prod-llm renders with: $$(echo $$vals | grep -o 'stage-[^ ]*values.yaml' | tr '\n' ' ')"; \
	done
	@if command -v kubeconform >/dev/null; then kubeconform -strict -summary -kubernetes-version $(K8SVER) -ignore-missing-schemas $(S4)/hpa.yaml; fi
	@cd $(S1) && API_KEYS_JSON='{}' docker compose config -q && echo "[OK] docker-compose.yml is valid"
	@echo "Stage 2 checks: GREEN"

# ---------------------------------------------------------------- Stage 3
build: ## Stage 3: build for linux/amd64 and push to ECR (repository prod-llm)
	bash $(CLOUDSH) build

keys: ## Stage 3: make API keys; store only their hashes in Secrets Manager
	bash $(CLOUDSH) keys

ship: ## Stage 3: the front door on the platform ALB :8018 (your IP + a key); deploys Chapters 16-17 if needed
	bash $(CLOUDSH) ship

test: ## Stage 3/4: every guardrail, against the cloud front door
	bash $(CLOUDSH) test

# ---------------------------------------------------------------- Stage 4
redis: ## Stage 4: Valkey on ElastiCache + its secret (~10 minutes)
	bash $(CLOUDSH) redis

harden: ## Stage 4: shared Valkey, Argo Rollout + analysis, HPA, SLO alerts, dashboard
	bash $(CLOUDSH) harden

load-cloud: ## Stage 4: game day: a load test against the cloud front door
	bash $(CLOUDSH) load

release: ## Stage 4: a new version through the canary (NAME=v2, BROKEN=bad to see an automatic abort)
	bash $(CLOUDSH) release $(or $(NAME),v2) $(BROKEN)

# ---------------------------------------------------------------- Clean up
down: ## Close the front door (Chapters 16-17, keys and Valkey remain)
	bash $(CLOUDSH) down

down-redis: ## Destroy Valkey and its secret
	bash $(CLOUDSH) down-redis
