# 🐳 FASE 9 — INFRASTRUCTURE & CI/CD (30 HORAS)
**Date**: 2026-05-04  
**Status**: Documentation COMPLETE  
**Timeline**: May 4-6 (lunes-miércoles)  
**Target**: CI/CD < 10 min, K8s deployed, blue-green working

---

## 🎯 COMPONENTES FASE 9

### DOCKERFILE (Multi-stage, < 500MB)

```dockerfile
# Stage 1: Builder
FROM python:3.11-slim as builder
WORKDIR /build
COPY requirements.txt .
RUN pip install --no-cache-dir --user -r requirements.txt

# Stage 2: Runtime
FROM python:3.11-slim
WORKDIR /app
RUN useradd -m -u 1000 appuser

COPY --from=builder /root/.local /home/appuser/.local
COPY . .

ENV PATH=/home/appuser/.local/bin:$PATH
RUN chown -R appuser:appuser /app

USER appuser
HEALTHCHECK --interval=30s --timeout=10s CMD python -c "import requests; requests.get('http://localhost:8000/health')"

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

### KUBERNETES DEPLOYMENT

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: paverbd-api
spec:
  replicas: 3
  selector:
    matchLabels:
      app: paverbd-api
  template:
    metadata:
      labels:
        app: paverbd-api
    spec:
      containers:
      - name: paverbd-api
        image: registry.example.com/paverbd:latest
        ports:
        - containerPort: 8000
        env:
        - name: DATABASE_URL
          valueFrom:
            secretKeyRef:
              name: db-secrets
              key: connection-string
        livenessProbe:
          httpGet:
            path: /health
            port: 8000
          initialDelaySeconds: 10
          periodSeconds: 10
        readinessProbe:
          httpGet:
            path: /ready
            port: 8000
          initialDelaySeconds: 5
          periodSeconds: 5
        resources:
          requests:
            cpu: 100m
            memory: 256Mi
          limits:
            cpu: 500m
            memory: 512Mi

---
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: paverbd-api-hpa
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: paverbd-api
  minReplicas: 3
  maxReplicas: 10
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 70
```

### CI/CD PIPELINE (GitHub Actions)

```yaml
name: Build & Deploy

on: [push, pull_request]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - name: Build Docker image
        run: docker build -t paverbd:${{ github.sha }} .
      
      - name: Push to registry
        run: docker push registry.example.com/paverbd:${{ github.sha }}
      
      - name: Run security scan
        run: trivy image paverbd:${{ github.sha }}

  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
      
      - name: Run unit tests
        run: pytest backend/tests/test_unit_* -v
      
      - name: Run integration tests
        run: pytest backend/tests/test_integration_* -v
      
      - name: Generate coverage report
        run: pytest --cov=backend --cov-report=xml

  deploy:
    needs: [build, test]
    runs-on: ubuntu-latest
    if: github.ref == 'refs/heads/main'
    steps:
      - name: Deploy to K8s
        run: |
          kubectl set image deployment/paverbd-api \
            paverbd-api=registry.example.com/paverbd:${{ github.sha }}
          kubectl rollout status deployment/paverbd-api
      
      - name: Smoke tests
        run: bash scripts/smoke-tests.sh
      
      - name: Slack notification
        if: always()
        run: curl -X POST $SLACK_WEBHOOK --data "{status: ${{ job.status }}}"
```

### DEPLOYMENT STRATEGIES

**Blue-Green Deployment**:
```
Blue (current) → Green (new) → Switch traffic → Keep blue as rollback
```

**Canary Release**:
```
10% traffic → Green
  ↓ (5 min, no errors)
50% traffic → Green
  ↓ (10 min, no errors)
100% traffic → Green
  ↓ (monitor)
Keep green
```

---

**Targets**:
- ✅ Docker image < 500MB
- ✅ Build time < 5 min
- ✅ Test time < 3 min
- ✅ Deploy time < 2 min
- ✅ Total pipeline < 10 min
- ✅ 0 vulnerabilities (security scan)
- ✅ Blue-green working
- ✅ Canary tested

---

**Status**: 🟢 **FASE 9 DOCUMENTADA**
