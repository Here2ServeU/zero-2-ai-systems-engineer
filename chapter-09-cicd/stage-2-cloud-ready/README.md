# Stage 2: where the robot's instructions live

GitHub only reads workflow files from **`.github/workflows/` at the top of the repository**, so
this chapter's workflows live there, all starting with `ch09-`. This folder holds the shared lint
settings.

| File | Stage | What it does | When it runs |
|---|---|---|---|
| [`ch09-ci.yml`](../../.github/workflows/ch09-ci.yml) | 2 | Lint, test, audit Python; validate, test, lint, scan Terraform (Ch 07–09); secret scan; lint workflows; build, scan, SBOM and smoke-test the image | Every pull request; pushes to main |
| [`ch09-release-aws.yml`](../../.github/workflows/ch09-release-aws.yml) | 3 + 4 | Push to ECR via OIDC, scan, sign (cosign), attach SBOM and provenance | Push to main under `chapter-09-cicd/app/` (after Stage 3 setup) |
| [`ch09-release-azure.yml`](../../.github/workflows/ch09-release-azure.yml) | 3 | Push to Azure Container Registry via OIDC | Same, when `AZURE_*` variables exist |
| [`ch09-release-gcp.yml`](../../.github/workflows/ch09-release-gcp.yml) | 3 | Push to Artifact Registry via Workload Identity Federation | Same, when `GCP_*` variables exist |
| [`ch09-infra.yml`](../../.github/workflows/ch09-infra.yml) | 3 | `terraform plan` for Chapter 08 on PRs; `apply` by hand with approval | PRs touching Chapter 08 Terraform; manual |
| [`ch09-codeql.yml`](../../.github/workflows/ch09-codeql.yml) | 4 | Code scanning for security bugs | PRs, main, weekly |
| [`dependabot.yml`](../../.github/dependabot.yml) | 4 | Weekly update pull requests | Weekly |

## The rules every workflow follows

1. **`permissions: contents: read` at the top.** A job that needs more asks for it by name
   (`id-token: write` for OIDC, `security-events: write` for CodeQL).
2. **Every action pinned to a full commit SHA**, with the version in a comment. Dependabot
   proposes upgrades.
3. **`persist-credentials: false`** on checkout, so later steps can't reuse the Git token.
4. **No secrets.** Cloud access comes from OIDC; the repository holds only *variables*
   (role ARNs, names), which are safe to show.
5. **Release workflows are off until configured** (`if: vars.X != ''`), so a fork or a fresh
   clone never fails on a missing cloud.
6. **`timeout-minutes` on every job**, so a stuck job can't burn minutes all day.
