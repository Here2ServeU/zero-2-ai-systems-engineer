# Chapter 13: the Weather Station (drift detection + retraining)
#   make local / first / calm / storm / strict / status / ui / local-down   Stage 1  free
#   make check                                                            Stage 2  free
#   make build / ship / run / status-cloud                                Stage 3  needs the Chapter 10 platform (costs money)
#   make db / harden / approve VERSION=n / rollback                       Stage 4  same platform + a small RDS database
#   make down / down-db                                                   Always finish with these (then Chapter 10's platform-down)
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
DB_TF   := $(S4)/terraform
CHART   := $(abspath ../chapter-10-kubernetes/helm/zero2ai-app)
CLOUDSH := $(S3)/cloud.sh
VENV    := $(ROOT)/.venv
PY      := $(VENV)/bin
TF      ?= terraform
K8SVER  := 1.32.0
COMPOSE := docker compose -f $(S1)/docker-compose.yml
JOB     := $(COMPOSE) run --rm --quiet-pull
IMGSET  := --set image.repository=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai-dev/check --set image.tag=check
ENV     ?= dev
export ENV TF

.PHONY: help tools local first calm storm strict status approve-local rollback-local ui local-down venv check image \
        build ship run status-cloud ui-cloud db harden approve rollback down down-db

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z0-9-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-15s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools each stage needs
	@for t in docker python3 curl; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@for t in helm kubeconform tflint checkov kubectl aws $(TF); do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t"; fi; done

# ---------------------------------------------------------------- Stage 1
$(S1)/.env:
	@umask 077; printf 'PG_PASSWORD=%s\n' "$$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')" > $@
	@echo "Wrote $@ (a random database password; git ignores it)"

local: $(S1)/.env ## Stage 1: PostgreSQL + MLflow on your laptop (UI: http://localhost:5013)
	$(COMPOSE) up -d --build --wait postgres mlflow
	$(COMPOSE) build retrain
	@echo ""
	@echo "  MLflow UI: http://localhost:5013   Next: make first"

first: ## Stage 1: the very first run: train on the old world, make it champion (v1)
	$(JOB) -e CURRENT_DATA=synthetic:baseline retrain | python3 -m json.tool

calm: ## Stage 1: a normal week: data looks like what the champion learned. Expect no_drift
	$(JOB) -e CURRENT_DATA=synthetic:baseline retrain | python3 -m json.tool

storm: ## Stage 1: the world changed (card testing). Expect drift -> retrain -> promoted
	$(JOB) -e CURRENT_DATA=synthetic:shifted retrain | python3 -m json.tool

strict: ## Stage 1: same storm, impossible bar (recall 0.99). Expect rejected, exit 2
	-$(JOB) -e CURRENT_DATA=synthetic:shifted -e MIN_RECALL=0.99 -e FORCE_RETRAIN=true retrain | python3 -m json.tool

status: ## Stage 1: which version is champion / candidate / previous
	@$(JOB) retrain python -m retrain.models status

approve-local: ## Stage 1: promote a candidate by hand (VERSION=n)
	@$(JOB) retrain python -m retrain.models approve $(VERSION)

rollback-local: ## Stage 1: swap champion and previous
	@$(JOB) retrain python -m retrain.models rollback

ui: ## Stage 1: print the MLflow UI address
	@echo "http://localhost:5013  (Experiments > fraud-retraining; Models > FraudDetectionModel)"

local-down: ## Stage 1: stop everything and delete the laptop registry (volumes)
	$(COMPOSE) --profile job down -v

# ---------------------------------------------------------------- Stage 2
venv:
	@test -x $(PY)/python || python3 -m venv $(VENV)
	@$(PY)/pip install -q -r $(APP)/requirements-dev.txt

