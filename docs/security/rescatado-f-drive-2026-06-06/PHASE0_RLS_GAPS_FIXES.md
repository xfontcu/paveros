# PHASE 0: RLS Gaps Identification & Fixes
**Status**: Production-ready code snippets  
**Files affected**: 3 core route files  
**Risk level**: CRITICAL (privilege escalation)

---

## EXECUTIVE SUMMARY

### Vulnerability Overview
- **5 endpoints** with auth but missing RLS filter
- **1 endpoint** with privilege escalation (anonymize_staff)
- **2 endpoints** needing RLS on AI module
- **Impact**: L4-L5 users can view/modify data across ALL companies

### Fix Strategy
1. Add `@rls_required()` decorator to 5 endpoints
2. Add `@require_company_match()` to anonymize_staff
3. Add company_id filters to 2 AI endpoints

### Timeline
- Implementation: 2-3 hours
- Testing: 2-3 hours
- Total: 4-6 hours

---

## VULNERABILITY #1: list_aegis_alerts (security.py)

### Current Code (VULNERABLE)

```python
# File: /f/PaverBD/production/backend/app/api/routes/security.py, line 40

@router.get("/aegis/alerts")
async def list_aegis_alerts(
    severity: Optional[str] = None,
    resolved: bool = False,
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista alertas AEGIS (intrusión, anomalía, violación)."""
    base = """SELECT id, alert_type, severity, source_table, source_schema,
                     detected_at, session_user_name, client_ip, detail,
                     is_resolved, resolved_by, resolved_at
              FROM dome_sec.aegis_alerts
              WHERE is_resolved = ?"""
    params = [1 if resolved else 0]
    if severity:
        base += " AND severity = ?"
        params.append(severity)
    base += " ORDER BY detected_at DESC"
    rows = db.execute_query(base, tuple(params))
    return {"alerts": rows, "count": len(rows)}
```

### Risk Analysis

| Aspect | Issue |
|--------|-------|
| **Authentication** | ✓ Requires L4 (Supervision+) |
| **RLS Filter** | ✗ NO company_id check |
| **Exploit Scenario** | L4 Manager from Company 20 can see AEGIS alerts from Company 30, 40, etc. |
| **Data Exposed** | All security alerts, intrusion patterns, anomalies |
| **Severity** | CRITICAL |

### Fixed Code

```python
from app.api.rls_decorator import rls_required

@router.get("/aegis/alerts")
@rls_required("dome_sec.aegis_alerts")  # ← ADD THIS LINE
async def list_aegis_alerts(
    severity: Optional[str] = None,
    resolved: bool = False,
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db),  # ← ADD THIS DEPENDENCY
):
    """Lista alertas AEGIS (intrusión, anomalía, violación).
    
    RLS: Filtered by company_id. L5+ can see cross-company.
    """
    base = """SELECT id, alert_type, severity, source_table, source_schema,
                     detected_at, session_user_name, client_ip, detail,
                     is_resolved, resolved_by, resolved_at
              FROM dome_sec.aegis_alerts
              WHERE is_resolved = ?"""
    params = [1 if resolved else 0]
    if severity:
        base += " AND severity = ?"
        params.append(severity)
    
    # ADD: RLS filter (decorator provides company_id filter)
    base += f" AND {current_user['_rls_sql']}"
    params.extend(current_user['_rls_params'])
    
    base += " ORDER BY detected_at DESC"
    rows = db.execute_query(base, tuple(params))
    return {"alerts": rows, "count": len(rows)}
```

### Verification

```sql
-- Before fix: User from Company 20 can see all alerts
SELECT COUNT(*) FROM dome_sec.aegis_alerts;  -- Returns 500 (all companies)

-- After fix: User from Company 20 only sees Company 20 alerts
SELECT COUNT(*) FROM dome_sec.aegis_alerts 
WHERE company_id = 20;  -- Returns 45 (company 20 only)
```

---

## VULNERABILITY #2: list_session_anomalies (security.py)

