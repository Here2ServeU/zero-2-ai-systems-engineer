# Stage 3 (Azure alternative): push images to Azure Container Registry with OIDC

Same idea as the AWS path: GitHub proves who it is with a short-lived token, Azure trusts only
**your** repository in the **`azure-release`** environment, and the robot may only push images
to **one** registry. No client secret is created.

| AWS (main path) | Azure |
|---|---|
| IAM OIDC provider + role trust policy | Entra ID app registration + federated credential |
| Role policy: push to one ECR repo | `AcrPush` role assignment on one registry |
| ECR repository | Azure Container Registry (Basic SKU) |
| `aws-actions/configure-aws-credentials` | `azure/login` with `client-id`, `tenant-id`, `subscription-id` |

Cost*: ACR Basic is about $5/month. Delete it with the clean-up commands below.

## One-time setup (about 10 minutes*)

Run in a terminal after `az login`. Replace `YOUR_GITHUB_OWNER/YOUR_REPO`.

```bash
REPO="YOUR_GITHUB_OWNER/YOUR_REPO"
RG="zero2ai-ch09-rg"
LOCATION="eastus"
ACR="zero2ai$(openssl rand -hex 3)"          # must be globally unique, letters and digits only

# 1. A registry, with the admin user (a shared password) switched OFF.
az group create --name "$RG" --location "$LOCATION" --tags Project=zero2ai Chapter=09
az acr create --resource-group "$RG" --name "$ACR" --sku Basic --admin-enabled false

# 2. An identity for the robot, with no password.
APP_ID=$(az ad app create --display-name zero2ai-ch09-gha --query appId -o tsv)
az ad sp create --id "$APP_ID"

# 3. Trust GitHub tokens from YOUR repo, in the azure-release environment only.
az ad app federated-credential create --id "$APP_ID" --parameters "{
  \"name\": \"github-azure-release\",
  \"issuer\": \"https://token.actions.githubusercontent.com\",
  \"subject\": \"repo:${REPO}:environment:azure-release\",
  \"audiences\": [\"api://AzureADTokenExchange\"]
}"

# 4. Allow it to push to THIS registry, nothing else.
az role assignment create --assignee "$APP_ID" --role AcrPush \
  --scope "$(az acr show --name "$ACR" --query id -o tsv)"

# 5. Print the GitHub repository variables to create.
echo "AZURE_CLIENT_ID=$APP_ID"
echo "AZURE_TENANT_ID=$(az account show --query tenantId -o tsv)"
echo "AZURE_SUBSCRIPTION_ID=$(az account show --query id -o tsv)"
echo "ACR_NAME=$ACR"
```

Add the four printed values in GitHub: **Settings → Secrets and variables → Actions →
Variables**. None of them is a secret. Then push a change under `chapter-09-cicd/app/`, or run
**Actions → ch09 Release (Azure ACR) → Run workflow**.

**You should see** the image in **Container registries → your registry → Repositories →
zero2ai/fraud-api**, tagged `sha-<commit>`.

## Clean up

```bash
az group delete --name zero2ai-ch09-rg --yes
az ad app delete --id "$APP_ID"
```

Then delete the `AZURE_*` and `ACR_NAME` variables in GitHub.
