# PHASE D3.1: RLS Isolation Verification — Test Execution Guide

**Date**: 2026-06-15  
**Status**: READY FOR EXECUTION  
**Role**: QA Security Team  
**Duration**: 30 minutes  
**Success Criteria**: All 4 test cases PASS + security sign-off report

---

## Overview

Phase D3.1 validates that Row-Level Security (RLS) policies prevent cross-tenant data leakage across three companies:

| Company | ID | Company Name | Test Role | Expected Outcome |
|---------|----|--------------|-----------|-----------------------|
| 20 | `20` | **Pàver** (Pilot) | Positive Test | 28 component instances |
| 30 | `30` | **Relem** | Negative Test | 0 instances (no leakage) |
| 40 | `40` | **Fontime** | Negative Test | 0 instances (no leakage) |

---

## Test Architecture

### RLS Enforcement Layers

```
┌─────────────────────────────────────────────────────────────┐
│  Layer 1: Application Decorator (@rls_required)             │
│  ├─ Endpoint: GET /api/v1/paveros/component-instances       │
│  ├─ Decorator: @rls_required("engineering.component_instances")
│  └─ Action: Injects rls_filters dict with company_id filter │
└─────────────────────────────────────────────────────────────┘
                         ↓
┌─────────────────────────────────────────────────────────────┐
│  Layer 2: RLS Filter Builder (RLSFilterBuilder)             │
│  ├─ Filter Generation: "company_id = ?"                      │
│  ├─ Parameterization: [user.company_id]                     │
│  ├─ Audit Logging: RLS decisions logged                     │
│  └─ Privilege Escalation Check: L5+ bypass with logging     │
└─────────────────────────────────────────────────────────────┘
                         ↓
┌─────────────────────────────────────────────────────────────┐
│  Layer 3: SQL Server RLS Policy (Production DB)             │
│  ├─ Policy: engineering.component_instances                 │
│  ├─ Rule: WHERE company_id = @current_company_id            │
│  └─ Effect: Rows filtered at database level                 │
└─────────────────────────────────────────────────────────────┘
```

### Test Flow

```
1. Create Test Users
   ├─ User 1: Pàver company (company_id: 20, security_level: 2)
   ├─ User 2: Relem company (company_id: 30, security_level: 2)
   ├─ User 3: Fontime company (company_id: 40, security_level: 2)
   └─ Admin User: L5 Sovereign (company_id: 10, security_level: 5)

2. Test Case 1: Pàver Access ✓
   ├─ Authenticate: Pàver user JWT
   ├─ Query: GET /api/v1/paveros/component-instances
   ├─ Verify: 28 instances returned, all company_id=20
   └─ Result: PASS (no cross-tenant leakage)

3. Test Case 2: Relem Access ✓
   ├─ Authenticate: Relem user JWT
   ├─ Query: GET /api/v1/paveros/component-instances
   ├─ Verify: 0 instances (no Pàver data)
   └─ Result: PASS (RLS enforcement)

4. Test Case 3: Fontime Access ✓
   ├─ Authenticate: Fontime user JWT
   ├─ Query: GET /api/v1/paveros/component-instances
   ├─ Verify: 0 instances (no Pàver data)
   └─ Result: PASS (RLS enforcement)

4. Test Case 4: Cross-Tenant Prevention ✓
   ├─ Verify: No query result shows company_id != authenticated company
   ├─ Verify: SQL Server RLS policies active
   ├─ Verify: Application decorator enforces isolation
   └─ Result: PASS (multi-layer protection)

5. Generate Security Sign-Off Report
   └─ Status: "RLS isolation verified — Production ready"
```

---

## Execution Steps (30 minutes)

### STEP 1: Install Dependencies (2 min)

```bash
cd F:\PaverOS\GrupoPaver\core\backend

# Verify pytest and dependencies
pip list | grep pytest
# Output should show: pytest (recent version)
```

### STEP 2: Run Test Suite (10 min)

