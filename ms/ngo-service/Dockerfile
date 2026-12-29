# STAGE BUILD
FROM python:3.13-slim AS builder

ENV PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /build

COPY requirements.txt .

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential perl-base \
    && rm -rf /var/lib/apt/lists/*

RUN python -m venv /opt/venv \
    && /opt/venv/bin/pip install -r requirements.txt \
    && /opt/venv/bin/pip uninstall -y pip

#STAGE RUN
FROM python:3.13-slim AS runtime

ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

RUN apt-get update \
    && apt-get upgrade -y --no-install-recommends curl perl-base \
    && rm -rf /var/lib/apt/lists/* \
    && python -m pip uninstall -y pip

COPY --from=builder /opt/venv /opt/venv
COPY app.py .

RUN useradd -u 8888 ngo-service && chown -R ngo-service:ngo-service /app

USER ngo-service

EXPOSE 8081

#HEALTHCHECK --interval=15s --timeout=5s --start-period=10s --retries=3 \
#    CMD ["curl", "-f", "http://localhost:8081/health"]

CMD ["gunicorn", "--bind", "0.0.0.0:8081", "app:app"]