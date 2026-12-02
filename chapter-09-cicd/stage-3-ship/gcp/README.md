# Stage 3 (Google Cloud alternative): push images to Artifact Registry with Workload Identity Federation

Same idea as the AWS path: GitHub proves who it is with a short-lived token, Google trusts only
**your** repository in the **`gcp-release`** environment, and the robot may only write to **one**
registry. No service-account key is created.

| AWS (main path) | Google Cloud |
|---|---|
| IAM OIDC provider | Workload Identity Pool + OIDC provider |
| Trust policy `sub` condition | Provider `attribute-condition` on `repository` and `environment` |
| Role policy: push to one ECR repo | Service account with `artifactregistry.writer` on one repository |
| ECR repository | Artifact Registry Docker repository |
| `aws-actions/configure-aws-credentials` | `google-github-actions/auth` |

Cost*: Artifact Registry storage is about $0.10 per GB-month after the free 0.5 GB.

## One-time setup (about 10 minutes*)

Run after `gcloud auth login` and `gcloud config set project YOUR_PROJECT_ID`.
Replace `YOUR_GITHUB_OWNER/YOUR_REPO`.

```bash
REPO="YOUR_GITHUB_OWNER/YOUR_REPO"
REGION="us-central1"
PROJECT_ID="$(gcloud config get-value project)"
PROJECT_NUMBER="$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')"
SA="zero2ai-ch09-release@${PROJECT_ID}.iam.gserviceaccount.com"

gcloud services enable artifactregistry.googleapis.com iamcredentials.googleapis.com sts.googleapis.com

# 1. A Docker registry.
gcloud artifacts repositories create zero2ai --repository-format=docker \
  --location="$REGION" --labels=project=zero2ai,chapter=09

# 2. Trust GitHub tokens, but ONLY from your repo in the gcp-release environment.
gcloud iam workload-identity-pools create github --location=global --display-name="GitHub Actions"
gcloud iam workload-identity-pools providers create-oidc github \
  --location=global --workload-identity-pool=github \
  --issuer-uri="https://token.actions.githubusercontent.com" \
  --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.environment=assertion.environment" \
  --attribute-condition="assertion.repository=='${REPO}' && assertion.environment=='gcp-release'"

# 3. The robot's identity: may write to THIS registry only.
gcloud iam service-accounts create zero2ai-ch09-release --display-name="Chapter 09 release robot"
gcloud artifacts repositories add-iam-policy-binding zero2ai --location="$REGION" \
  --member="serviceAccount:${SA}" --role=roles/artifactregistry.writer

# 4. Let tokens from your repo act as that identity.
gcloud iam service-accounts add-iam-policy-binding "$SA" --role=roles/iam.workloadIdentityUser \
  --member="principalSet://iam.googleapis.com/projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/github/attribute.repository/${REPO}"

# 5. Print the GitHub repository variables to create.
echo "GCP_WIF_PROVIDER=projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/github/providers/github"
echo "GCP_SERVICE_ACCOUNT=${SA}"
echo "GCP_REGION=${REGION}"
echo "GCP_PROJECT_ID=${PROJECT_ID}"
```

Add the printed values in GitHub (**Settings → Secrets and variables → Actions → Variables**),
then run **Actions → ch09 Release (Google Artifact Registry) → Run workflow**.

**You should see** `zero2ai/fraud-api:sha-<commit>` in **Artifact Registry → zero2ai**.

## Clean up

```bash
gcloud artifacts repositories delete zero2ai --location="$REGION" --quiet
gcloud iam service-accounts delete "$SA" --quiet
gcloud iam workload-identity-pools delete github --location=global --quiet
```

A deleted pool is kept for 30 days and its name can't be reused until then.
