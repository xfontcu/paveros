# TIER 2 - Architecture Modernization
**PaverOS/PaverBD Docker Containerization & CI/CD**

**Status:** Strategic Design Complete (2026-06-16)  
**Target Completion:** 2026-08-11 (8 weeks)  
**Owner:** Architecture & DevOps Team

---

## Overview

TIER 2 modernizes PaverOS from bare-metal Windows to a containerized, CI/CD-automated, scalable architecture:

```
BEFORE (Current)           AFTER (TIER 2 Target)
─────────────────────      ──────────────────────────────
Windows 11 Pro         →    Docker Compose Stack
├─ Backend: 8012            ├─ Nginx LB (443/80)
├─ Frontend: 3001           ├─ Backend x3 (8012)
└─ SQL Server: 1433         ├─ Frontend x2 (80)
                            ├─ Prometheus (9090)
                            └─ Grafana (3000)

Manual deployment      →    Automated CI/CD
Manual monitoring      →    Real-time dashboards
Single replica         →    3+ replicas with load balancing
Zero observability     →    329 metrics tracked
```

---

## Documents & Files

### Strategic Planning
- **`docs/TIER2_ARCHITECTURE_DESIGN_2026_06_16.md`** (125+ pages)
  - Complete architecture blueprint
  - Current state analysis
  - Target architecture with ASCII diagrams
  - Container specifications (Dockerfiles, resource limits)
  - CI/CD pipeline templates (GitLab + Jenkins)
  - Load balancer configuration (Nginx with TLS)
  - Implementation roadmap (7 phases, week-by-week)
  - Risk assessment & mitigation (10 identified risks)
  - IATF compliance preservation
  - Success metrics & monitoring

- **`TIER2_IMPLEMENTATION_SUMMARY.md`** (Quick Reference)
  - Executive summary
  - Key deliverables
  - Timeline overview
  - Resource requirements
  - Success criteria
  - Next steps for kickoff

- **`TIER2_QUICKSTART_GUIDE.md`** (Step-by-Step)
  - Phase-by-phase implementation guide
  - Hands-on instructions (with code examples)
  - Docker commands
  - Troubleshooting guide
  - Common commands reference

### Container & Orchestration
- **`core/backend/Dockerfile`** (NEW)
  - Multi-stage build (base → final)
  - Python 3.11 slim image
  - ODBC dependencies for SQL Server
  - Non-root user (appuser:1000)
  - Health check endpoint
  - <500 MB size target

- **`core/frontend/Dockerfile`** (Existing, Validated)
  - Node 20 Alpine builder → Nginx Alpine runtime
  - Static asset serving
  - Gzip compression
  - Non-root nginx user
  - <150 MB size target

- **`docker-compose.yml`** (NEW)
  - 8 services: LB, 3x backend, 2x frontend, DB, Prometheus, Grafana
  - Health checks (30s interval, 3 retries)
  - Resource limits (CPU/memory)
  - Auto-restart policies
  - Volume management (SQL, Prometheus, Grafana)
  - Logging to json-file (10MB rotation)

### Configuration
- **`config/nginx/nginx.conf`** (NEW)
  - Enterprise-grade load balancer
  - TLS 1.2/1.3 with modern ciphers
  - Rate limiting (100 req/s general, 5 req/min login)
  - Health checks & auto-failover
  - Connection pooling (keepalive)
  - Gzip compression (level 6)
  - Security headers (HSTS, CSP, X-Frame-Options)
  - WebSocket support

- **`config/prometheus/prometheus.yml`** (NEW)
  - Scrape jobs: backend, frontend, nginx, sqlserver, node-exporter
  - 30-day retention
  - External labels for cluster identification

- **`.env.example`** (NEW)
  - Environment variables template
  - DB credentials, JWT secret, Grafana password
  - Feature flags (Ollama, logging)
  - SMTP/Slack settings

### CI/CD (Included in Design Doc)
- **GitLab CI** (`.gitlab-ci.yml` snippet)
  - Build: Docker image push to registry
  - Test: pytest (backend), Jest (frontend), integration tests
  - Security: Semgrep SAST, Trivy container scan
  - Deploy: Staging (manual), Production blue-green (manual)

- **Jenkins** (`Jenkinsfile` snippet)
  - Groovy pipeline
  - Kubernetes pod agents
  - Parallel builds/tests
  - Container vulnerability scanning

---

## Key Features

