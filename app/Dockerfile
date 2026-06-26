# syntax=docker/dockerfile:1

# ---------- Stage 1: build wheels ----------
FROM python:3.12-slim AS builder

# CodeBuild passes the CodeArtifact-authenticated index URL here.
ARG PIP_INDEX_URL=https://pypi.org/simple
ENV PIP_INDEX_URL=${PIP_INDEX_URL}

WORKDIR /build
COPY requirements.txt .

# Pre-download all deps as wheels so the final stage installs offline & fast.
RUN pip install --no-cache-dir --upgrade pip \
 && pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt

# ---------- Stage 2: minimal runtime ----------
FROM python:3.12-slim AS runtime

# Build metadata baked into the image. CodeBuild sets BUILD_VERSION to the git
# commit SHA — the same value used as the immutable ECR tag.
ARG BUILD_VERSION=local-dev
ENV BUILD_VERSION=${BUILD_VERSION} \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1

# Run as a non-root user. FinCorp security baseline: no containers run as root.
RUN useradd --create-home --uid 10001 appuser
WORKDIR /home/appuser/app

# Install from the locally built wheels only — no network needed at this stage.
COPY --from=builder /wheels /wheels
COPY requirements.txt .
RUN pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt \
 && rm -rf /wheels

COPY main.py .

USER appuser
EXPOSE 8000

# Liveness check baked into the image itself.
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request,sys; sys.exit(0 if urllib.request.urlopen('http://127.0.0.1:8000/healthz').status==200 else 1)"

CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
