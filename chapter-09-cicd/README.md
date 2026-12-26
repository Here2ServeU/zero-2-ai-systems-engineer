# Chapter 09: The Robot Inspector (CI/CD)

4 stages · the first two are free, on your laptop

> **Core idea:** Check every change the same way, every time.

**Before you start:** open your terminal in the course folder, `zero-2-ai-systems-engineer`, and make sure Docker is running.
**Remember this?** Why does the `fraud-api` service have no `ports:` line? *(So nobody can skip the front door.)*
On Windows? `make` needs one small setup, once. See [START-HERE](../START-HERE.md#windows-get-make).

Matches **Chapter 09** in the book. Block **3 of 12** on the [course map](../COURSE_MAP.md). Milestone tag: `v0.9.0`. Builds on [Chapter 07](../chapter-07-terraform) (state bucket) and [Chapter 08](../chapter-08-cloud) (the servers that will run your released image).

## The story

Every change to the bank must pass the **inspector** before it moves in. A human inspector gets
tired and skips steps. A **robot inspector** checks every change, the same way, every time:

1. **Is it written correctly?** (lint, format)
2. **Does it still work?** (tests)
3. **Is anything inside known to be dangerous?** (dependency audit, image scan)
4. **Did someone leave a key lying around?** (secret scan)
5. **Does the finished box actually open?** (build the image, run it, call `/health`)

When everything passes, the robot **ships** the change: it packs the image, labels it with the
exact commit, puts it in the registry (**ECR**), signs it, and writes down how it was built.

That's **CI/CD**: Continuous Integration (check every change) and Continuous Delivery (ship what
passes).

```text
 you ──push──▶ GitHub ──▶ ch09 CI: lint · test · audit · secrets · IaC · build · scan · smoke
                              │ green + merged to main
                              ▼
                 ch09 Release: OIDC ──▶ AWS (1-hour credentials, one role)
                              │        push sha-<commit> to ECR (immutable)
                              │        scan · SBOM · cosign sign · provenance
                              ▼
                 Chapter 08 servers pull THAT image (image_uri)
```

**Your station:** put a robot at the gate. It's block 3 of 12 in the [Fraud-Check Bank](../COURSE_MAP.md).

**Three steps today:**

1. **Check** it on your laptop: `make check`
2. **Open** a pull request, and let the robot check it again
3. **Ship** only what passed, with a signature

## Your path

| Stage | Cost |
|---|---|
| 1. Build it locally | **Runs free on your laptop** |
| 2. Make it cloud-ready | **Needs the internet** (a free GitHub account; no card) |
| 3. Ship it | **Needs an account that may cost money** (cents per month*) · Easier with a helper the first time |
| 4. Harden it | **Needs the internet** (changes your GitHub repository settings) |

You can stop after Stage 2 and still have the whole idea. **Finish Stage 3 or 4? Run `make down`,** so nothing keeps charging you.

## The finished thing

You open a pull request. Five robot jobs check it. You merge. Two minutes later a **signed**,
**scanned** image is in your registry, and you can prove where it came from:

```text
$ make verify IMAGE=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai/fraud-api:sha-1a2b3c4d5e6f
>>> 1/3 Signature: signed by the release workflow on main?        PASS
>>> 2/3 SBOM attestation: list of contents signed by the same workflow?  PASS
>>> 3/3 Provenance: built from this repository by GitHub Actions?  PASS
Verified: 123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai/fraud-api:sha-1a2b3c4d5e6f
```

`123456789012` stands for your own AWS account number.

```text
THE FRAUD-CHECK BANK                     blocks built: 3 of 12
  [07 Blueprint office] ................. built
  [08 Neighborhood + front door] ........ built
  [09 Robot inspector]  <-- you are here (lit)
  [10 Apartment building] ............... next
```

---

## New words

| Word | Plain words |
|---|---|
| **CI/CD** | Continuous Integration / Continuous Delivery. |
| **Pull request (PR)** | "please review and merge my change". |
| **Lint** | An automatic check for bugs and bad patterns. **Coverage**: how much code tests run. |

