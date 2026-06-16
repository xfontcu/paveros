# TIER 2 - Quick Start Guide
**PaverOS Docker Containerization**  
**Date:** 2026-06-16  
**Status:** Phase 1 (Backend Containerization) Ready to Start

---

## Prerequisites

### System Requirements
- Docker Desktop for Windows (with WSL 2 backend) OR Docker Engine on Linux
- Docker Compose 2.0+
- Git
- OpenSSL (for certificate generation)
- 8+ GB RAM available
- 50+ GB disk space for volumes

### Verification
```bash
docker --version
# Expected: Docker version 24.0+

docker-compose --version
# Expected: Docker Compose version 2.20+

git --version
# Expected: git version 2.40+
```

---

## Phase 1: Backend Containerization (Week 1-2)

### Step 1: Prepare Backend Code

**Location:** `F:\PaverOS\GrupoPaver\core\backend\`

1. Verify `requirements.txt` is up-to-date
```bash
cd F:\PaverOS\GrupoPaver\core\backend
pip list > current_packages.txt
# Compare with requirements.txt
```

2. Create `.env.production` (from .env.example)
```bash
cp .env.production.example .env.production
# Edit .env.production with actual DB connection details
```

3. Validate configuration
```bash
python -m py_compile app/main.py
# Should complete without errors
```

### Step 2: Build Backend Docker Image

```bash
cd F:\PaverOS\GrupoPaver\core\backend

# Build image
docker build -t paverios-backend:latest .

# Expected output:
# ...
# Successfully tagged paverios-backend:latest

# Check image size
docker images paverios-backend:latest
# Should be <500 MB
```

### Step 3: Test Backend Container Locally

```bash
# Run with .env.production
docker run -d \
  --name test-backend \
  -p 8012:8012 \
  --env-file .env.production \
  paverios-backend:latest

# Wait 5 seconds for startup
sleep 5

# Test health endpoint
curl http://localhost:8012/health
# Expected: HTTP 200 with JSON response

# Check logs
docker logs test-backend
# Should show: "Uvicorn running on 0.0.0.0:8012"

# Cleanup
docker stop test-backend
docker rm test-backend
```

### Step 4: Validate Health Check

Health check endpoint should return:
```json
{
  "status": "healthy",
  "timestamp": "2026-06-16T15:30:45Z",
  "database": true,
  "workers": true,
  "uptime_seconds": 2.5
}
```

If health check fails:
1. Check logs: `docker logs test-backend`
2. Verify DB connection string in .env.production
3. Ensure SQL Server is accessible from container (network issues)

---

## Phase 2: Frontend Containerization (Week 3)

### Step 1: Prepare Frontend Code

**Location:** `F:\PaverOS\GrupoPaver\core\frontend\`

1. Verify `package.json` and dependencies
```bash
cd F:\PaverOS\GrupoPaver\core\frontend
npm ci --dry-run
# Should complete without errors
```

2. Build static assets
```bash
npm run build
# Should create ./dist directory
```

3. Validate nginx config
```bash
docker run --rm -v $(pwd):/app:ro nginx:alpine \
  nginx -t -c /app/nginx.conf
# Expected: "configuration file test is successful"
```

### Step 2: Build Frontend Docker Image

```bash
cd F:\PaverOS\GrupoPaver\core\frontend

docker build -t paverios-frontend:latest .
# Expected output:
# Successfully tagged paverios-frontend:latest

# Check image size
docker images paverios-frontend:latest
# Should be <150 MB
```

### Step 3: Test Frontend Container

```bash
docker run -d \
  --name test-frontend \
  -p 3001:80 \
  paverios-frontend:latest

# Wait for startup
sleep 3

# Test health
curl -I http://localhost:3001/
# Expected: HTTP 200

# Cleanup
docker stop test-frontend
docker rm test-frontend
```

---

## Phase 3: Docker Compose (Week 4)

### Step 1: Create Environment File

```bash
cd F:\PaverOS\GrupoPaver

# Copy from template
cp .env.example .env