### Current Code (VULNERABLE)

```python
# File: /f/PaverBD/production/backend/app/api/routes/security.py, line 197

@router.get("/session-anomalies")
async def list_session_anomalies(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista anomalías detectadas en sesiones activas."""
    rows = db.execute_query(
        """SELECT id, session_id, user_id, anomaly_type, severity,
                  detected_at, is_investigated, investigation_notes
           FROM dome_sec.session_anomalies
           WHERE is_investigated = 0
           ORDER BY severity DESC, detected_at DESC"""
    )
    return {"anomalies": rows, "count": len(rows)}
```

### Risk Analysis

| Aspect | Issue |
|--------|-------|
| **Authentication** | ✓ Requires L4 |
| **RLS Filter** | ✗ NO company_id check |
| **Exploit Scenario** | L4 user can see which employees from OTHER companies are behaving suspiciously |
| **Data Exposed** | User behavior patterns, login anomalies, unusual access patterns |
| **Severity** | CRITICAL |

### Fixed Code

```python
from app.api.rls_decorator import rls_required

@router.get("/session-anomalies")
@rls_required("dome_sec.session_anomalies")  # ← ADD THIS LINE
async def list_session_anomalies(
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db),  # ← ADD THIS DEPENDENCY
):
    """Lista anomalías detectadas en sesiones activas.
    
    RLS: Filtered by company_id. L5+ can see cross-company.
    """
    base = """SELECT id, session_id, user_id, anomaly_type, severity,
                     detected_at, is_investigated, investigation_notes
              FROM dome_sec.session_anomalies
              WHERE is_investigated = 0"""
    params = []
    
    # ADD: RLS filter
    base += f" AND {current_user['_rls_sql']}"
    params.extend(current_user['_rls_params'])
    
    base += " ORDER BY severity DESC, detected_at DESC"
    rows = db.execute_query(base, tuple(params))
    return {"anomalies": rows, "count": len(rows)}
```

---

## VULNERABILITY #3: list_data_rights_requests (compliance.py)

### Current Code (VULNERABLE)

```python
# File: /f/PaverBD/production/backend/app/api/routes/compliance.py, line 58

@router.get("/data-rights")
async def list_data_rights_requests(
    current_user: dict = Depends(require_security_level(4)),
):
    """Lista solicitudes de derechos RGPD pendientes y completadas."""
    rows = db.execute_query(
        """SELECT id, requester_name, right_type, request_date,
                  response_deadline, status, response_date, actions_taken
           FROM compliance.data_rights_requests
           ORDER BY request_date DESC"""
    )
    return {"requests": rows, "count": len(rows)}
```

### Risk Analysis

| Aspect | Issue |
|--------|-------|
| **Authentication** | ✓ Requires L4 |
| **RLS Filter** | ✗ NO company_id check |
| **Exploit Scenario** | L4 user can see all GDPR erasure/access requests from all companies |
| **Data Exposed** | GDPR rights requests, staff names, request types, deadlines |
| **Severity** | CRITICAL + GDPR violation |

### Fixed Code

```python
from app.api.rls_decorator import rls_required

@router.get("/data-rights")
@rls_required("compliance.data_rights_requests")  # ← ADD THIS LINE
async def list_data_rights_requests(
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db),  # ← ADD THIS DEPENDENCY
):
    """Lista solicitudes de derechos RGPD pendientes y completadas.
    
    RLS: Filtered by company_id. L5+ can see cross-company.
    COMPLIANCE: GDPR Art. 12 - ensure requests are confidential to company.
    """
    base = """SELECT id, requester_name, right_type, request_date,
                     response_deadline, status, response_date, actions_taken
              FROM compliance.data_rights_requests
              WHERE 1=1"""
    params = []
    
    # ADD: RLS filter
    base += f" AND {current_user['_rls_sql']}"
    params.extend(current_user['_rls_params'])
    
    base += " ORDER BY request_date DESC"
    rows = db.execute_query(base, tuple(params))
    return {"requests": rows, "count": len(rows)}
```