check: venv ## Stage 2: tests, lint, audit, Terraform tests, chart renders, compose file
	cd $(APP) && $(PY)/ruff check . && $(PY)/ruff format --check . && $(PY)/pytest && $(PY)/pip-audit -r requirements.txt
	cd $(DB_TF) && $(TF) fmt -check -recursive && $(TF) init -backend=false -input=false >/dev/null && $(TF) validate && $(TF) test
	@if command -v tflint >/dev/null; then (cd $(DB_TF) && tflint --init >/dev/null && tflint) && echo "tflint: clean"; else echo "tflint not installed: skipped"; fi
	@if command -v checkov >/dev/null; then checkov -d $(DB_TF) --quiet --compact --framework terraform; else echo "checkov not installed: skipped"; fi
	@for rel in mlflow retrain; do \
	  for vals in "-f $(S2)/$$rel/values.yaml" \
	              "-f $(S2)/$$rel/values.yaml -f $(S3)/$$rel/values.yaml" \
	              "-f $(S2)/$$rel/values.yaml -f $(S3)/$$rel/values.yaml -f $(S4)/$$rel/values.yaml"; do \
	    out=$$(helm template $$rel $(CHART) -n zero2ai $$vals $(IMGSET)) || exit 1; \
	    if command -v kubeconform >/dev/null; then echo "$$out" | kubeconform -strict -summary -ignore-missing-schemas -kubernetes-version $(K8SVER) || exit 1; fi; \
	    echo "[OK] $$rel renders with: $$(echo $$vals | grep -o 'stage-[^ ]*' | tr '\n' ' ')"; \
	  done; \
	done
	@out=$$(helm template mlflow $(CHART) -f $(S2)/mlflow/values.yaml -f $(S3)/mlflow/values.yaml -f $(S4)/mlflow/values.yaml $(IMGSET)); \
	  ! echo "$$out" | grep -q 'sqlite' && echo "$$out" | grep -q 'kind: ExternalSecret' \
	  && echo "[OK] Stage 4 MLflow reads its database from a secret, not SQLite" || { echo "[ERROR] Stage 4 MLflow still uses SQLite"; exit 1; }
	@out=$$(helm template mlflow $(CHART) -f $(S2)/mlflow/values.yaml -f $(S3)/mlflow/values.yaml -f $(S4)/mlflow/values.yaml $(IMGSET)); \
	  ! echo "$$out" | grep -q 'kind: Ingress' && echo "[OK] MLflow has no public entrance" || { echo "[ERROR] MLflow must not get an Ingress"; exit 1; }
	@PG_PASSWORD=check $(COMPOSE) config -q && echo "[OK] docker-compose.yml is valid"
	@echo "Stage 2 checks: GREEN"

image: ## Stage 2: build both images locally
	docker build -t zero2ai-retrain:ch13-local $(APP)
	docker build -t zero2ai-mlflow:ch13-local $(ROOT)/mlflow-server

# ---------------------------------------------------------------- Stage 3
build: ## Stage 3: build both images for linux/amd64 and push to ECR (mlflow, retrain)
	bash $(CLOUDSH) build

ship: ## Stage 3: MLflow (model files in S3, no public entrance) + the weekly retrain CronJob
	bash $(CLOUDSH) ship

run: ## Stage 3/4: run the job now (WORLD=baseline|shifted, default shifted)
	bash $(CLOUDSH) run $(or $(WORLD),shifted)

status-cloud: ## Stage 3/4: champion / candidate / previous in the cloud registry
	bash $(CLOUDSH) status

ui-cloud: ## Stage 3/4: tunnel to the cloud MLflow UI on http://localhost:5013
	bash $(CLOUDSH) ui

# ---------------------------------------------------------------- Stage 4
db: ## Stage 4: PostgreSQL on RDS + its secret in Secrets Manager (~10 minutes)
	bash $(CLOUDSH) db

harden: ## Stage 4: MLflow on RDS (2 copies), human approval for new models, alerts
	bash $(CLOUDSH) harden

approve: ## Stage 4: a human promotes the candidate (VERSION=n)
	bash $(CLOUDSH) approve $(VERSION)

rollback: ## Stage 4: one command back to the previous champion
	bash $(CLOUDSH) rollback

# ---------------------------------------------------------------- Clean up
down: ## Remove MLflow and the retrain job from the cluster
	bash $(CLOUDSH) down

down-db: ## Destroy the RDS database and its secret
	bash $(CLOUDSH) down-db