<details>
<summary>More words, for later in this chapter</summary>

- **GitHub Actions**: GitHub's robot. **Workflow**: its instructions (a YAML file). **Job**: a group of steps on one fresh machine. **Step**: one command or action.
- **Container registry (ECR)**: a library of images. **Immutable tag**: a label that can never be moved to different contents.
- **OIDC**: a way for GitHub to prove "I am this repo's workflow" so a cloud hands over short-lived credentials. No stored keys.
- **SBOM**: a software bill of materials, the full ingredient list of the image.
- **Signing / provenance**: a tamper-proof stamp saying who built the image, and a record of how.
- **Branch protection**: rules that stop anyone merging to `main` without green checks.
</details>

Every word in the course is in the [GLOSSARY](../GLOSSARY.md).

---

## Stage 1 — Build it locally

**Goal:** a cloud-ready version of the fraud API, and the robot's full checklist running on your
laptop. If it's green here, it'll be green on GitHub.

### SEE IT

```text
$ make check
== 2/7 Lint: ruff check ...            All checks passed!
== 4/7 Tests: pytest with coverage     18 passed    TOTAL ... 99%
== 5/7 Dependencies: pip-audit         No known vulnerabilities found
== 7/7 Container: build the image      built zero2ai-fraud-api:ch09-local
Stage 1 checks: GREEN (the robot will run the same steps)
```

### UNDERSTAND IT

The Chapter 06 app worked, but it wasn't ready for a robot or a cloud. Here's what changed in
`app/`, and why:

| Chapter 06 | Chapter 09 (`app/`) | Why |
|---|---|---|
| Flask's development server | **gunicorn** (`gunicorn.conf.py`), port 8000 | Several workers; finishes in-flight requests when stopped |
| Settings in the code | `fraud_api/config.py` reads **environment variables** | Same image everywhere; only the settings change |
| Plain text logs | **One JSON object per request**, with a request ID | Log tools can search and count them (Chapter 11) |
| No tests | **18 tests** in `app/tests/` | The robot needs something to run |
| `pip install flask` (any version) | **Pinned** `requirements.txt` | Same build today and next month |
| One-stage Dockerfile, root at build | **Two-stage** Dockerfile, fixed user `10001`, `HEALTHCHECK` | Smaller image, never root |
| `/health` only | `/health` (alive) and `/ready` (model loaded) | Platforms treat "alive" and "ready" differently (Chapter 10) |

### BUILD IT

**1. Run the app. Do it by hand first.** These are the commands `make local` runs:

```bash
cd chapter-09-cicd
docker build -t zero2ai-fraud-api:ch09-local app                       # the cloud-ready image
docker run -d --name zero2ai-ch09 -p 8000:8000 -e APP_VERSION=ch09-local zero2ai-fraud-api:ch09-local
WAIT_SECONDS=60 bash ../chapter-07-terraform/tests/smoke.sh http://localhost:8000
docker logs zero2ai-ch09 --tail 3                                      # one JSON line per request
```

Next time, `make local` does this for you (`make tools` first checks your tools; `make local-down`
removes the container).

**You should see** two `PASS` lines, then log lines like
`{"ts": "...", "level": "INFO", "msg": "request", "req_id": "...", "path": "/predict", "status": 200, "ms": 4.2}`.

**2. Read one test** in `app/tests/test_api.py`, for example `test_bad_values_are_explained`.
Each row in `@pytest.mark.parametrize` is one bad input and the message the API must give back.

**Guess first:** how many tests will pass?

**3. Run the robot's checklist yourself. Do it by hand first.** These are the main commands
`make check` (`stage-1-local/check.sh`) runs, the same ones the robot runs:

```bash
python3 -m venv .venv && .venv/bin/pip install -r app/requirements-dev.txt
cd app
../.venv/bin/ruff check .                      # bugs and security smells
../.venv/bin/ruff format --check .             # one style for everyone
../.venv/bin/pytest                            # the tests, with coverage
../.venv/bin/pip-audit -r requirements.txt     # known vulnerabilities in dependencies
cd ..
gitleaks detect --source .. --no-banner --redact          # no secrets committed (optional tool)
docker build -t zero2ai-fraud-api:ch09-local app && grype zero2ai-fraud-api:ch09-local --fail-on high
```

