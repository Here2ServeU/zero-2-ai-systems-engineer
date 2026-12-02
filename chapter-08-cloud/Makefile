# Chapter 08: the Neighborhood and the Front Door (VPC + load balancer)
#   make local / chaos-local / local-down     Stage 1  free
#   make check                                Stage 2  free
#   make ship CLOUD=aws                       Stage 3  costs money while it runs
#   make chaos                                Stage 3/4: kill a server, watch nobody notice
#   make harden                               Stage 4  costs money while it runs
#   make down CLOUD=aws ENV=dev               Always finish with this

SHELL  := /bin/bash
TF     ?= terraform
CLOUD  ?= aws
ENV    ?= dev
REGION ?= us-east-1

ROOT       := $(abspath .)
CH07       := $(abspath ../chapter-07-terraform)
BOOTSTRAP  := $(CH07)/stage-3-ship/aws/bootstrap-state
SMOKE      := $(CH07)/tests/smoke.sh
STAGE1     := $(ROOT)/stage-1-local
MODULES    := $(ROOT)/stage-2-cloud-ready/modules
SHIP       := $(ROOT)/stage-3-ship/$(CLOUD)
TFLINT_CFG := $(ROOT)/stage-2-cloud-ready/.tflint.hcl
STACKS     := $(MODULES)/network $(MODULES)/web-tier $(ROOT)/stage-4-harden/modules/alarms \
              $(ROOT)/stage-3-ship/aws $(ROOT)/stage-3-ship/azure $(ROOT)/stage-3-ship/gcp

