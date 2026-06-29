# PaverOS Stock API — Critical Gaps Summary
**Date:** 2026-06-16  
**Auditor:** Backend Expert (Claude Code)  
**Status:** IATF 16949 §8.5.6 Compliance: FAILING

---

## Executive Overview

| Metric | Finding |
|--------|---------|
| **Endpoints Audited** | 4 stock endpoints (GET levels, GET alerts, GET movements, POST movements) |
| **Stock Reservations Table** | ✅ EXISTS (V381, 2026-05-19) — 5 FKs, 3 indices, 4 CHECKs |
| **Critical Gaps** | 3 (audit logging, pre-validation, atomicity) |
| **Major Gaps** | 4 (RLS, rate limiting, error handling, concurrency) |
| **Estimated Remediation** | 54 hours (7 days full-time) |
| **IATF Impact** | §8.5.6 FAILS — no immutable audit trail |

---

## Gap #1: Audit Logging — CRITICAL ❌

**Current State:** Zero audit_ledger inserts in stock endpoints

**Impact:** IATF 16949 §8.5.6 non-compliance. No immutable trace of stock mutations.

**Severity:** CRITICAL — blocks audit readiness  
**Estimated Fix:** 20 hours

**Root Cause:** stock_service.py predates audit_ledger framework (V735+)

**Remediation:**
```python
# In register_movement() after INSERT/UPDATE:
sp_audit_ledger_insert(
    @action='INSERT',
    @table_name='stock_movements',
    @record_id=@mov_id,
    @new_value=JSON_VALUE(...),
    @user_id=performed_by
)
```

---

## Gap #2: Pre-Validation Missing — CRITICAL ❌

**Current State:** POST /stock/movements skips validation before deducting stock

**Impact:** Insufficient stock not caught until DB execution → generic 500 error → bad UX

**Severity:** CRITICAL — UX + data integrity  
**Estimated Fix:** 4 hours

**Current Flow:**
```
POST /stock/movements(quantity=50)
  → register_movement()
    → MERGE stock_levels (may go negative)
    → 500 error if quantity > available
```

**Fixed Flow:**
```
POST /stock/movements(quantity=50)
  → Pre-check: available_quantity >= 50?
    → If NO: return 409 Conflict
    → If YES: proceed to MERGE
```

---

## Gap #3: Atomic Transactions — CRITICAL ❌

**Current State:** Multiple execute_non_query() calls outside transaction context

**Impact:** Network failure mid-movement → stock_movements inserted, stock_levels NOT updated → inventory inconsistent

**Severity:** CRITICAL — data consistency  
**Estimated Fix:** 6 hours

**Current Pattern:**
```python
# stock_service.py:45-90
result = db.execute_query(sql_mov, params)  # ← isolated INSERT
for location in locations:
    _update_stock_level(db, ...)  # ← separate MERGE calls
```

**Fixed Pattern:**
```python
with db.transaction() as tx:
    tx.execute(sql_mov, params)  # All steps in one tx
    tx.execute(merge_sql, params)
# Auto-commit or auto-rollback on exception
```

---

## Gap #4: RLS Bypass on POST — MAJOR ⚠️

**Current State:** create_movement() does NOT validate company_id against JWT

**Impact:** User from Pàver (company_id=20) can POST movement for Relem (company_id=30)

**Severity:** MAJOR — multi-tenant data breach  
**Estimated Fix:** 3 hours

**Vulnerability:**
```python
# stock.py:68 — NO RLS check
def create_movement(data: StockMovementCreate, current_user: dict):
    # ❌ Missing check:
    # if data.company_id != current_user["company_id"]:
    #     raise HTTPException(403)
    
    result = register_movement(db, data.model_dump(), ...)
```

---

## Gap #5: Rate Limiting Incomplete — MAJOR ⚠️

**Current State:** stock endpoints not in _PATH_RATE_RULES

**Impact:** POST /stock/movements uses global 200/min (too permissive) → DOS risk

**Severity:** MAJOR — DOS vulnerability  
**Estimated Fix:** 2 hours

**Current:**
```
/api/v1/stock/movements → 200/min (default)
```

**Fixed:**
```
POST /api/v1/stock/movements → 10/min
PUT /api/v1/stock/movements/* → 10/min
DELETE /api/v1/stock/movements/* → 5/min
GET /api/v1/stock/* → 100/min
```

---

## Gap #6: Error Handling — MAJOR ⚠️

**Current State:** All errors caught by generic @catch_api_errors → same response code

**Impact:** Frontend cannot distinguish:
- 409 Conflict (insufficient stock)
- 400 Bad Request (invalid input)
- 500 Server Error (crash)

**Severity:** MAJOR — UX + debugging  
**Estimated Fix:** 8 hours

**Current:** `POST /stock/movements(qty=999) → 500 Internal Server Error`

**Fixed:**
```json
POST /stock/movements(qty=999)
  → 409 Conflict
  → {
      "detail": "Insufficient stock",
      "code": "INSUFFICIENT_STOCK",
      "available": 50,
      "requested": 999
    }
```

---

## Gap #7: Concurrency Race Condition — MAJOR ⚠️

**Current State:** Pre-validation (if added) would race with MERGE under high concurrency

