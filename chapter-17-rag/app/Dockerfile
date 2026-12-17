# Chapter 17: the library (RAG). The index is built HERE, at image build time:
# every copy of the app gets exactly the same catalogue, tied to this image's code.
FROM python:3.15-slim AS build
ARG EMBEDDER=hashing
ENV PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"
COPY requirements.txt requirements-fastembed.txt ./
RUN pip install -r requirements.txt \
 && if [ "$EMBEDDER" = "fastembed" ]; then pip install -r requirements-fastembed.txt; fi
WORKDIR /srv
COPY rag/ rag/
COPY corpus/ corpus/
RUN mkdir -p /srv/models \
 && EMBEDDER="$EMBEDDER" FASTEMBED_CACHE_PATH=/srv/models python -m rag.index build corpus index

FROM python:3.15-slim AS runtime
# Take Debian's security fixes now; the base image is often rebuilt days later.
RUN apt-get update \
 && apt-get upgrade -y --no-install-recommends \
 && rm -rf /var/lib/apt/lists/*

LABEL org.opencontainers.image.title="zero2ai-rag-api" \
      org.opencontainers.image.description="Zero2AI library: answers from the bank's policies (Chapter 17)" \
      org.opencontainers.image.source="https://github.com/Here2ServeU/zero-2-ai-systems-engineer"
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PATH="/opt/venv/bin:$PATH" \
    INDEX_DIR=/srv/index FASTEMBED_CACHE_PATH=/srv/models HF_HUB_OFFLINE=1
RUN groupadd --system --gid 10001 app && useradd --system --uid 10001 --gid app --no-create-home app \
 && mkdir -p /srv/models
WORKDIR /srv
COPY --from=build /opt/venv /opt/venv
COPY --from=build /srv/index index/
COPY --from=build /srv/models models/
COPY gunicorn.conf.py ./
COPY rag/ rag/
USER 10001
EXPOSE 8000
CMD ["gunicorn", "-c", "gunicorn.conf.py", "rag.api:main()"]
