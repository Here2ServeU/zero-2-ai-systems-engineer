# Chapter 07: the Blueprint office (Terraform)
# Run `make help` to see every command. Each one prints the real commands it
# runs, so you learn them as you go.
#
#   make local                  Stage 1  free
#   make check                  Stage 2  free
#   make state                  Stage 3  once per AWS account (tiny cost*)
#   make ship CLOUD=aws         Stage 3  costs money while it runs
#   make harden                 Stage 4  costs money while it runs
#   make down CLOUD=aws ENV=dev Always finish with this

SHELL  := /bin/bash
TF     ?= terraform
CLOUD  ?= aws
ENV    ?= dev
REGION ?= us-east-1

ROOT      := $(abspath .)
STAGE1    := $(ROOT)/stage-1-local
MODULE    := $(ROOT)/stage-2-cloud-ready/modules/app-server
GUARDS    := $(ROOT)/stage-4-harden/modules/guardrails
SHIP      := $(ROOT)/stage-3-ship/$(CLOUD)
BOOTSTRAP := $(ROOT)/stage-3-ship/aws/bootstrap-state
TFLINT_CFG:= $(ROOT)/stage-2-cloud-ready/.tflint.hcl
STACKS    := $(STAGE1) $(MODULE) $(GUARDS) $(ROOT)/stage-3-ship/aws $(BOOTSTRAP) $(ROOT)/stage-3-ship/azure $(ROOT)/stage-3-ship/gcp

