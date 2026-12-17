# Chapter 18: the open-for-business sign (the assistant's public front door).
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

LABEL org.opencontainers.image.title="zero2ai-frontdoor" \
      org.opencontainers.image.description="Zero2AI assistant front door (Chapter 18)" \
      org.opencontainers.image.source="https://github.com/Here2ServeU/zero-2-ai-systems-engineer"
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PATH="/opt/venv/bin:$PATH"
RUN groupadd --system --gid 10001 app && useradd --system --uid 10001 --gid app --no-create-home app
WORKDIR /srv
COPY --from=build /opt/venv /opt/venv
COPY gunicorn.conf.py ./
COPY frontdoor/ frontdoor/
USER 10001
EXPOSE 8000
CMD ["gunicorn", "-c", "gunicorn.conf.py", "frontdoor.api:main()"]