# Edit .env with actual values
# IMPORTANT: Set DB_PASSWORD, GRAFANA_PASSWORD, JWT_SECRET_KEY
```

### Step 2: Generate TLS Certificates (Self-signed for dev)

```bash
cd F:\PaverOS\GrupoPaver\certs

# Generate self-signed certificate (valid for 365 days)
openssl req -x509 -newkey rsa:2048 -keyout key.pem -out cert.pem -days 365 -nodes \
  -subj "/C=ES/ST=Madrid/L=Madrid/O=Paver/CN=paverios.example.com"

# Verify
ls -la cert.pem key.pem
# Both files should exist and be readable
```

### Step 3: Start Full Stack

```bash
cd F:\PaverOS\GrupoPaver

# Start all services
docker-compose up -d

# Wait for services to stabilize (30-60 seconds)
sleep 30

# Check status
docker-compose ps
# Expected output (all should be "Up"):
# NAME                          STATUS
# paverios-lb-primary           Up
# paverios-backend-1            Up
# paverios-backend-2            Up
# paverios-backend-3            Up
# paverios-frontend-1           Up
# paverios-frontend-2           Up
# paverios-db                   Up
# paverios-prometheus           Up
# paverios-grafana              Up
# paverios-node-exporter        Up
```

### Step 4: Verify Service Health

```bash
# Health check endpoint (via LB)
curl -k https://localhost/health
# Expected: HTTP 200 (ignore SSL warning for self-signed)

# Backend API
curl -k https://localhost/api/health
# Expected: HTTP 200 with backend status

# Frontend
curl -k https://localhost/
# Expected: HTTP 200 with HTML content

# Prometheus
curl http://localhost:9090/-/healthy
# Expected: HTTP 200

# Grafana
curl http://localhost:3000/api/health
# Expected: HTTP 200
```

### Step 5: Monitor Startup Logs

```bash
# Follow logs in real-time
docker-compose logs -f backend1 backend2 backend3

# Specific service
docker-compose logs -f lb-primary

# All services
docker-compose logs
```

---

## Phase 4: Load Balancer Validation (Week 5)

### Step 1: Test Load Balancing

```bash
# Backend 1 health
curl -k https://localhost/api/health -H "Host: backend1" 2>/dev/null | jq .

# Backend 2 health
curl -k https://localhost/api/health -H "Host: backend2" 2>/dev/null | jq .

# Backend 3 health
curl -k https://localhost/api/health -H "Host: backend3" 2>/dev/null | jq .

# All should return HTTP 200
```

### Step 2: Simulate Replica Failure

```bash
# Stop backend2
docker-compose stop backend2

# Wait 30 seconds for health check to detect failure
sleep 30

# Test - should still work (routed to backend1 or backend3)
curl -k https://localhost/api/health

# Restart backend2
docker-compose start backend2

# Verify all healthy again
docker-compose ps
```

### Step 3: Load Test

```bash
# Install ab (Apache Bench) if not present
# On Windows: Download from https://httpd.apache.org/download.cgi

# Simple load test (100 requests, 10 concurrent)
ab -n 100 -c 10 -k https://localhost/api/health

# Results should show:
# - Requests per second: >100
# - Time per request: <50ms
# - Failed requests: 0
```

---

## Phase 5: CI/CD Pipeline Setup (Week 6-7)

### Step 1: Configure GitLab CI

1. Create `.gitlab-ci.yml` in project root
```bash
cd F:\PaverOS\GrupoPaver
# File already created from template
```

2. Configure GitLab Runner
```bash
# Install GitLab Runner
# https://docs.gitlab.com/runner/install/windows.html

# Register runner
gitlab-runner register \
  --url https://gitlab.example.com/ \
  --registration-token YOUR_TOKEN \
  --executor docker \
  --docker-image docker:latest \
  --docker-privileged

# Start runner
gitlab-runner run
```

### Step 2: Test Pipeline Locally (Optional)

```bash
# Install gitlab-runner locally
gitlab-runner exec docker build:backend