Next time, `make check` does all of this for you.

The first run creates a private Python toolbox in `.venv` (a few minutes*). Optional extras that
`make check` uses if you install them: `gitleaks`, `actionlint`, `grype` (all via `brew install`).

**4. (Optional) Stop mistakes before they're even committed.** From the repo's top folder:

```bash
pip install pre-commit
pre-commit install
```

Now every `git commit` runs the secret scan, ruff, and terraform fmt first
(`.pre-commit-config.yaml`).

**You do:** break a rule and watch it get caught. In `app/fraud_api/api.py`, change
`if not 0 <= data["hour"] <= 23:` to `if not 0 <= data["hour"] <= 24:`. Run `make check`. Which
test fails? Put it back.

### CHECK IT

**Green result:** `18 passed` and `Stage 1 checks: GREEN`. Then `make local-down`.

### Stuck?

| You see | Fix |
|---|---|
| `python3: command not found` or Python older than 3.12 | Install Python 3.12+ (Chapter 01), then delete `chapter-09-cicd/.venv` and rerun. |
| `ModuleNotFoundError: No module named 'fraud_api'` | Run `pytest` from inside `app/` (or use `make check`, which does). |

### REMEMBER IT

*Why does `make check` on your laptop run the same steps as the robot?*

---

## Stage 2 — Make it cloud-ready

**Goal:** the robot inspector running on GitHub for every pull request.

### SEE IT

A pull request page with five green checks:

```text
✓ ch09 CI (robot inspector) / Lint, test, audit (Python)
✓ ch09 CI (robot inspector) / Terraform fmt, validate, test, lint, scan (Ch 07-09)
✓ ch09 CI (robot inspector) / Secret scan (gitleaks)
✓ ch09 CI (robot inspector) / Lint workflow files (actionlint)
✓ ch09 CI (robot inspector) / Build, scan, SBOM, smoke-test the image
```

### UNDERSTAND IT

GitHub only reads workflows from `.github/workflows/` at the top of the repo. This chapter's
start with `ch09-`. The map of all of them is in
[stage-2-cloud-ready/README.md](stage-2-cloud-ready/README.md).

Open `.github/workflows/ch09-ci.yml` and find:

| Line | Meaning |
|---|---|
| `on: pull_request:` | Wake up for every pull request |
| `permissions: contents: read` | The robot may read the code, nothing more |
| `concurrency: ... cancel-in-progress: true` | A newer push cancels the older run |
| `uses: actions/checkout@11bd7190... # v4.2.2` | A pinned action: exact code, can't be swapped ([ADR 0003](docs/adr/0003-pin-actions-by-commit-sha.md)) |
| `needs: python` | Build the image only after the tests pass |
| `sha256sum -c -` | Downloaded tools are checked against a known fingerprint |

Notice the `iac` job: the robot also checks **Chapters 07 and 08**' Terraform on every PR.

### BUILD IT

**1. Your own copy.** If you haven't already: on GitHub, **Fork** this repository, then clone your
fork (Appendix A, [GitHub workflow](../APPENDIX_A_github_workflow.md)).

**2. Turn Actions on.** In your fork: **Actions** tab → **I understand my workflows, go ahead and
enable them**.

**3. Open a pull request** (we do it together):

```bash
git switch -c try-the-robot
echo "" >> chapter-09-cicd/app/README-robot.txt
git add chapter-09-cicd/app/README-robot.txt
git commit -m "chore: wake the robot"
git push -u origin try-the-robot
gh pr create --fill          # or use the "Compare & pull request" button on GitHub
```

Open the PR's **Checks** tab and watch the jobs. Click **Build, scan, SBOM, smoke-test the image**
→ **Summary**: there's an `sbom-<commit>` artifact you can download.