### Architecture
- **Load Balancing:** Nginx with health checks, least_conn algorithm
- **Scaling:** 3+ backend replicas, horizontal auto-scale ready
- **Resilience:** Health checks every 30s, auto-failover on unhealthy replica
- **Zero Downtime:** Blue-green deployment strategy
- **Observability:** Prometheus metrics + Grafana dashboards

### Security
- **TLS 1.2/1.3:** Modern ciphers (ECDHE, ChaCha20-Poly1305)
- **Rate Limiting:** 100 req/s general, 5 req/min login
- **Non-root:** All containers run as unprivileged users
- **Network Isolation:** Internal bridge network (172.20.0.0/16)
- **Security Headers:** HSTS, X-Frame-Options, CSP, X-Content-Type-Options

### Compliance
- **IATF 16949:** 576 RLS policies preserved, audit trail uninterrupted
- **Change Management:** Git history + CI/CD logs provide full traceability
- **Disaster Recovery:** Existing RTO/RPO targets maintained
- **Data Retention:** Prometheus 30-day retention, full audit logs

### Performance
- **API Latency:** <100ms p50, <500ms p99 targets
- **Throughput:** 100+ req/s per backend replica
- **Build Time:** <5 min backend, <2 min frontend
- **Startup Time:** <30 sec full stack

---

## Implementation Roadmap

| Phase | Week | Duration | Focus | Deliverable |
|-------|------|----------|-------|-------------|
| **1** | 1-2 | 8 days | Backend Dockerfile | Docker image (<500MB), health check |
| **2** | 3 | 5 days | Frontend Dockerfile | Docker image (<150MB), Nginx config |
| **3** | 4 | 8 days | docker-compose.yml | All 8 services running locally |
| **4** | 5 | 8 days | Nginx LB + scaling | Load test report, failover drill |
| **5** | 6-7 | 10 days | CI/CD pipeline | .gitlab-ci.yml, auto tests, registry |
| **6** | 8 | 8 days | Testing & validation | Integration tests, IATF re-verify |
| **7** | 9+ | TBD | Production migration | Blue-green cutover, monitoring |

---

## Success Criteria

### Build Metrics
- Backend image: <500 MB ✅ Target set
- Frontend image: <150 MB ✅ Target set
- Build time: <5 min (backend), <2 min (frontend) ✅ Target set

### Runtime Metrics
- Startup time: <30 sec (full stack) ✅ Target set
- Health check: 100% pass rate ✅ Target set
- API latency p50: <100 ms ✅ Target set
- API latency p99: <500 ms ✅ Target set

### Deployment Metrics
- CI/CD success rate: >95% ✅ Target set
- MTTR: <10 minutes ✅ Target set
- Zero-downtime deployment: 100% ✅ Target set
- Change failure rate: <15% ✅ Target set

---

## Getting Started

### Quick Start (Phase 1)
```bash
cd F:\PaverOS\GrupoPaver\core\backend

# Build image
docker build -t paverios-backend:latest .

# Test locally
docker run -d --name test-backend \
  -p 8012:8012 \
  --env-file .env.production \
  paverios-backend:latest

# Verify
curl http://localhost:8012/health
# Should return HTTP 200 with status JSON
```

### Full Stack (Phase 3+)
```bash
cd F:\PaverOS\GrupoPaver

# Copy environment template
cp .env.example .env
# Edit .env with actual values

# Start all services
docker-compose up -d

# Verify
docker-compose ps
curl -k https://localhost/health
```

For detailed instructions, see **`TIER2_QUICKSTART_GUIDE.md`**

---

## Before You Start

### Questions for Approval
Review and answer these 10 questions before Phase 1 kickoff (2026-06-23):

1. **CI/CD Platform?** GitLab CI (recommended) or Jenkins?
2. **Container Registry?** GitLab Container Registry (recommended) or DockerHub?
3. **Database Strategy?** Keep SQL Server on-prem (recommended) or containerize?
4. **Load Balancer?** Nginx (recommended) or HAProxy?
5. **Kubernetes?** Now (add 4 weeks) or later (TIER 3)?
6. **TLS Certificates?** Let's Encrypt (recommended) or corporate CA?
7. **Monitoring Stack?** Prometheus + Grafana (recommended) or SaaS?
8. **Timeline?** 8 weeks as proposed or adjust?
9. **Linux Migration?** Now (add 8-12 weeks) or later (TIER 3)?
10. **Resource Allocation?** Dedicated DevOps + QA team?

See **Part 11** of `docs/TIER2_ARCHITECTURE_DESIGN_2026_06_16.md` for details.

