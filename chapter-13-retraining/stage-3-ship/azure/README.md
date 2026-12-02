# Stage 3 (Azure alternative): the weather station on AKS

The job and the MLflow server are plain Kubernetes, so the same chart and values run on AKS.
Three things change: where images live, where model files live, and how MLflow gets permission
to write them (no keys, as on AWS).

| Idea | AWS (main path) | Azure |
|---|---|---|
| Images | ECR | ACR from Chapter 10's Azure stage |
| Model files | S3 bucket, `s3://<bucket>/artifacts` | Blob Storage container, `wasbs://<container>@<account>.blob.core.windows.net/artifacts` |
| MLflow's permission to write them | EKS Pod Identity on service account `mlflow` | Workload Identity on service account `mlflow` + role **Storage Blob Data Contributor** on the container |
| Registry database (Stage 4) | RDS for PostgreSQL | Azure Database for PostgreSQL – Flexible Server |
| Secret with the connection string | Secrets Manager + External Secrets | Key Vault + External Secrets (`provider: azurekv`) |
| Managed alternative | SageMaker Model Registry + Pipelines | Azure Machine Learning registry + pipelines (both speak MLflow) |

```bash
# 1. Storage for model files, and an identity MLflow may use (once per environment).
AKS_TF=../../../chapter-10-kubernetes/stage-3-ship/azure
RG=$(terraform -chdir=$AKS_TF output -raw resource_group); SA=zero2aimlflow$RANDOM
az storage account create -g "$RG" -n "$SA" --sku Standard_LRS --min-tls-version TLS1_2 --allow-blob-public-access false
az storage container create --account-name "$SA" -n mlflow --auth-mode login
az identity create -g "$RG" -n mlflow
CLIENT_ID=$(az identity show -g "$RG" -n mlflow --query clientId -o tsv)
PRINCIPAL_ID=$(az identity show -g "$RG" -n mlflow --query principalId -o tsv)
SA_ID=$(az storage account show -g "$RG" -n "$SA" --query id -o tsv)
ISSUER=$(az aks show -g "$RG" -n "$(terraform -chdir=$AKS_TF output -raw cluster_name)" --query oidcIssuerProfile.issuerUrl -o tsv)
# Write access to that one container, and trust only the zero2ai/mlflow service account:
az role assignment create --role "Storage Blob Data Contributor" --assignee-object-id "$PRINCIPAL_ID" \
  --assignee-principal-type ServicePrincipal --scope "$SA_ID/blobServices/default/containers/mlflow"
az identity federated-credential create -g "$RG" --identity-name mlflow -n mlflow \
  --issuer "$ISSUER" --subject system:serviceaccount:zero2ai:mlflow --audiences api://AzureADTokenExchange

# 2. Images (the MLflow image needs the Azure SDK: add azure-storage-blob and azure-identity
#    to mlflow-server/requirements.txt for this path).
ACR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/azure output -raw acr_login_server)
az acr login --name "${ACR%%.*}"
docker buildx build --platform linux/amd64 -t "$ACR/mlflow:ch13" --push ../../mlflow-server
docker buildx build --platform linux/amd64 -t "$ACR/retrain:ch13" --push ../../app

# 3. The same two releases as on AWS.
CHART=../../../chapter-10-kubernetes/helm/zero2ai-app
helm upgrade --install mlflow "$CHART" -n zero2ai -f ../../stage-2-cloud-ready/mlflow/values.yaml \
  --set image.repository="$ACR/mlflow" --set image.tag=ch13 \
  --set env.MLFLOW_ARTIFACTS_DESTINATION="wasbs://mlflow@$SA.blob.core.windows.net/artifacts" \
  --set env.AZURE_STORAGE_ACCOUNT="$SA" \
  --set podLabels."azure\.workload\.identity/use"=true \
  --set serviceAccount.annotations."azure\.workload\.identity/client-id"="$CLIENT_ID" --wait
helm upgrade --install retrain "$CHART" -n zero2ai -f ../../stage-2-cloud-ready/retrain/values.yaml \
  --set image.repository="$ACR/retrain" --set image.tag=ch13 --wait
kubectl -n zero2ai create job retrain-now --from=cronjob/retrain
kubectl -n zero2ai logs -f job/retrain-now
```

**Green result:** the job's last line has `"decision": "promoted"` and the model files appear in
the `mlflow` container in the Azure portal.

Clean up: `helm uninstall retrain mlflow -n zero2ai`, then delete the storage account and the identity.