MY_IP = $(shell curl -fsS --max-time 5 https://checkip.amazonaws.com 2>/dev/null | tr -d '[:space:]')
ALLOW = -var='allowed_http_cidrs=["$(MY_IP)/32"]'

ifeq ($(ENV),prod)
  VARFILE := $(ROOT)/stage-4-harden/prod.tfvars
else
  VARFILE := $(ROOT)/stage-3-ship/aws/dev.tfvars
endif

.PHONY: help tools local chaos-local local-down fmt check backend ship smoke load chaos harden down

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-14s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools this chapter needs
	@for t in $(TF) docker curl; do \
	  if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@if docker compose version >/dev/null 2>&1; then echo "  ok      docker compose"; else echo "  MISSING docker compose"; fi
	@for t in aws tflint checkov az gcloud; do \
	  if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t"; fi; done

# ---------------------------------------------------------------- Stage 1
local: ## Stage 1: front door + 3 tellers on your laptop (free)
	cd $(STAGE1) && docker compose up -d --build
	WAIT_SECONDS=90 bash $(SMOKE) http://localhost:8080
	@echo "Which teller answered? Run this a few times:"
	@echo "  curl -si localhost:8080/health | grep X-Teller"

chaos-local: ## Stage 1: kill a teller while visitors keep coming
	bash $(ROOT)/tests/chaos-local.sh

local-down: ## Stage 1: stop everything
	cd $(STAGE1) && docker compose down

# ---------------------------------------------------------------- Stage 2
fmt: ## Fix Terraform formatting
	$(TF) fmt -recursive $(ROOT)

check: ## Stage 2: format, validate, unit-test, lint, scan (free)
	$(TF) fmt -recursive -check -diff $(ROOT)
	@for s in $(STACKS); do \
	  echo "== validate $${s#$(ROOT)/}"; \
	  (cd $$s && $(TF) init -backend=false -input=false >/dev/null && $(TF) validate) || exit 1; \
	done
	cd $(MODULES)/network && $(TF) test
	cd $(MODULES)/web-tier && $(TF) test
	@if command -v docker >/dev/null; then (cd $(STAGE1) && docker compose config -q) && echo "docker-compose.yml: valid"; fi
	@if command -v tflint >/dev/null; then \
	  tflint --init --config $(TFLINT_CFG) >/dev/null; \
	  for s in $(STACKS); do (cd $$s && tflint --config $(TFLINT_CFG)) || exit 1; done; echo "tflint: clean"; \
	  else echo "tflint not installed: skipped"; fi
	@if command -v checkov >/dev/null; then checkov -d $(ROOT) --framework terraform --quiet --compact --skip-download; \
	  else echo "checkov not installed: skipped (pip install checkov)"; fi
	@echo "Stage 2 checks: GREEN"

# ---------------------------------------------------------------- Stage 3
backend: ## Write backend.hcl for ENV (uses Chapter 07's state bucket)
	@BUCKET=$$(cd $(BOOTSTRAP) && $(TF) output -raw state_bucket 2>/dev/null) || { echo "No state bucket. Run 'make state' in chapter-07-terraform first."; exit 1; }; \
	printf 'bucket       = "%s"\nkey          = "ch08/%s/terraform.tfstate"\nregion       = "%s"\nuse_lockfile = true\nencrypt      = true\n' \
	  "$$BUCKET" "$(ENV)" "$(REGION)" > $(ROOT)/stage-3-ship/aws/backend.hcl; \
	echo "backend.hcl -> s3://$$BUCKET/ch08/$(ENV)/terraform.tfstate"

ship: ## Stage 3: network + load balancer + servers (CLOUD=aws|azure|gcp, ENV=dev|prod)
	@test -n "$(MY_IP)" || (echo "Could not look up your IP." && exit 1)
ifeq ($(CLOUD),aws)
	$(MAKE) --no-print-directory backend ENV=$(ENV)
	cd $(SHIP) && $(TF) init -reconfigure -input=false -backend-config=backend.hcl
	cd $(SHIP) && $(TF) apply -var-file=$(VARFILE) -var='aws_region=$(REGION)' $(ALLOW)
else ifeq ($(CLOUD),azure)
	cd $(SHIP) && $(TF) init -input=false
	cd $(SHIP) && ARM_SUBSCRIPTION_ID=$$(az account show --query id -o tsv) $(TF) apply -var='environment=$(ENV)' $(ALLOW)
else ifeq ($(CLOUD),gcp)
	cd $(SHIP) && $(TF) init -input=false
	cd $(SHIP) && $(TF) apply -var="project_id=$$(gcloud config get-value project 2>/dev/null)" -var='environment=$(ENV)' $(ALLOW)
else
	@echo "CLOUD must be aws, azure or gcp"; exit 1
endif
	$(MAKE) --no-print-directory smoke CLOUD=$(CLOUD)

smoke: ## Check the front door answers (waits up to 10 minutes* for first boot)
	WAIT_SECONDS=600 bash $(SMOKE) "$$(cd $(SHIP) && $(TF) output -raw api_url)"

load: ## Send steady traffic for 60s and count failures
	bash $(ROOT)/tests/load-loop.sh "$$(cd $(SHIP) && $(TF) output -raw api_url)" 60

chaos: ## Stage 3/4 (AWS): terminate one server during steady traffic
	@ASG=$$(cd $(SHIP) && $(TF) output -raw asg_name); \
	VICTIM=$$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names $$ASG \
	  --query 'AutoScalingGroups[0].Instances[?HealthStatus==`Healthy`].InstanceId | [0]' --output text --region $(REGION)); \
	URL=$$(cd $(SHIP) && $(TF) output -raw api_url); \
	bash $(ROOT)/tests/load-loop.sh "$$URL" 120 & LOOP=$$!; \
	sleep 10; echo ">>> terminating $$VICTIM"; \
	aws ec2 terminate-instances --instance-ids $$VICTIM --region $(REGION) >/dev/null; \
	wait $$LOOP; \
	echo ">>> The Auto Scaling group is starting a replacement. Watch it:"; \
	echo "    aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names $$ASG --query 'AutoScalingGroups[0].Instances[].[InstanceId,LifecycleState,HealthStatus]' --output table"

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4: prod settings (3 AZs, private servers, autoscaling, alarms)
	@test -n "$$TF_VAR_alert_email" || echo "Tip: export TF_VAR_alert_email=you@example.com to get alarm emails."
	$(MAKE) --no-print-directory ship CLOUD=aws ENV=prod

# ---------------------------------------------------------------- Clean up
down: ## Delete everything Stage 3/4 built (CLOUD=..., ENV=...)
ifeq ($(CLOUD),aws)
	$(MAKE) --no-print-directory backend ENV=$(ENV)
	cd $(SHIP) && $(TF) init -reconfigure -input=false -backend-config=backend.hcl >/dev/null
ifeq ($(ENV),prod)
	@echo "prod has deletion protection on the load balancer; switching it off first."
	cd $(SHIP) && $(TF) apply -auto-approve -var-file=$(VARFILE) -var='aws_region=$(REGION)' -var='deletion_protection=false' $(ALLOW)
endif
	cd $(SHIP) && $(TF) destroy -var-file=$(VARFILE) -var='aws_region=$(REGION)' $(ALLOW)
else ifeq ($(CLOUD),azure)
	cd $(SHIP) && ARM_SUBSCRIPTION_ID=$$(az account show --query id -o tsv) $(TF) destroy -var='environment=$(ENV)' $(ALLOW)
else
	cd $(SHIP) && $(TF) destroy -var="project_id=$$(gcloud config get-value project 2>/dev/null)" -var='environment=$(ENV)' $(ALLOW)
endif