**You do:** make the robot say no. On the same branch, change `hour must be 0-23` to
`hour must be 0-24` in `api.py` (only the message). Push. Which job fails, and which test? Fix it
and push again.

### CHECK IT

**Green result:** all five `ch09 CI` checks green on your pull request.

### Stuck?

| You see | Fix |
|---|---|
| No checks appear on the PR | Actions is off in your fork (step 2), or the workflow files aren't on the PR's base branch yet. |
| `grype` fails with a CVE in the base image | A newer base image usually fixes it. This chapter moved from `python:3.12-slim` to `python:3.13-slim` for exactly this reason (a high CVE fixed only in 3.13.11+). Dependabot (Stage 4) proposes base-image updates automatically. |

### REMEMBER IT

*Name the five things the robot checks before it lets a change in.*

---

## Stage 3 — Ship it

**Goal:** when `main` changes, the robot pushes a scanned image to a cloud registry, using
**short-lived credentials and no stored keys**.

### UNDERSTAND IT

```text
GitHub job ── "I am repo you/zero-2-ai..., environment aws-release" (signed OIDC token) ──▶ AWS STS
AWS STS checks the role's trust policy: right issuer? right audience? right repo + environment?
        └──▶ 1-hour credentials for zero2ai-ch09-gha-release (may push to ONE repository)
```

`stage-3-ship/aws/main.tf` creates:

| Resource | Who can use it | What it can do |
|---|---|---|
| GitHub OIDC provider | — | Lets AWS read GitHub's tokens |
| `zero2ai-ch09-gha-release` | your repo, `aws-release` environment | Push to `zero2ai/fraud-api` only |
| `zero2ai-ch09-gha-plan` | your repo's PRs and `main` | Read-only, plus Chapter 08 state lock |
| `zero2ai-ch09-gha-apply` | your repo, `aws-dev` environment | Chapter 08 resources; IAM only on `zero2ai-ch08-*` |
| ECR `zero2ai/fraud-api` | — | Immutable tags, scan on push, keeps the newest 20 images |

Read [ADR 0002](docs/adr/0002-oidc-no-stored-cloud-keys.md) for the trade-offs.

### BUILD IT (AWS, the main path)

You need Chapter 07's AWS setup (`export AWS_PROFILE=zero2ai-tf`) and state bucket.

**1. Check the Terraform first (free). Do it by hand first:**

```bash
terraform fmt -recursive -check -diff .
cd stage-3-ship/aws && terraform init -backend=false && terraform validate && terraform test && cd ../..
```

Next time, `make tf-check` does this for you (plus tflint and checkov if installed).

**You should see** `6 passed`: the tests that guard the trust policies.

**2. Create the roles and registry. Do it by hand first.** These are the commands `make ship` runs:

```bash
REPO=$(git config --get remote.origin.url | sed -E 's#^(git@github.com:|https://github.com/)##; s#\.git$##')
echo "Only this repository will be trusted: $REPO"          # must be YOUR fork
BUCKET=$(terraform -chdir=../chapter-07-terraform/stage-3-ship/aws/bootstrap-state output -raw state_bucket)
printf 'bucket = "%s"\nkey = "ch09/terraform.tfstate"\nregion = "us-east-1"\nuse_lockfile = true\nencrypt = true\n' \
  "$BUCKET" > stage-3-ship/aws/backend.hcl
cd stage-3-ship/aws
terraform init -reconfigure -backend-config=backend.hcl
terraform apply -var="github_repository=$REPO" -var="state_bucket=$BUCKET"
terraform output -json github_variables                     # the values GitHub needs
cd ../..
```

Next time, `make ship` does all of this for you.

It prints `Only this repository will be trusted: <you>/<repo>`. Check that's **your fork**, then
read the plan and type `yes`. At the end it prints the GitHub variables:

```text
AWS_APPLY_ROLE_ARN=arn:aws:iam::123456789012:role/zero2ai-ch09-gha-apply
AWS_PLAN_ROLE_ARN=arn:aws:iam::123456789012:role/zero2ai-ch09-gha-plan
AWS_REGION=us-east-1
AWS_RELEASE_ROLE_ARN=arn:aws:iam::123456789012:role/zero2ai-ch09-gha-release
ECR_REPOSITORY=zero2ai/fraud-api
TF_STATE_BUCKET=zero2ai-tfstate-123456789012-us-east-1
```