---

## VULNERABILITY #4: exercise_data_right (compliance.py)

### Current Code (VULNERABLE)

```python
# File: /f/PaverBD/production/backend/app/api/routes/compliance.py, line 96

@router.post("/data-rights/{request_id}/exercise")
async def exercise_data_right(
    request_id: str,
    current_user: dict = Depends(require_security_level(4)),
):
    """Ejecuta un derecho RGPD (acceso, portabilidad, rectificación, borrado)."""
    result = db.execute_query(
        "EXEC compliance.sp_exercise_data_right @request_id = ?",
        (request_id,),
    )
    return {"result": result}
```

### Risk Analysis

| Aspect | Issue |
|--------|-------|
| **Authentication** | ✓ Requires L4 |
| **RLS Filter** | ✗ NO company_id check on request_id |
| **Exploit Scenario** | L4 user can exercise GDPR rights on requests from OTHER companies |
| **Data Exposed** | Can trigger data export/deletion of other companies' staff |
| **Severity** | CRITICAL + Data Loss Risk |

### Fixed Code

```python
from app.api.rls_decorator import rls_required

@router.post("/data-rights/{request_id}/exercise")
async def exercise_data_right(
    request_id: str,
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db),  # ← ADD THIS DEPENDENCY
):
    """Ejecuta un derecho RGPD (acceso, portabilidad, rectificación, borrado).
    
    RLS: Verifies request belongs to user's company before execution.
    """
    # ADD: Verify request_id belongs to user's company
    request_row = db.execute_query(
        """SELECT id, company_id FROM compliance.data_rights_requests
           WHERE id = ?""",
        (request_id,),
    )
    
    if not request_row:
        raise HTTPException(404, f"Request {request_id} not found")
    
    request_company_id = request_row[0]["company_id"]
    
    # L6 (Dios) can bypass
    if current_user.get("security_level", 0) < SecurityLevel.DEITY:
        if request_company_id != current_user["company_id"]:
            logger.warning(
                f"PRIVILEGE ESCALATION: User {current_user['staff_id']} "
                f"(company {current_user['company_id']}) tried to exercise "
                f"GDPR right on request {request_id} (company {request_company_id})"
            )
            raise HTTPException(
                403, "Cannot exercise rights on requests from other companies"
            )
    
    # Now safe to execute
    result = db.execute_query(
        "EXEC compliance.sp_exercise_data_right @request_id = ?",
        (request_id,),
    )
    return {"result": result}
```

---

## VULNERABILITY #5: anonymize_staff (compliance.py) — PRIVILEGE ESCALATION

### Current Code (VULNERABLE)

```python
# File: /f/PaverBD/production/backend/app/api/routes/compliance.py, line 112

@router.post("/anonymize")
async def anonymize_staff(
    req: AnonymizeRequest,
    current_user: dict = Depends(require_security_level(5)),
):
    """Pseudonymiza datos personales de un trabajador (RGPD Art. 17).

    Requiere nivel 5 (soberano). Usar dry_run=true primero para simulación.
    """
    performed_by = current_user.get("staff_id")
    result = db.execute_query(
        """EXEC compliance.sp_anonymize_staff
               @staff_id = ?,
               @request_id = ?,
               @performed_by = ?,
               @dry_run = ?""",
        (req.staff_id, req.request_id, performed_by, 1 if req.dry_run else 0),
    )
    return {"result": result, "dry_run": req.dry_run}
```

### Risk Analysis

| Aspect | Issue |
|--------|-------|
| **Authentication** | ✓ Requires L5 (Sovereign) |
| **RLS Filter** | ✗ NO company_id check |
| **Exploit Scenario** | L5 user from Company 20 can ANONYMIZE (erase) ALL staff from Company 30, 40, etc. |
| **Data Exposed** | Can trigger irreversible data anonymization |
| **Severity** | CRITICAL + Data Loss Risk + GDPR violation |

### BEFORE: Attack Scenario