# Your public IP as a /32, so only you can reach the API.
MY_IP = $(shell curl -fsS --max-time 5 https://checkip.amazonaws.com 2>/dev/null | tr -d '[:space:]')
ALLOW = -var='allowed_http_cidrs=["$(MY_IP)/32"]'

ifeq ($(ENV),prod)
  VARFILE := $(ROOT)/stage-4-harden/prod.tfvars
else
  VARFILE := $(SHIP)/dev.tfvars
endif

.PHONY: help tools local local-down check fmt rehearse rehearse-down backend state ship smoke harden down down-state

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-16s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools this chapter needs
	@for t in $(TF) docker curl; do \
	  if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t (see README, Stage 1)"; fi; done
	@for t in aws tflint checkov az gcloud; do \
	  if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  later   $$t (needed in a later stage)"; fi; done

# ---------------------------------------------------------------- Stage 1
local: ## Stage 1: build and run the fraud API with Terraform + Docker (free)
	cd $(STAGE1) && $(TF) init -input=false
	cd $(STAGE1) && $(TF) apply
	WAIT_SECONDS=60 bash $(ROOT)/tests/smoke.sh http://localhost:5000

local-down: ## Stage 1: stop and delete the local container
	cd $(STAGE1) && $(TF) destroy

# ---------------------------------------------------------------- Stage 2
fmt: ## Fix formatting in every Terraform file
	$(TF) fmt -recursive $(ROOT)

check: ## Stage 2: format, validate, lint, unit-test, security-scan (free)
	$(TF) fmt -recursive -check -diff $(ROOT)
	@for s in $(STACKS); do \
	  echo "== validate $${s#$(ROOT)/}"; \
	  (cd $$s && $(TF) init -backend=false -input=false >/dev/null && $(TF) validate) || exit 1; \
	done
	cd $(MODULE) && $(TF) test
	@if command -v tflint >/dev/null; then \
	  tflint --init --config $(TFLINT_CFG) >/dev/null; \
	  for s in $(STACKS); do (cd $$s && tflint --config $(TFLINT_CFG)) || exit 1; done; \
	  echo "tflint: clean"; else echo "tflint not installed: skipped (pip/brew install, see README)"; fi
	@if command -v checkov >/dev/null; then checkov -d $(ROOT) --framework terraform --quiet --compact --skip-download; \
	  else echo "checkov not installed: skipped (pip install checkov)"; fi
	@echo "Stage 2 checks: GREEN"

rehearse: ## Stage 2 (optional): apply the AWS stack to LocalStack, a fake AWS in Docker
	docker run -d --rm --name zero2ai-localstack -p 4566:4566 localstack/localstack:3.8
	@echo "Waiting for LocalStack..."; until curl -fs localhost:4566/_localstack/health >/dev/null; do sleep 2; done
	cp $(ROOT)/stage-2-cloud-ready/localstack/backend_override.tf.example $(ROOT)/stage-3-ship/aws/backend_override.tf
	cd $(ROOT)/stage-3-ship/aws && tflocal init -reconfigure -input=false && \
	  tflocal apply -var-file=dev.tfvars -var='allowed_http_cidrs=["203.0.113.10/32"]'

rehearse-down: ## Stage 2 (optional): remove the LocalStack rehearsal
	-cd $(ROOT)/stage-3-ship/aws && tflocal destroy -auto-approve -var-file=dev.tfvars -var='allowed_http_cidrs=["203.0.113.10/32"]'
	-docker rm -f zero2ai-localstack
	rm -f $(ROOT)/stage-3-ship/aws/backend_override.tf $(ROOT)/stage-3-ship/aws/localstack.tfstate*
	rm -rf $(ROOT)/stage-3-ship/aws/.terraform

# ---------------------------------------------------------------- Stage 3
backend: ## Write backend.hcl: tells Terraform where this ENV's state lives in S3
	@BUCKET=$$(cd $(BOOTSTRAP) && $(TF) output -raw state_bucket 2>/dev/null) || { echo "Run 'make state' first."; exit 1; }; \
	printf 'bucket       = "%s"\nkey          = "ch07/%s/terraform.tfstate"\nregion       = "%s"\nuse_lockfile = true\nencrypt      = true\n' \
	  "$$BUCKET" "$(ENV)" "$(REGION)" > $(ROOT)/stage-3-ship/aws/backend.hcl; \
	echo "backend.hcl -> s3://$$BUCKET/ch07/$(ENV)/terraform.tfstate"

state: ## Stage 3 (AWS, once): create the S3 bucket that stores Terraform state
	cd $(BOOTSTRAP) && $(TF) init -input=false && $(TF) apply -var='aws_region=$(REGION)'

ship: ## Stage 3: build the server in the cloud (CLOUD=aws|azure|gcp, ENV=dev|prod)
	@test -n "$(MY_IP)" || (echo "Could not look up your IP. Check your internet connection." && exit 1)
ifeq ($(CLOUD),aws)
	$(MAKE) --no-print-directory backend ENV=$(ENV)
	cd $(SHIP) && $(TF) init -reconfigure -input=false -backend-config=backend.hcl
	cd $(SHIP) && $(TF) apply -var-file=$(VARFILE) -var='aws_region=$(REGION)' $(ALLOW)
else ifeq ($(CLOUD),azure)
	cd $(SHIP) && $(TF) init -input=false
	cd $(SHIP) && ARM_SUBSCRIPTION_ID=$$(az account show --query id -o tsv) \
	  $(TF) apply -var='environment=$(ENV)' $(ALLOW)
else ifeq ($(CLOUD),gcp)
	cd $(SHIP) && $(TF) init -input=false
	cd $(SHIP) && $(TF) apply -var="project_id=$$(gcloud config get-value project 2>/dev/null)" \
	  -var='environment=$(ENV)' $(ALLOW)
else
	@echo "CLOUD must be aws, azure or gcp"; exit 1
endif
	$(MAKE) smoke CLOUD=$(CLOUD)

smoke: ## Check the cloud API answers (waits up to 6 minutes* for first boot)
	WAIT_SECONDS=360 bash $(ROOT)/tests/smoke.sh "$$(cd $(SHIP) && $(TF) output -raw api_url)"

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4: build prod with production settings (AWS)
	@test -n "$$TF_VAR_alert_email" || echo "Tip: export TF_VAR_alert_email=you@example.com to get alarm emails."
	$(MAKE) ship CLOUD=aws ENV=prod
	@echo "Now run the Stage 4 checks in the README (budget, alarms, SSM shell)."

# ---------------------------------------------------------------- Clean up
down: ## Delete everything Stage 3/4 built (CLOUD=..., ENV=...)
ifeq ($(CLOUD),aws)
	$(MAKE) --no-print-directory backend ENV=$(ENV)
	cd $(SHIP) && $(TF) init -reconfigure -input=false -backend-config=backend.hcl >/dev/null
ifeq ($(ENV),prod)
	@echo "prod has termination protection; switching it off first."
	cd $(SHIP) && $(TF) apply -auto-approve -var-file=$(VARFILE) -var='aws_region=$(REGION)' -var='termination_protection=false' $(ALLOW)
endif
	cd $(SHIP) && $(TF) destroy -var-file=$(VARFILE) -var='aws_region=$(REGION)' $(ALLOW)
else ifeq ($(CLOUD),azure)
	cd $(SHIP) && ARM_SUBSCRIPTION_ID=$$(az account show --query id -o tsv) \
	  $(TF) destroy -var='environment=$(ENV)' $(ALLOW)
else
	cd $(SHIP) && $(TF) destroy -var="project_id=$$(gcloud config get-value project 2>/dev/null)" \
	  -var='environment=$(ENV)' $(ALLOW)
endif

down-state: ## Delete the state bucket (only after every chapter that uses it is destroyed)
	cd $(BOOTSTRAP) && $(TF) destroy -var='aws_region=$(REGION)'
