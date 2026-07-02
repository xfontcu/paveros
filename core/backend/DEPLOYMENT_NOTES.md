# FASE 2 DEPLOYMENT NOTES & RUNBOOK

**Date:** 2026-07-02  
**Status:** READY FOR DEPLOYMENT  
**Target Environment:** STAGING + PRODUCTION  
**Estimated Time:** 30 minutes total  

---

## 🎯 QUICK SUMMARY

**What's being deployed:**
- 6 new API endpoints (dies/stats, wear-status, cost-summary, clone, status-transition, maintenance-plan)
- Critical RLS bug fix (die_number_generator company_id isolation)
- 2 new decorators (rate_limit, log_action)
- 13 Pydantic schemas
- 43+ comprehensive tests

**Risk Level:** LOW
- No database migrations
- All endpoints protected by RLS fail-closed
- Rate limiting prevents abuse
- Audit logging enabled for all actions
- Backward compatible (no breaking changes)

**Rollback Time:** <5 minutes (no DB changes)

---

## 📋 PRE-DEPLOYMENT CHECKLIST

### Code Review
- [ ] Code reviewed by 2+ people (security + architecture)
- [ ] All tests passing (pytest tests/test_dies_phase2.py)
- [ ] No TODO comments
- [ ] No hardcoded values
- [ ] Type hints 100%
- [ ] Docstrings complete

### Database
- [ ] FASE 1 schemas verified (engineering.dies, die_components)
- [ ] dome_audit.audit_log table exists
- [ ] Backup taken (full backup before deployment)
- [ ] No schema migrations needed (no table changes)

### Infrastructure
- [ ] Backend server ready (8012 port available)
- [ ] Database connectivity tested
- [ ] SSL/TLS certificates valid
- [ ] Log rotation configured

### Monitoring
- [ ] Alerts configured for:
  - Rate limit breaches (429 responses)
  - RLS violations (403 responses)
  - Audit log insert failures
  - Endpoint latency >1s
- [ ] Dashboard ready to monitor:
  - Request counts per endpoint
  - Error rates (4xx, 5xx)
  - User activity (per staff_id)

---

## 🚀 DEPLOYMENT PROCEDURE

### Phase 1: Staging Deployment (30 min)

#### Step 1.1: Backup Current State
```bash
# SQL Server backup
BACKUP DATABASE [PaverBD] TO DISK = 'F:\BACKUPS\PaverBD_prePhase2_2026-07-02.bak'
  WITH INIT, COMPRESSION

# Python code backup
tar -czf F:\BACKUPS\backend_prePhase2_2026-07-02.tar.gz \
  F:\PaverOS\GrupoPaver\core\backend\app\

# Time: ~5 min
```

#### Step 1.2: Deploy Files
```bash
# Navigate to backend directory
cd F:\PaverOS\GrupoPaver\core\backend

# Copy new files
cp app\api\routes\dies_phase2.py app\api\routes\
cp app\services\die_number_generator.py app\services\
cp app\middleware\rate_limit.py app\middleware\
cp app\middleware\audit_log.py app\middleware\
cp tests\test_dies_phase2.py tests\

# Time: <1 min
```

#### Step 1.3: Register Router
```python
# Edit app/main.py or app/__init__.py

# ADD THIS IMPORT:
from app.api.routes import dies_phase2

# ADD THIS LINE IN app.include_router() SECTION:
app.include_router(dies_phase2.router, prefix="/api/v1")

# Example context:
#
# from app.api.routes import admin, accounting, dies
# from app.api.routes import dies_phase2  # ← ADD
#
# app.include_router(admin.router)
# app.include_router(accounting.router)
# app.include_router(dies.router)
# app.include_router(dies_phase2.router)  # ← ADD

# Time: <2 min
```

#### Step 1.4: Run Tests
```bash
# Install pytest if needed
pip install pytest pytest-cov

# Run FASE 2 tests
pytest tests/test_dies_phase2.py -v --tb=short

# Expected output:
# test_dies_phase2.py::TestGetDiesStats::test_get_dies_stats_basic PASSED
# test_dies_phase2.py::TestGetDiesStats::test_get_dies_stats_with_status_filter PASSED
# ... (43+ tests)
# ====== 43 passed in X.XXs ======

# Time: ~5 min
```

#### Step 1.5: Start Backend Service
```bash
# Option A: NSSM (Windows Service)
nssm start PaverOS-Backend

# Option B: Manual Python
cd F:\PaverOS\GrupoPaver\core\backend
python -m uvicorn app.main:app --host 127.0.0.1 --port 8012

# Verify startup
curl http://127.0.0.1:8012/health
# Expected: {"status": "healthy"}

# Time: ~3 min
```