```
Admin from Company 20 (L5) runs:
POST /anonymize
{
  "staff_id": "STAFF-99999",  // Employee from Company 30
  "dry_run": false
}

Result: All personal data of Company 30 employee is anonymized
        Company 30 cannot recover the data
        GDPR audit fails: "Who approved this anonymization?"
```

### Fixed Code

```python
from app.api.rls_decorator import require_company_match

@router.post("/anonymize")
@require_company_match("staff_id")  # ← ADD THIS DECORATOR
async def anonymize_staff(
    req: AnonymizeRequest,
    current_user: dict = Depends(require_security_level(5)),
    db: Database = Depends(get_db),  # ← ADD THIS DEPENDENCY
):
    """Pseudonymiza datos personales de un trabajador (RGPD Art. 17).

    Requiere nivel 5 (soberano). Usar dry_run=true primero para simulación.
    RLS: Decorator verifies staff_id belongs to user's company.
    
    What the decorator does:
    1. Loads staff record
    2. Checks staff.company_id == current_user.company_id
    3. If mismatch → raise HTTPException(403)
    4. If match → proceed to anonymization
    """
    performed_by = current_user.get("staff_id")
    result = db.execute_query(
        """EXEC compliance.sp_anonymize_staff
               @staff_id = ?,
               @request_id = ?,
               @performed_by = ?,
               @dry_run = ?""",
        (req.staff_id, req.request_id, performed_by, 1 if req.dry_run else 0),
    )
    return {"result": result, "dry_run": req.dry_run}
```

### AFTER: Attack Prevention

```
Admin from Company 20 (L5) tries:
POST /anonymize
{
  "staff_id": "STAFF-99999",  // Employee from Company 30
  "dry_run": false
}

Decorator intercepts:
  1. Loads STAFF-99999 → company_id = 30
  2. Checks: user.company_id (20) != staff.company_id (30)
  3. Logs: "PRIVILEGE ESCALATION ATTEMPT: User ADMIN-001 (company 20) 
            tried to anonymize staff STAFF-99999 (company 30)"
  4. Returns: HTTP 403 Forbidden
  5. Anonymization BLOCKED

Result: Company 30's data is safe
```

---

## VULNERABILITY #6 & #7: AI Predictions (health.py)

### Current Code (VULNERABLE)

```python
# File: /f/PaverBD/production/backend/app/api/routes/health.py

@router.get("/ai/predictions", tags=["Predictive Maintenance"])
@handle_api_error
async def get_predictions(
    entity_type: str = None,
    risk_level: str = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get active predictions from trained models."""
    conditions = ["p.created_at > DATEADD(DAY, -30, SYSDATETIME())"]
    params = []
    # ... NO COMPANY_ID FILTER ...
    
@router.get("/ai/predictions/models", tags=["Predictive Maintenance"])
@handle_api_error
async def get_prediction_models(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List all predictive models with their accuracy metrics."""
    rows = db.execute_query("""
        SELECT m.id, m.model_name, m.model_type, ...
        FROM ai.predictive_models m
        # ... NO COMPANY_ID FILTER ...
```

### Risk Analysis

| Aspect | Issue |
|--------|-------|
| **Authentication** | ✓ Requires get_current_user |
| **RLS Filter** | ✗ NO company_id check |
| **Exploit Scenario** | Any authenticated user can see predictions for ALL companies |
| **Data Exposed** | Machine failure predictions, maintenance schedules, risk scores |
| **Severity** | HIGH |

### Fixed Code