**Impact:** Two concurrent movements can cause negative stock despite HOLDLOCK on MERGE

**Severity:** MAJOR — race conditions  
**Estimated Fix:** 6 hours

**Scenario:**
```
T1: SELECT available_quantity → 50 (checks OK)
T2: SELECT available_quantity → 50 (checks OK)
T1: MERGE ... UPDATE (HOLDLOCK) → available = 20
T2: MERGE ... UPDATE (HOLDLOCK) → available = -5 ❌
```

**Fix:** Pre-validation INSIDE transaction WITH (UPDLOCK):
```python
with db.transaction() as tx:
    check = tx.execute("SELECT ... WITH (UPDLOCK) ...")
    if check[0][0] < quantity:
        raise InsufficientStockError()
    tx.execute("MERGE ...")  # Lock still held
```

---

## Gap #8: API Documentation — MINOR ⚠️

**Current State:** OpenAPI missing error codes, RLS behavior, rate limits

**Impact:** Developers don't know expected error codes or limits  
**Estimated Fix:** 3 hours

**Current:**
```python
@router.post("/movements", status_code=201)
def create_movement(...):
    """Registrar movimiento de stock"""
```

**Fixed:**
```python
@router.post("/movements", status_code=201,
             responses={
                 409: {"description": "Insufficient stock"},
                 400: {"description": "Invalid movement type"},
                 403: {"description": "Not authorized for this company"}
             })
def create_movement(...):
    """Registrar movimiento de stock
    
    - RLS: Filtered by current user's company_id
    - Rate limit: 10 req/min per user
    - Atomic: all-or-nothing transaction
    """
```

---

## Remediation Roadmap

### Phase 1: Critical Compliance (Days 1–4, 24h)
Priority: IATF 16949 §8.5.6 compliance

| Task | Hours | Dependencies |
|------|-------|--------------|
| 1.1: Implement audit_ledger insertion | 6h | 1.3 |
| 1.2: Add pre-validation in register_movement() | 4h | - |
| 1.3: Create sp_audit_ledger_insert() | 6h | - |
| 1.4: Refactor register_movement() to transaction | 8h | 1.2 |
| **Subtotal** | **24h** | - |

### Phase 2: Security (Days 5–6, 12h)
Priority: Close multi-tenant + DOS vulnerabilities

| Task | Hours | Dependencies |
|------|-------|--------------|
| 2.1: Add RLS company_id validation | 3h | - |
| 2.2: Add rate limiting to stock endpoints | 2h | - |
| 2.3: Implement error differentiation | 8h | 1.2 |
| 2.4: Fix concurrency race conditions | 6h | 1.4 |
| **Subtotal** | **19h** | - |

### Phase 3: Polish (Day 7, 8h)
Priority: Documentation + testing

| Task | Hours | Dependencies |
|------|-------|--------------|
| 3.1: Update OpenAPI documentation | 3h | - |
| 3.2: Integration testing (concurrent, RLS, error codes) | 5h | 2.4 |
| **Subtotal** | **8h** | - |

**Total: 54 hours (7 days full-time)**

**Critical Path:** 1.1 → 1.3 → 1.4 → 1.2 → 2.3 → 2.4 (33h minimum)

---

## IATF 16949 Compliance Mapping

| IATF Clause | Requirement | Status | Gap(s) |
|-------------|-------------|--------|--------|
| §8.5.6 | Immutable audit trail of spare parts | ❌ FAILS | #1 |
| §7.5.3 | Maintenance & spare parts management | ⚠️ PARTIAL | #2, #3 |
| §8.2.1 | Process control + acceptance criteria | ⚠️ PARTIAL | #6 |

---

## Verification Checklist

- ☐ audit_ledger has ≥1 entry per stock movement
- ☐ Hash chain integrity validated
- ☐ POST /stock/movements with qty > available returns 409
- ☐ No negative stock_levels in database
- ☐ Network failure mid-transaction → rollback (no partial updates)
- ☐ 10 concurrent movements on same component → correct final quantity
- ☐ Pàver user cannot create Relem movements (RLS)
- ☐ POST /stock/movements × 11 in 1 min → #11 returns 429
- ☐ Invalid movement_type returns 400
- ☐ OpenAPI /docs shows all error codes

---

## Timeline to IATF Readiness

| Date | Milestone | Blocker |
|------|-----------|---------|
| 2026-06-20 | Phase 1 complete (audit logging + atomicity) | IATF §8.5.6 |
| 2026-06-22 | Phase 2 complete (security hardening) | Multi-tenant integrity |
| 2026-06-23 | Phase 3 complete (documentation + testing) | API contracts |
| 2026-07-28 | IATF Formal Audit | ✅ Ready |

**Buffer: 35 days post-completion ✓**

---

## Next Steps

1. **Immediate:** Prioritize Phase 1 (24h) — unblock IATF audit
2. **Daily standup:** Track critical path tasks (1.1, 1.3, 1.4, 1.2)
3. **Code review:** Enforce audit_ledger coverage before merge
4. **Testing:** Concurrent movement stress tests (P99 latency <2s)

---

**Report:** F:\PaverOS\GrupoPaver\audits\2026-06-16_stock-api-critical-audit.txt