### Resource Checklist
- [ ] 1 DevOps Engineer (full-time, 8 weeks)
- [ ] 1 QA Engineer (50% time, 8 weeks)
- [ ] Backend Team (20% time for health check endpoint)
- [ ] Frontend Team (10% time for Vite optimization)
- [ ] 8+ GB RAM on deployment machine
- [ ] 50+ GB disk space for volumes
- [ ] Docker/Docker Compose installed
- [ ] GitLab or Jenkins for CI/CD
- [ ] Git repository with history access

---

## Documentation Map

```
F:/PaverOS/GrupoPaver/
├── docs/
│   └── TIER2_ARCHITECTURE_DESIGN_2026_06_16.md    ← Main blueprint (125+ pages)
│
├── TIER2_README.md                               ← This file
├── TIER2_IMPLEMENTATION_SUMMARY.md               ← Executive summary
├── TIER2_QUICKSTART_GUIDE.md                     ← Step-by-step guide
│
├── docker-compose.yml                            ← Full-stack orchestration
├── .env.example                                  ← Environment template
│
├── core/
│   ├── backend/
│   │   ├── Dockerfile                            ← FastAPI container
│   │   ├── requirements.txt                       ← Dependencies
│   │   └── app/main.py
│   │
│   └── frontend/
│       ├── Dockerfile                            ← React + Nginx container
│       ├── package.json                          ← Dependencies
│       └── index.html
│
├── config/
│   ├── nginx/
│   │   └── nginx.conf                            ← Load balancer config
│   └── prometheus/
│       └── prometheus.yml                        ← Metrics config
│
└── certs/
    ├── cert.pem                                  ← TLS certificate (to generate)
    └── key.pem                                   ← TLS key (to generate)
```

---

## Compliance & Risk

### IATF 16949 Preserved
- ✅ 576 RLS policies maintained
- ✅ Audit trail (dome_core.audit_ledger) uninterrupted
- ✅ Change management (Git + CI/CD logs)
- ✅ Disaster recovery (RTO/RPO targets)
- ✅ Monitoring (329 metrics tracked)

### Risk Mitigation
- **SQL Server on-prem:** Reduces migration risk
- **Health checks:** Auto-detect and recover from failures
- **Rate limiting:** Protects against DDoS
- **Rollback ready:** Previous Docker images retained
- **Blue-green deploy:** Zero-downtime switching

See **Part 6** of `docs/TIER2_ARCHITECTURE_DESIGN_2026_06_16.md` for full risk matrix.

---

## Support & Contact

### Questions?
1. Check `TIER2_QUICKSTART_GUIDE.md` (troubleshooting section)
2. Review `docs/TIER2_ARCHITECTURE_DESIGN_2026_06_16.md` (detailed specs)
3. Contact DevOps team: architecture@paver.es

### Issues?
- Backend won't start? → Check DB connection, see troubleshooting
- Frontend 502? → Check Nginx LB logs, see troubleshooting
- Memory issues? → Increase resource limits in docker-compose.yml

---

## Checklist for Go

Before Phase 1 kickoff, confirm:
- [ ] Team has read `TIER2_ARCHITECTURE_DESIGN_2026_06_16.md` (Sections 1-2)
- [ ] Answers approved for Part 11 questions (10 approval items)
- [ ] Docker Desktop/Engine installed and tested
- [ ] Team allocated (DevOps, QA, Backend, Frontend)
- [ ] Project tracking setup (JIRA/Linear)
- [ ] Daily standup scheduled (9:00 AM)
- [ ] Kickoff meeting scheduled (2026-06-23)
- [ ] Monitoring/logging environment ready
- [ ] Backup of current production taken
- [ ] Go/no-go signed off by CTO/PM

---

## Version History

| Version | Date | Change |
|---------|------|--------|
| 1.0 | 2026-06-16 | Initial strategic design + deliverables |

---

## Next Steps

### Immediate (This Week)
1. Review all documents (start with TIER2_IMPLEMENTATION_SUMMARY.md)
2. Approve Part 11 answers
3. Confirm resource allocation
4. Schedule kickoff meeting

### Week 1 (2026-06-23)
1. Team kickoff & alignment
2. Docker environment setup
3. Phase 1 begins (Backend Dockerfile)
4. Daily standups start

### Week 2-8
Follow implementation roadmap with weekly checkpoints.

---

**Status:** Design Complete, Ready for Implementation  
**Version:** 1.0  
**Last Updated:** 2026-06-16  
**Next Review:** 2026-06-23 (Kickoff + Phase 1 start)