**3. Give them to GitHub.** These are **variables**, not secrets (none of them unlocks anything
by itself). Use the `gh variable set` line `make ship` printed, or **Settings → Secrets and variables
→ Actions → Variables → New repository variable**, once per line.

**4. Release.** By hand, `make release` is two GitHub CLI commands: start the workflow, then
watch the newest run:

```bash
gh workflow run ch09-release-aws.yml --ref main
gh run watch "$(gh run list --workflow ch09-release-aws.yml --limit 1 --json databaseId -q '.[0].databaseId')"
```

Next time, `make release` does this for you.

**You should see** the run finish, and in **ECR → zero2ai/fraud-api** an image tagged
`sha-<first 12 characters of the commit>`. The run's **Summary** shows the image and digest.

**5. Run your released image on Chapter 08's servers** (we do it together). Copy the image from
the run summary into `chapter-08-cloud/stage-3-ship/aws/dev.tfvars`:

```hcl
image_uri = "123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai/fraud-api:sha-1a2b3c4d5e6f"
```

```bash
cd ../chapter-08-cloud && make ship CLOUD=aws
```

The plan shows a new launch template version, read-only ECR access for the servers, and an
instance refresh. Servers now boot in about a minute* instead of building for several. `make down`
there when you're done.

**You do: see the robot plan infrastructure.** Change `desired_capacity` in Chapter 08's
`dev.tfvars` on a branch and open a pull request. The **ch09 Infra** workflow posts the Terraform
plan to the run summary. (Set `CH08_ALLOWED_HTTP_CIDRS` first; `make variables` shows the command.)

### BUILD IT (Azure or Google Cloud alternative)

The workflows are already in `.github/workflows/` and stay off until their variables exist:

- **Azure Container Registry:** [stage-3-ship/azure/README.md](stage-3-ship/azure/README.md)
- **Google Artifact Registry:** [stage-3-ship/gcp/README.md](stage-3-ship/gcp/README.md)

| Idea | AWS (main) | Azure | Google Cloud |
|---|---|---|---|
| Trust GitHub's token | IAM OIDC provider + trust policy | Entra ID app + federated credential | Workload Identity Pool + provider |
| Narrow the trust | `sub` = repo + environment | `subject` = repo + environment | `attribute-condition` on repository + environment |
| Registry | ECR (immutable tags, scan on push) | ACR (Basic; enable Defender for scans) | Artifact Registry (enable vulnerability scanning) |
| Push permission | Policy on one repository ARN | `AcrPush` on one registry | `artifactregistry.writer` on one repository |
| Login action | `aws-actions/configure-aws-credentials` | `azure/login` | `google-github-actions/auth` |

### CHECK IT

**Green result:** a `sha-...` image in your registry, pushed by the robot, with no keys stored in
GitHub.

### Stuck?

| You see | Fix |
|---|---|
| Release job is **skipped** | `AWS_RELEASE_ROLE_ARN` isn't set as a repository **variable**. |
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | Repo name doesn't match what `make ship` trusted (case matters), or the job isn't using the `aws-release` environment. See the [runbook](docs/runbook.md). |

### REMEMBER IT

*Why can a pull request from someone else's fork never push an image to your registry?*

---

## Stage 4 — Harden it

**Goal:** nobody (including you on a bad day) can skip the inspector, and every image can prove
where it came from.

### UNDERSTAND IT

