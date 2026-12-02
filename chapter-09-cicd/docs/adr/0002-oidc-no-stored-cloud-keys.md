# ADR 0002: The robot gets cloud access through OIDC, never stored keys

**Status:** Accepted · **Chapter:** 09

## Context
To push images and run Terraform, the robot needs cloud credentials. Storing an access key as a
GitHub secret means a long-lived key that anyone with workflow-edit access can exfiltrate.

## Decision
GitHub issues a signed OIDC token for each job. AWS (IAM OIDC provider), Azure (federated
credential), and Google Cloud (Workload Identity Federation) exchange it for credentials that
expire within an hour. Each role trusts **one repository in one situation**, matched on the
token's `sub` claim:

| Role | Trusted `sub` | Can do |
|---|---|---|
| `zero2ai-ch09-gha-release` | `repo:<you>/<repo>:environment:aws-release` | Push to one ECR repository |
| `zero2ai-ch09-gha-plan` | `...:pull_request` and `...:ref:refs/heads/main` | Read-only + Chapter 08 state lock |
| `zero2ai-ch09-gha-apply` | `...:environment:aws-dev` | Chapter 08 resources; IAM only on `zero2ai-ch08-*` |

## Consequences
- Pull requests (including from forks) can only ever plan, never push or apply.
- The plan role uses `ReadOnlyAccess`, which can read most configuration in the account; acceptable
  for a personal course account, narrowed further in a company.
- The apply role uses `PowerUserAccess` + fenced IAM. A company would scope it to the services the
  stack uses and add a permissions boundary.
- Unit tests in `stage-3-ship/aws/tests/` fail if any trust policy widens.