#### Step 1.6: Smoke Tests
```bash
# 1. Test authentication
TOKEN="your_jwt_token_here"

# 2. Test GET /dies/stats
curl -H "Authorization: Bearer $TOKEN" \
     http://127.0.0.1:8012/api/v1/dies/stats
# Expected: {"company_id": "...", "active_count": 0, ...}

# 3. Test RLS fail-closed
curl -H "Authorization: Bearer $TOKEN" \
     http://127.0.0.1:8012/api/v1/dies/99999999-9999-9999-9999-999999999999/wear-status
# Expected: 403 Forbidden (NOT 404 — fail-closed)

# 4. Test rate limiting
for i in {1..3}; do
  curl -H "Authorization: Bearer $TOKEN" \
       http://127.0.0.1:8012/api/v1/dies/stats
done
# Expected: Request 1-N OK, request N+1 might be 429 (rate limited)

# 5. Verify audit log populated
SELECT TOP 5 timestamp, email, action, http_status
FROM dome_audit.audit_log
WHERE action LIKE 'DIES%'
ORDER BY timestamp DESC;
# Expected: 5 rows with recent timestamps

# Time: ~5 min
```

---

### Phase 2: Production Deployment (20 min)

**Prerequisite:** Staging passed all smoke tests for 30 minutes

#### Step 2.1: Backup Production DB
```sql
-- On production SQL Server
BACKUP DATABASE [PaverBD] 
TO DISK = 'F:\BACKUPS\PaverBD_preFASE2_production_2026-07-02.bak'
WITH INIT, COMPRESSION, VERIFY_ONLY

-- Verify backup integrity
RESTORE VERIFYONLY FROM DISK = 'F:\BACKUPS\PaverBD_preFASE2_production_2026-07-02.bak'

-- Time: ~10 min
```

#### Step 2.2: Blue-Green Deployment (if possible)
```bash
# Option A: Zero-downtime (2 backend instances)
# 1. Stop "Green" (B instance)
nssm stop PaverOS-Backend-B

# 2. Deploy files to Green
cp app/api/routes/dies_phase2.py /path/to/green/app/api/routes/

# 3. Update main.py in Green
# (add dies_phase2 router import)

# 4. Run quick test on Green
pytest tests/test_dies_phase2.py -q
# Expected: 43 passed

# 5. Start Green
nssm start PaverOS-Backend-B

# 6. Route traffic: 50% Blue, 50% Green
# (via load balancer or manual)

# 7. Monitor for 10 minutes (error rates, latency)

# 8. Once stable, stop Blue + redeploy Blue
# 9. Route 100% to Green + Blue running

# Time: ~15 min
```

**Option B: Single-Instance Deployment (if no HA)**
```bash
# 1. Stop backend
nssm stop PaverOS-Backend

# 2. Deploy files (same as staging)
cp app/api/routes/dies_phase2.py app/api/routes/

# 3. Update main.py

# 4. Start backend
nssm start PaverOS-Backend

# 5. Wait for startup (check /health endpoint)
# Expected: <30 sec startup time

# Time: ~5 min
```

#### Step 2.3: Post-Deployment Validation
```bash
# 1. Check /health endpoint
curl http://127.0.0.1:8012/health
# Expected: {"status": "healthy"}

# 2. Monitor error rates (first 5 minutes)
# Expected: <0.1% errors (normal baseline)

# 3. Check audit log volume
SELECT COUNT(*) FROM dome_audit.audit_log
WHERE timestamp >= DATEADD(minute, -5, GETDATE())

# Expected: >0 rows (logging working)

# 4. Spot-check RLS (no company cross-contamination)
SELECT company_id, COUNT(*) FROM engineering.dies
GROUP BY company_id
-- Should match pre-deployment counts

# Time: ~3 min
```

---

## ⚠️ KNOWN RISKS & MITIGATIONS

### Risk 1: die_number_generator requires company_id
**Impact:** If any code calls old signature without company_id → TypeError  
**Mitigation:** Grep entire codebase before deployment
```bash
grep -r "generate_die_number" --include="*.py" \
  F:\PaverOS\GrupoPaver\core\backend\app \
  | grep -v "company_id" \
  | grep -v "\.md"

# Expected: No results (all updated)
```