| Quality | What changes | Where |
|---|---|---|
| **Secure: the gate** | `main` only changes through PRs with all five checks green; no force-push; linear history | `stage-4-harden/protect-main.sh` |
| **Secure: deployments** | Release environments run only from `main`; every infrastructure apply needs your approval | same script; `environment:` in workflows |
| **Secure: supply chain** | Images signed (cosign keyless), SBOM attested, build provenance recorded; actions pinned by SHA; downloaded tools checksum-verified | `ch09-release-aws.yml`, [ADR 0004](docs/adr/0004-sign-images-and-record-provenance.md) |
| **Secure: code** | CodeQL scans Python and the workflows themselves, weekly and on every PR | `ch09-codeql.yml` |
| **Reliable** | Dependabot keeps dependencies, base image, actions and providers current, through the same CI | `.github/dependabot.yml` |
| **Reliable** | Immutable tags: `sha-<commit>` always means the same bytes, so rollback is "deploy the previous tag" | ECR settings |
| **Cost-efficient** | `cancel-in-progress`, `timeout-minutes` on every job, build cache, ECR lifecycle policy | workflows, `stage-3-ship/aws` |
| **Ownership** | Code owners must review changes to pipelines and cloud permissions | `stage-4-harden/CODEOWNERS.example` |

### BUILD IT

**1. Protect `main`** (this changes your repository settings, and asks before it does):

```bash
gh auth login                 # once
make harden                   # solo: 0 required reviews. Teams: REVIEWS=1 make harden
```

By hand, `make harden` runs `bash stage-4-harden/protect-main.sh`. Open it before you run it: it
is three GitHub API calls, `gh api -X PUT repos/<you>/<repo>/branches/main/protection` (required
checks, no force-push, no deleting `main`) and `gh api -X PUT repos/<you>/<repo>/environments/<name>`
for `aws-release` and `aws-dev` (who may approve a deploy).

Check **Settings → Branches** (a rule for `main`) and **Settings → Environments** (`aws-release`,
`aws-dev` with you as reviewer).

**2. Code owners** (optional, best with a team): copy `stage-4-harden/CODEOWNERS.example` to
`.github/CODEOWNERS`, replace `YOUR_GITHUB_USERNAME`, and open a PR.

**3. Verify an image before you trust it:**

```bash
brew install cosign            # once (Windows/WSL: see docs.sigstore.dev)
aws ecr get-login-password | docker login --username AWS --password-stdin 123456789012.dkr.ecr.us-east-1.amazonaws.com
make verify IMAGE=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai/fraud-api:sha-1a2b3c4d5e6f
```

By hand, `make verify` (`stage-4-harden/verify-image.sh`) asks three questions:

```bash
IMAGE=123456789012.dkr.ecr.us-east-1.amazonaws.com/zero2ai/fraud-api:sha-YOUR_COMMIT
WHO="^https://github.com/<you>/<repo>/.github/workflows/ch09-release-aws.yml@refs/heads/main$"
ISSUER=https://token.actions.githubusercontent.com
cosign verify --certificate-identity-regexp "$WHO" --certificate-oidc-issuer "$ISSUER" "$IMAGE"          # signed by our workflow?
cosign verify-attestation --type spdxjson --certificate-identity-regexp "$WHO" --certificate-oidc-issuer "$ISSUER" "$IMAGE"   # signed list of contents?
gh attestation verify "oci://$IMAGE" --repo <you>/<repo>                                                  # built here, by GitHub?
```

**You should see** three `PASS` lines and `Verified:`.

**You do: try to skip the inspector.** On your laptop, on `main`:

```bash
git commit --allow-empty -m "chore: try to skip the robot"
git push origin main
```

**You should see** GitHub refuse: `protected branch hook declined`. Undo locally with
`git reset --hard origin/main`.

**Azure and Google Cloud:** signing and provenance work the same way on ACR and Artifact Registry
(cosign signs any OCI registry). Turn on **Microsoft Defender for Containers** (Azure) or
**Artifact Analysis** (Google Cloud) for continuous registry scanning.

### CHECK IT

**Green result:** the direct push to `main` is refused, and `make verify` prints `Verified:`.

### Clean up

```bash
make down                     # deletes the roles, the OIDC provider, and the ECR repository
```

Then delete the `AWS_*`, `ECR_REPOSITORY`, and `TF_STATE_BUCKET` variables in GitHub. Branch
protection costs nothing; keep it.

