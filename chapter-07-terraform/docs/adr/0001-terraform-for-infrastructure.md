# ADR 0001: Describe infrastructure in Terraform files

**Status:** Accepted · **Chapter:** 07

## Context
We need to create servers in AWS, Azure and Google Cloud, again and again, and delete them
cleanly so beginners never get a surprise bill.

## Options
- **A. Click in each cloud's console.** Fast the first time. Impossible to repeat exactly, review,
  or clean up reliably.
- **B. Each cloud's own tool** (CloudFormation, Bicep, Deployment Manager). Good, but three
  languages to learn.
- **C. Terraform (or OpenTofu, its open-source twin).** One language for all three clouds and
  Docker. Plan before apply. One command to destroy.

## Decision
C. Terraform `>= 1.10` (OpenTofu `>= 1.10` works with the same files: `make check TF=tofu`).

## Consequences
- Every change is a file in Git that someone can review (Chapter 09 reviews it automatically).
- State must be stored and locked somewhere safe (ADR 0002).
- Learners install one more tool.