# Should show build progress and succeed
```

### Step 3: Configure Container Registry

```bash
# For GitLab Container Registry:
# 1. Navigate to: Settings > CI/CD > Container Registry
# 2. Enable container registry
# 3. Get access token from: Settings > Access Tokens
# 4. Configure in CI/CD variables (Settings > CI/CD > Variables):
#    - CI_REGISTRY_USER
#    - CI_REGISTRY_PASSWORD
```

---

## Troubleshooting

### Backend won't start

**Symptom:** `docker-compose logs backend1` shows errors

**Solution:**
1. Check database connectivity:
```bash
docker-compose exec backend1 python -c \
  "import pyodbc; pyodbc.connect('Driver={ODBC Driver 17 for SQL Server};Server=PAVER-TEC-6;Database=PaverBD;UID=sa;PWD=...').close()"
```

2. Verify environment variables:
```bash
docker-compose config | grep DB_
```

3. Check .env file exists and is readable:
```bash
ls -la F:\PaverOS\GrupoPaver\.env
```

### Frontend shows 502 Bad Gateway

**Symptom:** `curl https://localhost/` returns 502

**Solution:**
1. Check nginx LB logs:
```bash
docker-compose logs lb-primary
```

2. Verify frontend replicas are healthy:
```bash
docker-compose ps frontend1 frontend2
```

3. Restart frontend:
```bash
docker-compose restart frontend1 frontend2
```

### SSL certificate warnings

**Symptom:** `curl: (60) SSL certificate problem`

**Solution:** Use `-k` flag to ignore self-signed cert warnings (dev only)
```bash
curl -k https://localhost/
```

For production, use valid CA-signed certificates.

### Container runs out of memory

**Symptom:** `docker-compose logs backend1` shows OOM kill

**Solution:**
1. Check resource limits in docker-compose.yml
2. Increase limits:
```yaml
deploy:
  resources:
    limits:
      memory: 3G  # Increase from 2G
```

3. Restart:
```bash
docker-compose down
docker-compose up -d
```

### Database connection pool exhausted

**Symptom:** "Connection pool is full" in logs

**Solution:**
1. Check active connections:
```sql
SELECT COUNT(*) FROM sys.dm_exec_sessions WHERE status = 'running'
```

2. Increase pool size in backend config:
```python
SQLALCHEMY_POOL_SIZE = 30  # Increase from 20
```

3. Redeploy:
```bash
docker-compose restart backend1 backend2 backend3
```

---

## Common Commands

### View all logs
```bash
docker-compose logs -f
# Or specific service:
docker-compose logs -f backend1
```

### Stop all services
```bash
docker-compose stop
```

### Start all services
```bash
docker-compose start
```

### Rebuild images (after code changes)
```bash
docker-compose build --no-cache
docker-compose up -d
```

### Connect to running container
```bash
docker-compose exec backend1 bash
docker-compose exec db sqlcmd -S localhost -U sa -P $SA_PASSWORD
```

### View resource usage
```bash
docker stats
```

### Clean up (WARNING: deletes all containers and volumes)
```bash
docker-compose down -v
```

---

## Next Steps

1. **Week 1:** Complete Phase 1 (Backend Dockerfile + testing)
2. **Week 2:** Complete Phase 2 (Frontend Dockerfile + testing)
3. **Week 3:** Complete Phase 3 (docker-compose orchestration)
4. **Week 4:** Complete Phase 4 (Load balancer + scaling)
5. **Week 5:** Complete Phase 5 (CI/CD pipeline)
6. **Week 6-8:** Testing, validation, IATF compliance verification

---

## Support & Questions

For issues or questions:
1. Check logs: `docker-compose logs -f [service]`
2. Review main architecture document: `docs/TIER2_ARCHITECTURE_DESIGN_2026_06_16.md`
3. Contact DevOps team: devops@paver.es

---

**Document Version:** 1.0  
**Last Updated:** 2026-06-16  
**Next Review:** 2026-06-23 (Phase 1 Checkpoint)
