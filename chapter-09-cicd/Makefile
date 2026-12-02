# Chapter 09: the Robot Inspector (CI/CD)
#   make local / check              Stage 1  free: run the robot's checks yourself
#   make tf-check                   Stage 2  free: Terraform for the robot's cloud access
#   make ship                       Stage 3  AWS: OIDC roles + ECR (cents per month*)
#   make release                    Stage 3  ask the robot to build, push, sign
#   make harden / verify IMAGE=...  Stage 4  lock main, verify signatures
#   make down                       Delete the AWS roles and registry

SHELL  := /bin/bash
TF     ?= terraform
REGION ?= us-east-1

ROOT       := $(abspath .)
APP        := $(ROOT)/app
SHIP       := $(ROOT)/stage-3-ship/aws
BOOTSTRAP  := $(abspath ../chapter-07-terraform/stage-3-ship/aws/bootstrap-state)
SMOKE      := $(abspath ../chapter-07-terraform/tests/smoke.sh)
TFLINT_CFG := $(ROOT)/stage-2-cloud-ready/.tflint.hcl
IMAGE_LOCAL:= zero2ai-fraud-api:ch09-local

# owner/name of your GitHub repository, read from your git remote.
GITHUB_REPOSITORY ?= $(shell git config --get remote.origin.url | sed -E 's#^(git@github.com:|https://github.com/)##; s#\.git$$##')

.PHONY: help tools local local-down check tf-check backend ship variables release verify harden down

help: ## List the commands (README.md shows the commands behind each one)
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-12s %s\n", $$1, $$2}'
	@echo ""
	@echo "  First time? Follow 'Do it by hand first' in README.md for each stage, then use these."

tools: ## Check the tools this chapter needs
	@for t in python3 docker git; do if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  MISSING $$t"; fi; done
	@for t in gh $(TF) aws gitleaks actionlint grype act cosign pre-commit; do \
	  if command -v $$t >/dev/null; then echo "  ok      $$t"; else echo "  optional $$t"; fi; done

# ---------------------------------------------------------------- Stage 1
local: ## Stage 1: build the cloud-ready image and run it on port 8000
	docker build -t $(IMAGE_LOCAL) $(APP)
	docker rm -f zero2ai-ch09 >/dev/null 2>&1 || true
	docker run -d --name zero2ai-ch09 -p 8000:8000 -e APP_VERSION=ch09-local $(IMAGE_LOCAL)
	WAIT_SECONDS=60 bash $(SMOKE) http://localhost:8000
	@echo "JSON logs:  docker logs zero2ai-ch09 --tail 3"

local-down: ## Stage 1: stop the local container
	docker rm -f zero2ai-ch09

check: ## Stage 1: run exactly what the robot runs (lint, test, audit, secrets, build)
	bash $(ROOT)/stage-1-local/check.sh

# ---------------------------------------------------------------- Stage 2
tf-check: ## Stage 2: validate, unit-test, lint and scan the OIDC/ECR Terraform
	$(TF) fmt -recursive -check -diff $(ROOT)
	cd $(SHIP) && $(TF) init -backend=false -input=false >/dev/null && $(TF) validate && $(TF) test
	@if command -v tflint >/dev/null; then tflint --init --config $(TFLINT_CFG) >/dev/null && \
	  (cd $(SHIP) && tflint --config $(TFLINT_CFG)) && echo "tflint: clean"; else echo "tflint not installed: skipped"; fi
	@if command -v checkov >/dev/null; then checkov -d $(ROOT) --framework terraform --quiet --compact --skip-download; \
	  else echo "checkov not installed: skipped"; fi
	@echo "Stage 2 checks: GREEN"

# ---------------------------------------------------------------- Stage 3
backend:
	@BUCKET=$$(cd $(BOOTSTRAP) && $(TF) output -raw state_bucket 2>/dev/null) || { echo "No state bucket. Run 'make state' in chapter-07-terraform first."; exit 1; }; \
	printf 'bucket       = "%s"\nkey          = "ch09/terraform.tfstate"\nregion       = "%s"\nuse_lockfile = true\nencrypt      = true\n' \
	  "$$BUCKET" "$(REGION)" > $(SHIP)/backend.hcl

ship: backend ## Stage 3: create the GitHub OIDC trust, three narrow roles, and the ECR repository
	@test -n "$(GITHUB_REPOSITORY)" || { echo "Set GITHUB_REPOSITORY=owner/name"; exit 1; }
	@echo "Only this repository will be trusted: $(GITHUB_REPOSITORY)"
	cd $(SHIP) && $(TF) init -reconfigure -input=false -backend-config=backend.hcl
	cd $(SHIP) && $(TF) apply -var='aws_region=$(REGION)' -var='github_repository=$(GITHUB_REPOSITORY)' \
	  -var="state_bucket=$$(cd $(BOOTSTRAP) && $(TF) output -raw state_bucket)"
	$(MAKE) --no-print-directory variables

variables: ## Stage 3: print (and optionally set) the GitHub repository variables
	@cd $(SHIP) && $(TF) output -json github_variables | python3 -c 'import json,sys; [print(f"{k}={v}") for k,v in json.load(sys.stdin).items()]'
	@echo ""
	@echo "Set them with the GitHub CLI (or by hand in Settings -> Secrets and variables -> Actions -> Variables):"
	@echo "  cd $(SHIP) && $(TF) output -json github_variables | python3 -c 'import json,sys; [print(k, v) for k,v in json.load(sys.stdin).items()]' | while read k v; do gh variable set \$$k --body \"\$$v\"; done"
	@echo "Also set CH08_ALLOWED_HTTP_CIDRS for the Chapter 08 plan job, e.g.:"
	@echo "  gh variable set CH08_ALLOWED_HTTP_CIDRS --body '[\"'$$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')'/32\"]'"

release: ## Stage 3: run the release workflow now and watch it
	gh workflow run ch09-release-aws.yml --ref main
	@sleep 5
	gh run watch "$$(gh run list --workflow ch09-release-aws.yml --limit 1 --json databaseId -q '.[0].databaseId')"

# ---------------------------------------------------------------- Stage 4
harden: ## Stage 4: protect main and the deploy environments (changes repo settings; asks first)
	bash $(ROOT)/stage-4-harden/protect-main.sh

verify: ## Stage 4: verify an image's signature, SBOM and provenance (IMAGE=...)
	@test -n "$(IMAGE)" || { echo "Usage: make verify IMAGE=<account>.dkr.ecr.<region>.amazonaws.com/zero2ai/fraud-api:sha-..."; exit 1; }
	bash $(ROOT)/stage-4-harden/verify-image.sh "$(IMAGE)" "$(GITHUB_REPOSITORY)"

# ---------------------------------------------------------------- Clean up
down: backend ## Delete the roles, the OIDC provider and the ECR repository (and its images)
	cd $(SHIP) && $(TF) init -reconfigure -input=false -backend-config=backend.hcl >/dev/null
	cd $(SHIP) && $(TF) destroy -var='aws_region=$(REGION)' -var='github_repository=$(GITHUB_REPOSITORY)' \
	  -var="state_bucket=$$(cd $(BOOTSTRAP) && $(TF) output -raw state_bucket)"
	@echo "Now delete the AWS_* / ECR_REPOSITORY / TF_STATE_BUCKET variables in GitHub, or the workflows will try to use roles that no longer exist."