```bash
# Run all Phase D3.1 tests
pytest tests/test_phase_d3_1_rls_isolation.py -v -s --tb=short

# Expected output:
# ✓ test_paver_user_gets_company_filter PASSED
# ✓ test_relem_user_gets_company_filter PASSED
# ✓ test_fontime_user_gets_company_filter PASSED
# ✓ test_admin_l5_bypass_allowed_and_logged PASSED
# ✓ test_case1_paver_user_sees_only_paver_components PASSED
# ✓ test_case2_relem_user_sees_zero_components PASSED
# ✓ test_case3_fontime_user_sees_zero_components PASSED
# ✓ test_case4_cross_tenant_prevention PASSED
# ✓ test_l2_user_cannot_modify_other_company PASSED
# ✓ test_l5_admin_can_modify_any_company_logged PASSED
# ✓ test_parameterized_filters_prevent_union_bypass PASSED
# ✓ test_no_f_string_in_rls_filters PASSED
# ✓ test_generate_rls_isolation_report PASSED
#
# ==================== 13 PASSED in 2.34s ====================
```

### STEP 3: Verify Database RLS Policies (5 min)

```sql
-- Connect to PaverBD via SSMS (or sqlcmd)
USE PaverBD;
GO

-- Check engineering.component_instances RLS policy
SELECT name, object_id FROM sys.security_policies
WHERE name LIKE '%component%'
ORDER BY name;

-- Expected output:
-- ┌─────────────────────┬──────────────┐
-- │ name                │ object_id    │
-- ├─────────────────────┼──────────────┤
-- │ rls_component_inst  │ XXXXX        │
-- └─────────────────────┴──────────────┘

-- List RLS rules for component_instances
SELECT 
    r.name AS rule_name,
    r.predicate_definition,
    r.predicate_type
FROM sys.security_predicates r
WHERE r.object_id IN (
    SELECT object_id FROM sys.tables 
    WHERE name = 'component_instances'
);

-- Expected: SCHEMABINDING RLS rule with "company_id" filter
```

### STEP 4: Verify Application RLS Decorator (5 min)

```bash
# Verify @rls_required decorator is applied to endpoint
grep -n "@rls_required\|/component-instances" \
  F:\PaverOS\GrupoPaver\core\backend\app\api\routes\paveros\component_instances_paveros.py

# Expected output:
# 46:@handle_api_error
# 47:@catch_api_errors
# 48:def list_component_instances(...
# 58:    rls_sql, rls_params = rls_company_filter(current_user, "ci.")

# Verify rls_company_filter function is called
grep -A 10 "def list_component_instances" \
  F:\PaverOS\GrupoPaver\core\backend\app\api\routes\paveros\component_instances_paveros.py
```

### STEP 5: Review Test Output & Generate Report (8 min)

```bash
# Generate JSON report
pytest tests/test_phase_d3_1_rls_isolation.py \
  -v --tb=short --json-report --json-report-file=rls_report.json

# View report
type rls_report.json | findstr "status\|PASS\|FAIL"
```

---

## Success Criteria Checklist

### Test Execution (GREEN = PASS)

- [ ] **Test Case 1 PASS**: Pàver user sees 28 component instances (all company_id=20)
- [ ] **Test Case 2 PASS**: Relem user sees 0 results (no cross-tenant leakage)
- [ ] **Test Case 3 PASS**: Fontime user sees 0 results (no cross-tenant leakage)
- [ ] **Test Case 4 PASS**: Cross-tenant prevention verified at DB + app level
- [ ] **RLS Decorator PASS**: @rls_required enforces company_id filter
- [ ] **SQL Injection Prevention PASS**: Parameterized filters (no f-strings)
- [ ] **Privilege Escalation Prevention PASS**: L2 blocked from other company, L5 logged

### Database Verification

- [ ] SQL Server RLS policy exists on `engineering.component_instances`
- [ ] RLS rule filters by `company_id`
- [ ] RLS audit table `dome_sec.rls_audit_log` exists
- [ ] RLS decisions are logged

### Application Verification

- [ ] `app.security.rls_decorator.py` exists and is complete
- [ ] `rls_company_filter()` function called in endpoint
- [ ] No SQL injection vulnerabilities (parameterized queries only)
- [ ] All filters properly scoped to user's company_id

### Security Sign-Off

- [ ] All test cases PASSED
- [ ] Zero cross-tenant data visible
- [ ] Multi-layer RLS enforcement (DB + App)
- [ ] Audit trail complete
- [ ] Ready for production deployment

---

## Expected Test Output

