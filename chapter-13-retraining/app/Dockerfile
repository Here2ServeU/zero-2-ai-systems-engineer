# Chapter 13: the weather station. One run per CronJob tick: check drift,
# retrain if the world changed, promote only through the gates, then exit.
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

LABEL org.opencontainers.image.title="zero2ai-retrain" \
      org.opencontainers.image.description="Zero2AI drift check and retraining job (Chapter 13)" \
      org.opencontainers.image.source="https://github.com/Here2ServeU/zero-2-ai-systems-engineer"
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PATH="/opt/venv/bin:$PATH" \
    HOME=/tmp MLFLOW_DISABLE_TELEMETRY=true DO_NOT_TRACK=true
RUN groupadd --system --gid 10001 app && useradd --system --uid 10001 --gid app --no-create-home app
WORKDIR /srv
COPY --from=build /opt/venv /opt/venv
COPY retrain/ retrain/
USER 10001
# MLFLOW_TRACKING_URI must point at the MLflow server (compose: http://mlflow:5000).
CMD ["python", "-m", "retrain.pipeline"]
