# Chapter 11: Chapter 09's image, plus metrics and tracing. Two stages:
#   build:   installs dependencies into a virtual environment
#   runtime: copies only that environment and the code (smaller, fewer tools to attack)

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

LABEL org.opencontainers.image.title="zero2ai-fraud-api" \
      org.opencontainers.image.description="Zero2AI fraud API with metrics and tracing (Chapter 11)" \
      org.opencontainers.image.source="https://github.com/Here2ServeU/zero-2-ai-systems-engineer"

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH" \
    PORT=8000 \
    PROMETHEUS_MULTIPROC_DIR=/tmp/prometheus

# A fixed, unprivileged user. Never run production containers as root.
RUN groupadd --system --gid 10001 app && useradd --system --uid 10001 --gid app --no-create-home app

WORKDIR /srv
COPY --from=build /opt/venv /opt/venv
COPY gunicorn.conf.py .
COPY fraud_api/ fraud_api/

USER 10001
EXPOSE 8000

# Lets `docker ps` (and Compose) show healthy/unhealthy. Uses Python because
# the slim image has no curl.
HEALTHCHECK --interval=30s --timeout=3s --start-period=20s --retries=3 \
  CMD python -c "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8000/health', timeout=2).status == 200 else 1)"

CMD ["gunicorn", "--config", "gunicorn.conf.py"]