```python
from app.api.rls_decorator import rls_required

# FIX #1: /ai/predictions endpoint
@router.get("/ai/predictions", tags=["Predictive Maintenance"])
@rls_required("ai.predictions")  # ← ADD THIS LINE
@handle_api_error
async def get_predictions(
    entity_type: str = None,
    risk_level: str = None,
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """Get active predictions from trained models.
    
    RLS: Filtered by company_id. L5+ can see cross-company.
    """
    conditions = ["p.created_at > DATEADD(DAY, -30, SYSDATETIME())"]
    params = []

    if entity_type:
        conditions.append("p.entity_type = ?")
        params.append(entity_type)
    if risk_level:
        conditions.append("p.risk_level = ?")
        params.append(risk_level)

    # ADD: RLS filter
    conditions.append(user['_rls_sql'])
    params.extend(user['_rls_params'])

    where = " AND ".join(conditions)
    rows = db.execute_query(f"""
        SELECT p.id, p.entity_type, p.entity_id, p.prediction_type,
               p.predicted_value, p.predicted_date, p.confidence_pct,
               p.risk_level, p.was_accurate, p.created_at,
               m.model_name, m.model_type, m.accuracy_pct AS model_accuracy
        FROM ai.predictions p
        LEFT JOIN ai.predictive_models m ON m.id = p.model_id
        WHERE {where}
    """, params)
    return rows or []


# FIX #2: /ai/predictions/models endpoint
@router.get("/ai/predictions/models", tags=["Predictive Maintenance"])
@rls_required("ai.predictive_models")  # ← ADD THIS LINE
@handle_api_error
async def get_prediction_models(
    db: Database = Depends(get_db),
    user: dict = Depends(get_current_user),
):
    """List all predictive models with their accuracy metrics.
    
    RLS: Filtered by company_id. L5+ can see cross-company.
    """
    sql = """
        SELECT m.id, m.model_name, m.model_type, m.target_entity_type,
               m.algorithm, m.training_samples,
               m.accuracy_pct, m.precision_pct, m.recall_pct, m.f1_score,
               m.is_active, m.created_at,
               (SELECT COUNT(*) FROM ai.predictions p WHERE p.model_id = m.id) AS total_predictions,
               (SELECT COUNT(*) FROM ai.predictions p WHERE p.model_id = m.id AND p.was_accurate = 1) AS accurate_predictions
        FROM ai.predictive_models m
        WHERE 1=1"""
    params = []
    
    # ADD: RLS filter
    sql += f" AND {user['_rls_sql']}"
    params.extend(user['_rls_params'])
    
    sql += " ORDER BY m.created_at DESC"
    rows = db.execute_query(sql, tuple(params))
    return rows or []
```

---

## SUMMARY TABLE

| Endpoint | File | Vulnerability | Fix | Risk |
|----------|------|----------------|-----|------|
| GET /aegis/alerts | security.py:40 | Missing RLS | @rls_required() | CRITICAL |
| GET /session-anomalies | security.py:197 | Missing RLS | @rls_required() | CRITICAL |
| GET /data-rights | compliance.py:58 | Missing RLS | @rls_required() | CRITICAL |
| POST /data-rights/{id}/exercise | compliance.py:96 | Missing RLS | Company check | CRITICAL |
| POST /anonymize | compliance.py:112 | Privilege escalation | @require_company_match() | CRITICAL |
| GET /ai/predictions | health.py | Missing RLS | @rls_required() | HIGH |
| GET /ai/predictions/models | health.py | Missing RLS | @rls_required() | HIGH |

---

## DEPLOYMENT CHECKLIST

### Pre-Deployment

- [ ] Create `/app/api/rls_decorator.py` (from PHASE0_RLS_DECORATOR_FRAMEWORK.md)
- [ ] Add imports to security.py, compliance.py, health.py
- [ ] Apply fixes to all 7 endpoints (copy code snippets above)
- [ ] Unit test: pytest tests/test_rls_decorator.py
- [ ] Integration test: Test each endpoint with L4/L5 users from different companies
- [ ] Code review: Verify all fixes follow pattern

### Deployment

- [ ] Merge PR to main
- [ ] Deploy to staging
- [ ] Tail logs: grep RLS logs/app.log
- [ ] Run smoke tests
- [ ] Deploy to production

### Post-Deployment

- [ ] Monitor audit logs for any RLS violations
- [ ] Verify cross-company data leaks are prevented
- [ ] Document changes in security runbook