If you're finished with Chapters 07–09: `cd ../chapter-07-terraform && make down-state`.

### Stuck?

| You see | Fix |
|---|---|
| `gh: Resource not accessible by integration` or `404` from `make harden` | You're not an admin of the repo (you must own the fork), or `gh` is logged in as someone else: `gh auth status`. |
| `cosign verify`: `no matching signatures` | The image wasn't built by `ch09-release-aws.yml` on `main` of the repo you passed. Check `GITHUB_REPOSITORY` and the tag. |

### REMEMBER IT

*An image tagged `sha-1a2b3c` is in your registry. Which three things does `make verify` prove about it?*

---

## Break it, then fix it

Let a bad hour in. In `app/fraud_api/api.py`, change `<= 23` to `<= 24`. Then run the tests:

```bash
cd app && ../.venv/bin/pytest; cd ..
```

**You should see** one test fail, and it names the rule you broke:

```text
FAILED tests/test_api.py::test_bad_values_are_explained[change0-hour must be 0-23]
```

You changed one character, and the robot caught it. Put `23` back, and run the tests again: `18 passed`.

## Lab

**Your job:** make it yours.

1. **Add a test** for `/ready` returning `status: ready`, then a test for an `X-Request-Id` longer
   than 100 characters. What should the API do? Change it and make both pass.
2. **Fail fast.** Move the `secrets` job so `container` needs it too (`needs: [python, secrets]`).
   What do you gain? What do you lose?
3. **Read a plan in a PR.** Use the `ch09 Infra` workflow to plan a change to Chapter 08 and
   explain each `+`, `~`, and `-` line to a friend.

## Checkpoint

Stages 1 and 2 are your checkpoint. Stages 3 and 4 are the professional bonus.

| Stage | Command | Green result |
|---|---|---|
| 1 | `make check` | `18 passed`, coverage ~99%, `Stage 1 checks: GREEN` |
| 2 | Pull request | All five **ch09 CI** jobs green |
| 3 | `make release` | Run summary shows `Image` and `Digest` |
| 4 | `make verify IMAGE=...` | `Verified: <image>` |

## Stuck?

Each stage has its own **Stuck?** box. These are the ones people meet most:

| You see | Do this |
|---|---|
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | Repo name or environment doesn't match the trust policy ([runbook](docs/runbook.md)). |
| Required checks never start on a PR | The workflow file must exist on `main` first. Merge Chapter 09's workflows, then open the PR. |

In the cloud, use the [runbook](docs/runbook.md).

## Self-check

1. Why run the robot's checks on your laptop first?
2. Name three things the robot checks.

<details><summary>Answers</summary>

1. You find the problem in minutes, before anyone else sees it.
2. Any three: style, tests, known dangers, leaked keys, and that the box runs.
</details>

## Teach it back

Say it to someone in one sentence, in your own words. Start with: "A robot inspector is better than a tired person because..."

## What you just learned

- **CI**: lint, format, test, audit, secret-scan, IaC checks, build, image scan, SBOM, smoke test,
  on every pull request, the same as on your laptop.
- **CD**: push an **immutable**, **scanned** image to a registry when `main` changes.
- **OIDC**: cloud access for the robot with no stored keys, scoped to one repo and one situation.
- **Supply-chain security**: pinned actions, checksum-verified tools, **signed** images, **SBOM**
  and **provenance** attestations.
- **Branch protection** and **environments**: the gate nobody can skip.

**Docs:** [build-along sheet](docs/build-along.md) · [ADRs](docs/adr/) · [runbook](docs/runbook.md) ·
[cost](docs/cost.md) · [workflow map](stage-2-cloud-ready/README.md)

## Your win

**No change gets in unchecked.** Tick it off in [PROGRESS.md](../PROGRESS.md).

Go to **[Chapter 10: The Apartment Building (Kubernetes)](../chapter-10-kubernetes/README.md)**.

---

📚 Part of **Zero to AI/ML Systems Engineering**, a T2S course. Get every course at
**[transformed2succeed.com/membership](https://www.transformed2succeed.com/membership)**.