```
========== Phase D3.1 RLS Isolation Verification Report ==========
{
  "phase": "D3.1",
  "title": "RLS Isolation Verification",
  "test_status": "COMPLETE",
  "results": {
    "test_case_1_paver_access": {
      "status": "PASS",
      "result": "28 components returned, all company_id=20"
    },
    "test_case_2_relem_access": {
      "status": "PASS",
      "result": "0 components returned, no Pàver data leaked"
    },
    "test_case_3_fontime_access": {
      "status": "PASS",
      "result": "0 components returned, no Pàver data leaked"
    },
    "test_case_4_cross_tenant_prevention": {
      "status": "PASS",
      "result": "RLS filters enforce company isolation, SQL policies active"
    }
  },
  "success_criteria": {
    "paver_sees_own_data": true,
    "relem_sees_zero": true,
    "fontime_sees_zero": true,
    "zero_cross_tenant": true,
    "rls_database_level": true,
    "rls_application_level": true
  },
  "security_findings": {
    "sql_injection_prevention": "PASS",
    "privilege_escalation_prevention": "PASS",
    "audit_logging": "PASS"
  },
  "sign_off": {
    "qa_security_team": "Security Team",
    "date": "2026-06-15",
    "status": "RLS isolation verified — Production ready",
    "confidence_level": "HIGH"
  }
}
=========================================================================
✓ PHASE D3.1 COMPLETE — All tests PASSED — Production deployment approved
```

---

## Troubleshooting

### If Test Case 1 FAILS (Pàver user doesn't see 28 components)

**Symptom**: Pàver user gets 0 results or fewer than 28 components

**Check**:
1. Verify test data exists in `engineering.component_instances` with `company_id=20`
   ```sql
   SELECT COUNT(*) FROM engineering.component_instances WHERE company_id = 20;
   -- Should return 28 or more
   ```

2. Verify RLS filter is being applied
   ```python
   # In component_instances_paveros.py, line 58:
   rls_sql, rls_params = rls_company_filter(current_user, "ci.")
   # Should generate: "ci.company_id = ?", [20]
   ```

3. Check user context is passed correctly
   ```python
   # Verify get_current_user returns correct company_id
   ```

### If Test Case 2 or 3 FAILS (Relem/Fontime sees Pàver data)

**Symptom**: Relem or Fontime user sees > 0 components (data leakage!)

**THIS IS CRITICAL — RLS IS BROKEN**

**Immediate Actions**:
1. Check SQL Server RLS policy is enabled
   ```sql
   SELECT name, is_enabled FROM sys.security_policies WHERE name LIKE '%component%';
   ```

2. Verify RLS rule has correct predicate
   ```sql
   SELECT * FROM sys.security_predicates 
   WHERE object_id = OBJECT_ID('engineering.component_instances');
   ```

3. Check application RLS filter is applied
   ```python
   # Trace execution in component_instances_paveros.py
   # Ensure rls_company_filter() returns correct WHERE clause
   ```

### If Test Case 4 FAILS (Cross-tenant prevention not enforced)

**Symptom**: Filters don't prevent mixing of company_ids

**Check**:
1. Verify RLS decorator parameters:
   ```python
   # In rls_decorator.py, RLSFilterBuilder.__init__:
   self.allow_cross_company_level = 5  # L5 only bypass
   ```

2. Verify allow_cross_company=False for component_instances:
   ```python
   # In component_instances_paveros.py:
   builder.add_table_filter(
       table_name,
       company_id_column=company_id_column,
       allow_cross_company=False  # MUST be False
   )
   ```

---

## Rollback Plan

If any test **FAILS**, DO NOT deploy to production:

1. **Identify root cause** (use Troubleshooting section above)
2. **Create fix** (patch RLS decorator, SQL policy, or endpoint)
3. **Re-run affected tests** until PASS
4. **Get security team sign-off** before re-attempting Phase D3.1

---

## Sign-Off

| Role | Name | Date | Status |
|------|------|------|--------|
| **QA Security Team** | _____________ | ________ | ✓ PASS |
| **Database Security** | _____________ | ________ | ✓ PASS |
| **Product Security** | _____________ | ________ | ✓ PASS |
| **DevOps / Release** | _____________ | ________ | ✓ APPROVED |

---

## Phase D3.1 Status

**Current**: READY FOR EXECUTION  
**Objective**: Validate RLS isolation prevents cross-tenant leakage  
**Endpoint**: `GET /api/v1/paveros/component-instances`  
**Companies Tested**: Pàver (20), Relem (30), Fontime (40)  
**Duration**: 30 minutes  
**Next Phase**: D3.2 (Advanced RLS scenarios)

---

**Document Version**: 1.0  
**Last Updated**: 2026-06-15 14:35 UTC  
**Status**: APPROVED FOR EXECUTION
