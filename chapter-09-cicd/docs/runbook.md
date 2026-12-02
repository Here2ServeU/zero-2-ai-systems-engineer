# Chapter 09 Runbook

## CI is red

Open the failed job and find the first red step. Then run the same thing locally (`make check`
runs every step in the same order).

| Failed step | Usual cause | Fix |
|---|---|---|
| ruff check | A bug pattern or unused import | `ruff check --fix .` in `app/`, then read what's left |
| ruff format --check | Formatting differs | `ruff format .` in `app/` |
| pytest | A test failed | Run `pytest -x` locally and read the first failure |
| pip-audit | A dependency has a known vulnerability | Raise its version in `requirements.txt` (Dependabot may already have a PR) |
| terraform validate/test | A Terraform change broke a rule | `make check` in that chapter |
| gitleaks | A secret was committed | **Rotate the secret first** (it's in Git history now), then remove it and rewrite history if needed |
| grype | The image has a fixable high/critical CVE | Usually a newer base image or package; rebuild. If no fix exists yet, it doesn't fail (`only-fixed`). |

## Release fails at "Get short-lived AWS credentials"

`Not authorized to perform sts:AssumeRoleWithWebIdentity` means the token's `sub` didn't match the
trust policy. Check:
1. The repository name in `make ship` matches exactly (`owner/name`, case-sensitive).
2. The job uses `environment: aws-release` (that changes the `sub` to `...:environment:aws-release`).
3. `AWS_RELEASE_ROLE_ARN` is set as a **variable**, not a secret.

## Release fails at "Build and push" with `tag invalid ... immutable`

That commit's image already exists. Immutable tags are working. Re-run on a new commit.

## Plan job fails with `AccessDenied` on S3

The plan role can only read `ch08/*` in the state bucket and write `*.tflock`. Check
`TF_STATE_BUCKET` matches `make state`'s bucket in Chapter 07.

## Someone pushed a bad image
1. Don't delete it (you may need it for the investigation).
2. Point servers at the last good tag (`image_uri` in Chapter 08) and apply.
3. Run `make verify IMAGE=...` on the bad image: if the signature fails, it didn't come from your
   release workflow; treat it as a security incident and rotate who can push.
