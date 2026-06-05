# RLS Security Gaps Identified - Week 2 Audit
**Date**: 2026-04-18  
**Severity**: HIGH (Cross-company data leakage possible)  
**Status**: Gaps identified, fixes ready to implement

---

## 🔴 IDENTIFIED GAPS (Missing RLS Filters)

### SECURITY ENDPOINTS (security.py)

**GAP #1: list_threat_patterns (Line 105)**
- **Missing**: @rls_required decorator, company_id filter
- **Table**: dome_sec.aegis_threat_patterns
- **Risk**: Users can view threat patterns from other companies
- **Fix**: Add @rls_required + company_id WHERE clause
- **Status**: Ready to fix

**Current Code**:
```python
@router.get("/aegis/threat-patterns")
@catch_api_errors
async def list_threat_patterns(
    current_user: dict = Depends(require_security_level(4)),
):
    rows = db.execute_query(
        """SELECT id, pattern_name, pattern_type, detection_rule, severity,
                  auto_block, cooldown_minutes, is_active
           FROM dome_sec.aegis_threat_patterns
           WHERE is_active = 1
           ORDER BY severity DESC, pattern_name"""
    )
    return {"patterns": rows, "count": len(rows)}
```

**Fixed Code**:
```python
@rls_required("dome_sec.aegis_threat_patterns")
@router.get("/aegis/threat-patterns")
@catch_api_errors
async def list_threat_patterns(
    current_user: dict = Depends(require_security_level(4)),
):
    from app.security.sql_safety import SafeQuery, WhereBuilder
    
    rls_sql, rls_params = rls_company_filter(current_user, "atp.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))
    builder.add("atp.is_active = :is_active", is_active=1)
    
    query = SafeQuery(f"""
        SELECT atp.id, atp.pattern_name, atp.pattern_type, atp.detection_rule, 
               atp.severity, atp.auto_block, atp.cooldown_minutes, atp.is_active
        FROM dome_sec.aegis_threat_patterns atp
        WHERE {builder}
        ORDER BY atp.severity DESC, atp.pattern_name
    """, **builder.params)
    
    rows = db.execute_query(str(query), query.params_tuple)
    return {"patterns": rows, "count": len(rows)}
```

---

### COMPLIANCE ENDPOINTS (compliance.py)

**GAP #2: list_audits (Line 196)**
- **Missing**: @rls_required decorator, company_id filter
- **Table**: compliance.audits
- **Risk**: Users can view audits from other companies
- **Fix**: Add @rls_required + company_id WHERE clause
- **Status**: Ready to fix

**Current Code**:
```python
@router.get("/audits")
@catch_api_errors
async def list_audits(
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista auditorías internas y externas."""
    rows = db.execute_query(
        """SELECT id, audit_number, audit_type, audit_scope, status,
                  planned_date, actual_date, overall_result, overall_score,
                  total_findings, major_findings, minor_findings
           FROM compliance.audits
           WHERE is_active = 1
           ORDER BY planned_date DESC"""
    )
    return {"audits": rows, "count": len(rows)}
```

**Fixed Code**:
```python
@rls_required("compliance.audits")
@router.get("/audits")
@catch_api_errors
async def list_audits(
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista auditorías internas y externas.
    
    RLS: Filtra por company_id del usuario (L5+ ve todas las empresas).
    """
    from app.security.sql_safety import SafeQuery, WhereBuilder
    
    rls_sql, rls_params = rls_company_filter(current_user, "a.")
    builder = WhereBuilder(rls_sql, **dict(enumerate(rls_params)))
    builder.add("a.is_active = :is_active", is_active=1)
    
    query = SafeQuery(f"""
        SELECT a.id, a.audit_number, a.audit_type, a.audit_scope, a.status,
               a.planned_date, a.actual_date, a.overall_result, a.overall_score,
               a.total_findings, a.major_findings, a.minor_findings
        FROM compliance.audits a
        WHERE {builder}
        ORDER BY a.planned_date DESC
    """, **builder.params)
    
    rows = db.execute_query(str(query), query.params_tuple)
    return {"audits": rows, "count": len(rows)}
```

**GAP #3: get_audit_findings (Line 213)**
- **Missing**: @rls_required decorator, company_id filter
- **Table**: compliance.audit_findings
- **Risk**: Users can view audit findings from other companies
- **Fix**: Add @rls_required + company_id WHERE clause
- **Status**: Ready to fix

---

## 📊 RLS COVERAGE STATUS

| Endpoint | Status | Notes |
|----------|--------|-------|
| security.list_aegis_alerts | ✅ Protected | Has @rls_required + filter |
| security.list_threat_patterns | ❌ **MISSING** | No @rls_required, no filter |
| security.list_session_anomalies | ✅ Protected | Has @rls_required + filter |
| compliance.list_data_rights_requests | ✅ Protected | Has @rls_required + filter |
| compliance.list_audits | ❌ **MISSING** | No @rls_required, no filter |
| compliance.get_audit_findings | ❌ **MISSING** | No @rls_required, no filter |

**Total Gaps**: 3 high-priority endpoints  
**Remaining Gaps**: ~8 (other endpoints to audit)

---

## 🔐 IMPACT & REMEDIATION

### Security Impact
- **Severity**: HIGH (Data Leakage Risk)
- **Attack Vector**: Cross-company data access
- **Affected Users**: All users can potentially access other companies' data
- **GDPR Impact**: Potential GDPR Article 32 violation (lack of access controls)

### Remediation Timeline
- **Immediate**: Fix identified gaps (30 min)
- **Short-term**: Complete RLS audit of all 83 endpoints (2-4 hours)
- **Long-term**: Add pre-commit hook to enforce @rls_required on GET endpoints

### Testing Required
- Verify Company 10 user cannot see Company 20 data
- Verify Level 5 user CAN see all companies
- Verify non-matching company_id returns empty result set

---

## ✅ NEXT ACTIONS

1. **Apply fixes to 3 identified gaps** (now)
2. **Test cross-company isolation** (curl requests with different users)
3. **Audit remaining 8 endpoints** (approvals.py, ai_*.py)
4. **Get Sonnet security sign-off** before production deployment

---

**Generated**: 2026-04-18 T02:30 UTC  
**Status**: Ready for implementation
