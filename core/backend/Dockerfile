# PaverOS Backend - FastAPI Production Container
# Multi-stage build for optimization
# Target size: <500 MB

FROM python:3.11-slim-bullseye AS base

WORKDIR /app

# Install system dependencies (ODBC for SQL Server connection)
RUN apt-get update && apt-get install -y --no-install-recommends \
    libodbc1 \
    odbcinst1debian2 \
    unixodbc-dev \
    wget \
    && rm -rf /var/lib/apt/lists/*

# Create non-root user for security
RUN useradd -m -u 1000 appuser

# Copy requirements and install Python dependencies to user directory
COPY requirements.txt .
RUN pip install --no-cache-dir --user -r requirements.txt

# ─── Final Stage ───
FROM python:3.11-slim-bullseye

WORKDIR /app

# Install only runtime dependencies (no build tools)
RUN apt-get update && apt-get install -y --no-install-recommends \
    libodbc1 \
    odbcinst1debian2 \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Copy installed Python packages from builder
COPY --from=base /root/.local /home/appuser/.local
ENV PATH=/home/appuser/.local/bin:$PATH \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1

# Copy application code
COPY app/ ./app/
COPY .env.production ./.env

# Security: non-root user
RUN useradd -m -u 1000 appuser && chown -R appuser:appuser /app
USER appuser

# Health check endpoint
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD curl -f http://localhost:8012/health || exit 1

# Expose API port
EXPOSE 8012

# Startup command
# Workers: Adjust based on replica role (primary = 4, secondary = 2)
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8012", "--workers", "4"]