### Risk 2: Rate limiting might block legitimate traffic
**Impact:** Power users hitting rate limits unexpectedly  
**Mitigation:** Start with generous limits, tighten over time
```python
# Current limits in dies_phase2.py:
# GET /stats: user=1 req/min, admin=10 req/min
# GET /wear-status: user=5 req/min, admin=20 req/min
# POST /clone: user=2 req/min, admin=10 req/min

# Monitor actual usage for 24h before tightening
```

### Risk 3: Audit log table filling up
**Impact:** Row insertions slow down if millions of rows  
**Mitigation:** Archive old audit logs
```sql
-- After 30 days of deployment, archive to history table
INSERT INTO dome_audit.audit_log_archive (SELECT * FROM dome_audit.audit_log WHERE timestamp < DATEADD(month, -1, GETDATE()))
DELETE FROM dome_audit.audit_log WHERE timestamp < DATEADD(month, -1, GETDATE())

-- Or set up log rotation
CREATE INDEX idx_audit_log_timestamp ON dome_audit.audit_log(timestamp)
```

---

## 🔄 ROLLBACK PROCEDURE

If anything goes wrong:

### Option A: Code Rollback (no DB involved)
```bash
# 1. Revert files
cd F:\PaverOS\GrupoPaver\core\backend
git checkout HEAD -- \
  app/api/routes/dies_phase2.py \
  app/services/die_number_generator.py \
  app/middleware/rate_limit.py \
  app/middleware/audit_log.py

# 2. Remove router from main.py (delete dies_phase2 import + include_router)

# 3. Restart backend
nssm stop PaverOS-Backend
nssm start PaverOS-Backend

# Time: <2 min
```

### Option B: Database Rollback (if data corruption)
```sql
-- Restore from backup
RESTORE DATABASE [PaverBD] 
FROM DISK = 'F:\BACKUPS\PaverBD_preFASE2_production_2026-07-02.bak'
WITH REPLACE, RECOVERY

-- Verify restore
SELECT COUNT(*) FROM engineering.dies
-- Should match pre-deployment count

-- Time: ~5 min (depends on backup size)
```

---

## 📊 MONITORING DASHBOARD (Post-Deployment)

### Metrics to Track (First 24 Hours)

| Metric | Baseline | Alert If |
|--------|----------|----------|
| **Request Count** | varies | 50% change |
| **Error Rate (4xx)** | <0.1% | >1% |
| **Error Rate (5xx)** | ~0% | >0.5% |
| **Latency p95** | <500ms | >2s |
| **Latency p99** | <1s | >5s |
| **Rate Limit 429s** | 0 initially | >10/min = review limits |
| **RLS 403s** | expected | unusual pattern = investigate |
| **Audit Log Insert Failures** | 0 | >0 = DB issue |
| **Backend CPU** | 10-20% | >80% sustained |
| **Backend Memory** | 200-500MB | >1GB sustained |

### Log Queries

```sql
-- Request volume by endpoint (last 1 hour)
SELECT action, COUNT(*) as requests, AVG(duration_ms) as avg_latency_ms
FROM dome_audit.audit_log
WHERE timestamp >= DATEADD(hour, -1, GETDATE())
GROUP BY action
ORDER BY requests DESC;

-- Error spike detection (last 1 hour)
SELECT timestamp, http_status, COUNT(*) as count
FROM dome_audit.audit_log
WHERE timestamp >= DATEADD(hour, -1, GETDATE())
  AND http_status >= 400
GROUP BY timestamp, http_status
ORDER BY timestamp DESC;

-- User activity (last 24 hours)
SELECT email, COUNT(*) as requests, COUNT(DISTINCT action) as actions
FROM dome_audit.audit_log
WHERE timestamp >= DATEADD(day, -1, GETDATE())
GROUP BY email
ORDER BY requests DESC;
```

---

## ✅ POST-DEPLOYMENT SIGN-OFF

**Date:** ___________  
**Deployed By:** ___________  
**Environment:** ☐ STAGING ☐ PRODUCTION  
**Duration:** _____ minutes  
**Status:** ☐ SUCCESS ☐ ROLLBACK ☐ PARTIAL  

### Verification
- [ ] All 6 endpoints returning 200/201
- [ ] RLS fail-closed (403 on unauthorized)
- [ ] Rate limiting working (429 after limit)
- [ ] Audit log populated (>0 rows)
- [ ] No increase in error rates
- [ ] Performance baseline maintained (<500ms p95)
- [ ] No critical log errors

### Notes
_______________________________________________________________________

---

**Document:** FASE 2 Deployment Notes & Runbook  
**Author:** SONNET Backend Engineer  
**Date:** 2026-07-02  
**Next:** Monitor for 24 hours, then hand off to SRE
