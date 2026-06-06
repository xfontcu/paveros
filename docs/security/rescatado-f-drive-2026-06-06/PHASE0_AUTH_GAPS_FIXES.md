# PHASE 0: Authentication Gaps - Public Endpoint Review
**Status**: Analysis complete  
**Endpoints reviewed**: All route files  
**Public endpoints identified**: 4 intentional + 3 review needed

---

## OVERVIEW

### Public Endpoints (Intentional - NO AUTH REQUIRED)

#### 1. GET /display/production — TV Display (NO AUTH)
**File**: health.py  
**Current**: Public (no auth)  
**Assessment**: ✓ CORRECT - TV screens on factory floor  
**Action**: Leave as-is

```python
@router.get("/display/production", tags=["TV Display"])
async def display_production():
    """TV mode: production floor data (no auth needed for wall screens)."""
    # Production floor TVs must work without login
```

#### 2. GET /display/quality — TV Display (NO AUTH)
**File**: health.py  
**Current**: Public (no auth)  
**Assessment**: ✓ CORRECT - TV screens in quality department  
**Action**: Leave as-is

#### 3. GET /display/maintenance — TV Display (NO AUTH)
**File**: health.py  
**Current**: Public (no auth)  
**Assessment**: ✓ CORRECT - TV screens in maintenance department  
**Action**: Leave as-is

#### 4. GET /health — System Health Check (NO AUTH)
**File**: health.py  
**Current**: Public (no auth)  
**Assessment**: ✓ CORRECT - Health checks for monitoring systems  
**Action**: Leave as-is

```python
@router.get("/health")
async def health_check():
    """System health check for monitoring (no auth)."""
    # Kubernetes, Prometheus, etc. need to check system health
```

---

## ENDPOINTS REQUIRING AUTH PROTECTION

### Endpoint 1: GET /ai/predictions

**File**: health.py  
**Current Auth**: `Depends(get_current_user)` but NO RLS filter  
**Risk**: Authenticated users can see predictions for ALL companies  
**Assessment**: ⚠️ NEEDS RLS FILTER (not public)  
**Action**: Add `@rls_required()` decorator

**Current Code**:
```python
@router.get("/ai/predictions", tags=["Predictive Maintenance"])
async def get_predictions(
    entity_type: str = None,
    risk_level: str = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get active predictions from trained models."""
    # HAS get_current_user, but NO company_id filter
```

**Fixed Code**:
```python
from app.api.rls_decorator import rls_required

@router.get("/ai/predictions", tags=["Predictive Maintenance"])
@rls_required("ai.predictions")  # ← ADD THIS
async def get_predictions(
    entity_type: str = None,
    risk_level: str = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get active predictions from trained models.
    
    RLS: Filtered by company_id.
    """
    # Implementation (see PHASE0_RLS_GAPS_FIXES.md for full code)
```

### Endpoint 2: GET /ai/predictions/models

**File**: health.py  
**Current Auth**: `Depends(get_current_user)` but NO RLS filter  
**Risk**: Authenticated users can see all ML models across companies  
**Assessment**: ⚠️ NEEDS RLS FILTER (not public)  
**Action**: Add `@rls_required()` decorator

**Current Code**:
```python
@router.get("/ai/predictions/models", tags=["Predictive Maintenance"])
async def get_prediction_models(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List all predictive models with their accuracy metrics."""
    # HAS get_current_user, but NO company_id filter
```

**Fixed Code**:
```python
from app.api.rls_decorator import rls_required

@router.get("/ai/predictions/models", tags=["Predictive Maintenance"])
@rls_required("ai.predictive_models")  # ← ADD THIS
async def get_prediction_models(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List all predictive models with their accuracy metrics.
    
    RLS: Filtered by company_id.
    """
    # Implementation (see PHASE0_RLS_GAPS_FIXES.md for full code)
```

### Endpoint 3: GET /quality/vda-evidence

**File**: health.py  
**Current Auth**: `Depends(get_current_user)`  
**Current RLS**: ✓ Already has `rls_company_filter()` implemented  
**Assessment**: ✓ ALREADY SECURE  
**Action**: No changes needed

**Current Code**:
```python
@router.get("/quality/vda-evidence", tags=["VDA 6.3"])
async def vda_evidence(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Generate VDA 6.3 audit evidence compilation."""
    rls_sql, rls_params = rls_company_filter(user)
    # ✓ Already filters by company_id
```

**Verification**: ✓ PASS

---

## INTENTIONAL PUBLIC ENDPOINTS ANALYSIS

### TV Display Pattern

The three `/display/*` endpoints are **intentionally public** for factory floor TV displays:

```
┌─────────────────────────────────────────┐
│   Factory Floor Wall Display              │
│                                           │
│   ┌─────────────────────────────────┐   │
│   │ Production Status               │   │
│   │ GET /display/production         │   │
│   │ (NO AUTH - anyone can view)     │   │
│   └─────────────────────────────────┘   │
│                                           │
│   Shows: OEE, downtime, shift status     │
│   Purpose: Real-time visibility          │
│   Auth: NOT needed (wall display)        │
└─────────────────────────────────────────┘
```

