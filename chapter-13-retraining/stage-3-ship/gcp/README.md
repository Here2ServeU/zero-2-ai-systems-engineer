# Stage 3 (Google Cloud alternative): the weather station on GKE

Same chart, same values. Images go to Artifact Registry, model files to a Cloud Storage bucket,
and MLflow gets permission through Workload Identity (no key files).

| Idea | AWS (main path) | Google Cloud |
|---|---|---|
| Images | ECR | Artifact Registry from Chapter 10's GCP stage |
| Model files | S3, `s3://<bucket>/artifacts` | Cloud Storage, `gs://<bucket>/artifacts` |
| MLflow's permission to write them | EKS Pod Identity on service account `mlflow` | Workload Identity: Kubernetes SA `zero2ai/mlflow` gets `roles/storage.objectUser` on the bucket |
| Registry database (Stage 4) | RDS for PostgreSQL | Cloud SQL for PostgreSQL (private IP) |
| Secret with the connection string | Secrets Manager + External Secrets | Secret Manager + External Secrets (`provider: gcpsm`) |
| Managed alternative | SageMaker Model Registry + Pipelines | Vertex AI Model Registry + Vertex AI Pipelines |

```bash
PROJECT_ID=$(gcloud config get-value project); REGION=us-central1
BUCKET="zero2ai-mlflow-$PROJECT_ID"

# 1. Bucket for model files; only the mlflow service account may use it.
gcloud storage buckets create "gs://$BUCKET" --location="$REGION" --uniform-bucket-level-access --public-access-prevention
PROJECT_NUMBER=$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')
gcloud storage buckets add-iam-policy-binding "gs://$BUCKET" --role=roles/storage.objectUser \
  --member="principal://iam.googleapis.com/projects/$PROJECT_NUMBER/locations/global/workloadIdentityPools/$PROJECT_ID.svc.id.goog/subject/ns/zero2ai/sa/mlflow"

# 2. Images (the MLflow image needs google-cloud-storage: add it to mlflow-server/requirements.txt for this path).
AR=$(terraform -chdir=../../../chapter-10-kubernetes/stage-3-ship/gcp output -raw registry)
gcloud auth configure-docker "${AR%%/*}" --quiet
docker buildx build --platform linux/amd64 -t "$AR/mlflow:ch13" --push ../../mlflow-server
docker buildx build --platform linux/amd64 -t "$AR/retrain:ch13" --push ../../app

# 3. The same two releases as on AWS.
CHART=../../../chapter-10-kubernetes/helm/zero2ai-app
helm upgrade --install mlflow "$CHART" -n zero2ai -f ../../stage-2-cloud-ready/mlflow/values.yaml \
  --set image.repository="$AR/mlflow" --set image.tag=ch13 \
  --set env.MLFLOW_ARTIFACTS_DESTINATION="gs://$BUCKET/artifacts" --wait
helm upgrade --install retrain "$CHART" -n zero2ai -f ../../stage-2-cloud-ready/retrain/values.yaml \
  --set image.repository="$AR/retrain" --set image.tag=ch13 --wait
kubectl -n zero2ai create job retrain-now --from=cronjob/retrain
kubectl -n zero2ai logs -f job/retrain-now
```

**Green result:** the job's last line has `"decision": "promoted"` and
`gcloud storage ls -r gs://$BUCKET/artifacts | head` lists the model files.

Clean up: `helm uninstall retrain mlflow -n zero2ai`, then `gcloud storage rm -r gs://$BUCKET`.
