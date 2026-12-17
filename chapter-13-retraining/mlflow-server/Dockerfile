# The MLflow tracking server and model registry, same image on the laptop and in the cloud.
# No keys inside: on the laptop compose passes MinIO settings; on EKS the
# "mlflow" service account gets S3 access through Pod Identity.
FROM python:3.15-slim AS build
ENV PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"
COPY requirements.txt .
RUN pip install -r requirements.txt

FROM python:3.15-slim AS runtime
# Take Debian's security fixes now; the base image is often rebuilt days later.
RUN apt-get update \
 && apt-get upgrade -y --no-install-recommends \
 && rm -rf /var/lib/apt/lists/*

LABEL org.opencontainers.image.title="zero2ai-mlflow" \
      org.opencontainers.image.description="MLflow tracking server + model registry (Chapter 13)" \
      org.opencontainers.image.source="https://github.com/Here2ServeU/zero-2-ai-systems-engineer"
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PATH="/opt/venv/bin:$PATH" HOME=/tmp \
    MLFLOW_DISABLE_TELEMETRY=true DO_NOT_TRACK=true GIT_PYTHON_REFRESH=quiet
RUN groupadd --system --gid 10001 app && useradd --system --uid 10001 --gid app --no-create-home app \
 && mkdir -p /data /mlartifacts && chown app:app /data /mlartifacts
COPY --from=build /opt/venv /opt/venv
WORKDIR /data
USER 10001
EXPOSE 5000
# Where runs, the registry and model files live comes from the environment:
#   MLFLOW_BACKEND_STORE_URI   (PostgreSQL)   MLFLOW_ARTIFACTS_DESTINATION   (s3://bucket/path)
# --allowed-hosts: only answer to these Host names (blocks DNS-rebinding tricks).
CMD ["sh", "-c", "exec mlflow server --host 0.0.0.0 --port 5000 --workers 2 --serve-artifacts --allowed-hosts \"${MLFLOW_ALLOWED_HOSTS:-localhost,localhost:*,127.0.0.1:*}\""]
