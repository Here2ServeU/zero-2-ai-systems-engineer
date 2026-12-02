# ADR 0002: Store Terraform state in S3 with native lock files

**Status:** Accepted · **Chapter:** 07 (used by 08 and 09)

## Context
Terraform's state file is its memory of what it built. On a laptop it can be lost, and two runs
at once can corrupt it. It can also contain sensitive values.

## Options
- **A. Local file.** Fine for Stage 1. Lost with the laptop; no sharing; no locking with CI.
- **B. S3 bucket + DynamoDB lock table.** The classic pattern. Two resources to manage.
- **C. S3 bucket with `use_lockfile = true`** (Terraform 1.10+). Locking with a small `.tflock`
  object next to the state. One resource.

## Decision
C. One bucket per account and region (`zero2ai-tfstate-<account>-<region>`), versioned,
encrypted, public access blocked, TLS-only policy, old versions expire after 90 days. One key per
chapter and environment: `ch07/dev/terraform.tfstate`.

## Consequences
- Requires Terraform/OpenTofu 1.10 or newer.
- `force_destroy = true` on the bucket so a course account can be fully cleaned up. A team's real
  state bucket must never have this.
- Azure and Google Cloud alternatives keep local state in this chapter; their remote backends
  (Storage Account, GCS bucket) are shown in the README swap table.
