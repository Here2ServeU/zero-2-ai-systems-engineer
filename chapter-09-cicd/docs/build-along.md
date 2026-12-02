# Chapter 09 Build-Along Sheet

| Field | What it holds |
|---|---|
| **Tag** | `v0.9.0`: every change is checked, and every release is signed |
| **Block added** | Picture: the **Robot Inspector** · Plain words: a robot that tests every change and ships only what passes · Real terms: **CI/CD (GitHub Actions), OIDC, container registry, signed images** |
| **Where it lives** | At the bank's gate on the [course map](../../COURSE_MAP.md) · `chapter-09-cicd/` and `.github/workflows/ch09-*` |

## You-do checklist
1. `make check` → `Stage 1 checks: GREEN`.
2. `make local` → two PASS lines on port 8000.
3. Open a pull request with a one-line change; watch **ch09 CI** go green.
4. `make ship` → set the printed GitHub variables.
5. `make release` → see the image in ECR.
6. (Stage 4) `make harden`; `make verify IMAGE=...` → three PASS lines.
7. Run Chapter 08 with your image (`image_uri`), then `make down` in both chapters.

## Checkpoints
| Stage | Command | Green result |
|---|---|---|
| 1 | `make check` | `18 passed`, coverage ~99%, `Stage 1 checks: GREEN` |
| 2 | Pull request | All five **ch09 CI** jobs green |
| 3 | `make release` | Run summary shows `Image` and `Digest` |
| 4 | `make verify IMAGE=...` | `Verified: <image>` |

## Stuck? cards
| Error | Fix |
|---|---|
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | Repo name or environment doesn't match the trust policy ([runbook](runbook.md)). |
| Required checks never start on a PR | The workflow file must exist on `main` first. Merge Chapter 09's workflows, then open the PR. |

## Recall question (opens Chapter 10)
*Your image is signed and tested. What would run many copies of it, restart crashed ones, and roll
out a new version without downtime, without you managing servers one by one?*

## Tiny next step (under 5 minutes)
Add `import sys` (unused) to `app/fraud_api/config.py` and run `make check`. Which step catches it?
(ruff: `F401`.) Remove it.