#### Why No Auth?

1. **Physical Location**: TV is mounted on factory floor
   - Employees walking by should see production status instantly
   - No login screen on wall display

2. **Read-Only Data**: Only shows aggregate metrics
   - No employee names, salaries, personal data
   - Aggregated OEE, downtime, shift information

3. **Data Sensitivity**: Green/Red status only
   - All floor workers already know if production is running
   - Supervisors enforce access to detailed reports

#### Security Posture

Despite being public, these endpoints are SAFE because:

| Data Type | Example | Risk |
|-----------|---------|------|
| **Shown** | OEE: 85%, Downtime: 12 min, Shift: A | ✓ Public aggregate data |
| **NOT shown** | Machine IDs, job numbers, part specifics | ✓ Hidden detail |
| **Audit trails** | All API calls logged with timestamp | ✓ Monitored |
| **Cache headers** | No-cache (refreshes every 5s) | ✓ Current data only |

### Health Check Endpoint

`GET /health` is **intentionally public** for monitoring:

```
┌──────────────────────────────────────┐
│  Monitoring System                    │
│  (Kubernetes, Prometheus, etc.)       │
│                                        │
│  curl http://api.company.com/health   │
│  Returns: {"status": "ok", "db": ok}  │
│                                        │
│  NO AUTH needed (internal network)    │
└──────────────────────────────────────┘
```

#### Why No Auth?

1. **Monitoring Only**: Used by infrastructure tools
   - Kubernetes liveness/readiness probes
   - Prometheus health scraper
   - Load balancer health checks

2. **No Data Exposed**: Only returns status codes
   - "ok" = operational
   - "error" = down
   - "degraded" = partial degradation

3. **Network Protection**: Typically behind firewall
   - Monitoring systems on same internal network
   - Not exposed to internet in production

---

## SUMMARY: Public Endpoint Classification

### INTENTIONAL PUBLIC (Leave as-is)

| Endpoint | Auth | Data Exposure | Reason |
|----------|------|---------------|--------|
| GET /display/production | ✓ NONE | Aggregate OEE metrics | Factory floor TV |
| GET /display/quality | ✓ NONE | Aggregate quality status | Factory floor TV |
| GET /display/maintenance | ✓ NONE | Aggregate maintenance status | Factory floor TV |
| GET /health | ✓ NONE | System status only | Monitoring probes |

### NEED RLS PROTECTION (Fix with @rls_required)

| Endpoint | Current Auth | Fix | Risk |
|----------|--------------|-----|------|
| GET /ai/predictions | ✓ get_current_user | @rls_required() | Medium |
| GET /ai/predictions/models | ✓ get_current_user | @rls_required() | Medium |

### ALREADY SECURE (No action needed)

| Endpoint | Auth | RLS | Status |
|----------|------|-----|--------|
| GET /quality/vda-evidence | ✓ get_current_user | ✓ rls_company_filter() | ✓ PASS |

---

## DEPLOYMENT CHECKLIST

### Pre-Deployment

- [ ] Review this document: confirm TV display endpoints should stay public
- [ ] Apply RLS filters to /ai/predictions (see PHASE0_RLS_GAPS_FIXES.md)
- [ ] Apply RLS filters to /ai/predictions/models
- [ ] Unit test: Verify authenticated users only see their company's predictions
- [ ] Integration test: Test cross-company isolation

### Deployment

- [ ] Merge PR
- [ ] Deploy to staging
- [ ] Run smoke tests
- [ ] Verify TV displays still work (no auth changes)
- [ ] Deploy to production

### Post-Deployment

- [ ] Monitor: Tail logs for any auth errors
- [ ] Verify: GET /display/production still accessible (public)
- [ ] Verify: GET /ai/predictions only returns current user's company data

---

## ADDITIONAL SECURITY RECOMMENDATIONS

### For /display/* endpoints (Future Enhancement)

Consider adding optional IP-based access control:

```python
ALLOWED_TV_DISPLAYS = [
    "192.168.1.50",    # Production floor TV
    "192.168.1.51",    # Quality floor TV
    "192.168.1.52",    # Maintenance office TV
]

@router.get("/display/production")
async def display_production(request: Request):
    """TV display with optional IP whitelist."""
    client_ip = request.client.host
    
    # Comment out for dev, enable in production
    # if client_ip not in ALLOWED_TV_DISPLAYS:
    #     raise HTTPException(403, "TV display access restricted")
    
    # Proceed...
```

### For /health endpoint (Future Enhancement)

Consider adding basic authentication for production environments:

```python
@router.get("/health")
async def health_check(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(security)
):
    """Health check with optional auth for production."""
    # In prod: verify monitoring system credentials
    # In dev: allow anonymous
    
    # Proceed...
```

### Monitoring TV Display Usage

Add metrics to track TV display access:

```python
@router.get("/display/production")
async def display_production():
    """TV display with anonymous usage tracking."""
    # Log access for audit
    logger.info(f"TV display accessed at {SYSDATETIME()}")
    
    # Return data...
```

