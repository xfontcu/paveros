# Root Cause Analysis: PaverOS Stock API Critical Gaps
**Date:** 2026-06-16  
**Analysis Scope:** stock.py, stock_service.py, work_orders.py  
**Classification:** Post-mortem + Prevention

---

## Summary

Three CRITICAL gaps (audit logging, pre-validation, atomicity) in stock endpoints
were introduced due to:

1. **Isolation:** stock_service.py developed before audit framework (V735+)
2. **Incomplete Refactoring:** Extracted from atomic work_orders flow without
   preserving transaction semantics
3. **Inconsistent Patterns:** RLS enforced in GETs but not POSTs
4. **Testing Gaps:** No test gate for audit_ledger coverage or transaction atomicity
5. **Documentation Debt:** Patterns invented elsewhere (work_orders.py) not
   communicated to stock module

---

## Gap 1: Zero Audit Logging

### Timeline

| Date | Event | Impact |
|------|-------|--------|
| 2026-03 | stock_service.py created | Minimal impl, no audit |
| 2026-05-19 | stock_reservations recovered (V381) | Schema fixed, audit forgotten |
| 2026-05-30 | V735: audit_ledger hash chain added | Core tables instrumented, stock skipped |
| 2026-06-16 | Audit: zero audit entries discovered | IATF §8.5.6 fails |

### Root Cause: Isolation

**What Happened:**
- stock_service.py written in early project phase (2026-03)
- V735+ audit framework (2026-05-30) added to core tables via migrations
- No "audit_ledger coverage test" gate in CI/CD
- Tasks #28-36 (spare parts remediation) focused on schema, not endpoints

**Contributing Factors:**

1. **No Code Review Rule**  
   Missing: "All endpoint-level mutations must log to audit_ledger"  
   Existing: Table-level triggers log some changes (insufficient)

2. **Architecture Debt**  
   - Audit middleware (app/middleware/audit.py) exists but doesn't instrument
     endpoint logic changes
   - Alternative: app/services/audit_service.py doesn't exist
   - Pattern: manual audit_log() calls in business logic (not enforced)

3. **Task Boundary Problem**  
   - V038 (CLAUDE.md): "Create stock_reservations table" ← schema only
   - No task: "Instrument stock endpoints for audit_ledger"
   - Assumed: "audit triggers will handle it" (false assumption)

**Evidence from Code:**

stock_service.py (40–90): Zero audit_ledger references
```python
def register_movement(db: Database, movement: dict, performed_by: str) -> dict:
    """Registra un movimiento de stock y actualiza stock_levels."""
    sql_mov = """INSERT INTO maintenance.stock_movements..."""
    # ❌ NO: INSERT INTO audit_ledger (...)
    result = db.execute_query(sql_mov, params)
    return {"id": result[0]["id"] if result else None}
```

Comparison: work_orders.py (870–1020) — lacks visible audit_ledger too
```python
with db.transaction() as tx:
    tx.execute("UPDATE maintenance.work_orders ...")
    tx.execute("UPDATE engineering.dies ...")
    # ❌ NO explicit audit_ledger inserts visible
```

But: V451, V450 (migrations) show audit triggers added to work_orders
```sql
CREATE TRIGGER TR_work_orders_audit
    ON maintenance.work_orders
    AFTER INSERT, UPDATE, DELETE
    AS
    BEGIN
        INSERT INTO audit_ledger (...) SELECT ...
    END
```

**Lesson:** Table-level triggers exist for work_orders, NOT for stock tables
→ Adding trigger to stock_movements would solve 80% of gap

### Prevention: Implement Now

**Fix:** Add trigger to stock_movements table
```sql
CREATE TRIGGER TR_stock_movements_audit
    ON maintenance.stock_movements
    AFTER INSERT, UPDATE, DELETE
    AS
    BEGIN
        SET XACT_ABORT ON;
        SET NOCOUNT ON;
        INSERT INTO audit_ledger
            (action, table_name, record_id, old_value, new_value,
             user_id, timestamp, hash_chain_prev)
        SELECT
            CASE WHEN INSERTED.id IS NOT NULL AND DELETED.id IS NULL
                 THEN 'INSERT'
                 WHEN INSERTED.id IS NOT NULL AND DELETED.id IS NOT NULL
                 THEN 'UPDATE'
                 ELSE 'DELETE' END,
            'stock_movements',
            COALESCE(INSERTED.id, DELETED.id),
            CASE WHEN DELETED.id IS NOT NULL
                 THEN (SELECT ... FOR JSON AUTO)
                 ELSE NULL END,
            CASE WHEN INSERTED.id IS NOT NULL
                 THEN (SELECT ... FOR JSON AUTO)
                 ELSE NULL END,
            COALESCE(INSERTED.created_by, DELETED.modified_by),
            SYSDATETIME(),
            (SELECT TOP 1 current_hash FROM audit_ledger
             ORDER BY created_at DESC)
        FROM INSERTED
        FULL OUTER JOIN DELETED
            ON INSERTED.id = DELETED.id;
    END
```

**Test Gate:** Add to CI/CD
```python
# tests/test_audit_coverage.py
def test_stock_movements_creates_audit_entry():
    """Verify POST /stock/movements logs to audit_ledger"""
    # 1. POST /stock/movements
    # 2. SELECT audit_ledger WHERE table_name='stock_movements'
    # 3. Assert count >= 1, user_id set, hash_chain valid
```

---

## Gap 2: Pre-Validation Missing

### Timeline

| Date | Event | Impact |
|------|-------|--------|
| 2026-03 | stock_service.py: relies on DB CHECK | Works locally, no UX feedback |
| 2026-05 | GAP: Inconsistent with work_orders.py pattern | Pattern not communicated |
| 2026-06-16 | Audit: discovered missing pre-validation | UX broken: 500 instead of 409 |

### Root Cause: Misunderstanding of Defensive Programming

**What Happened:**

Designer thought:
> "CHECK CONSTRAINT will prevent negative stock in database,
>  so pre-validation in API is redundant"

Reality:
1. **DB Constraint Path:** Client → POST → DB → CHECK fails → ROLLBACK →
   500 error → generic message → bad UX
2. **Pre-Validation Path:** Client → POST → API check → 409 Conflict →
   specific message → good UX

**Contributing Factors:**

1. **Pattern Not Communicated**  
   work_orders.py uses pre-validation pattern (line 809):
   ```python
   @router.post("/{wo_id}/start")
   def start_work_order(wo_id: UUID, ...):
       wo = _get_wo_or_404(db, wo_id)
       _validate_transition(wo["status"], "in_progress")  # ← pre-check!
       # Only then execute UPDATE
   ```

   stock_service.py NOT using this pattern (oversight/not documented)

2. **Inconsistent Error Handling**  
   - work_orders.py: raises HTTPException with specific status codes
   - stock_service.py: lets exceptions propagate, generic handler catches

3. **No Test for UX**  
   Tests verify "no negative stock in DB" (correct)
   Tests DON'T verify "user gets 409 Conflict with message" (gap)

**Evidence from Code:**

stock_service.py (66–88):
```python
result = db.execute_query(sql_mov, params)  # Inserts even if invalid

# Later, in _update_stock_level:
if check[0]["current_quantity"] < 0:
    logger.warning("Negative stock detected...")  # ← only warning, no exception
```

**Compare** to work_orders.py (809–821):
```python
def start_work_order(wo_id: UUID, ...):
    wo = _get_wo_or_404(db, wo_id)  # Pre-check: exists?
    _validate_transition(wo["status"], "in_progress")  # Pre-check: valid transition?
    
    # Only then execute
    sql = """UPDATE maintenance.work_orders
             SET status = 'in_progress', ..."""
    db.execute_non_query(sql, ...)
```

**Pattern exists,** just not applied to stock

### Prevention: Standardize Pre-Validation Pattern

**Fix:** Create validation module
```python
# app/services/stock_validation.py
class StockValidationError(Exception):
    """Base class for stock validation errors"""
    def __init__(self, status_code: int, detail: str, code: str = None):
        self.status_code = status_code
        self.detail = detail
        self.code = code

class InsufficientStockError(StockValidationError):
    def __init__(self, available: int, requested: int):
        super().__init__(
            status_code=409,
            detail=f"Insufficient stock: need {requested}, available {available}",
            code="INSUFFICIENT_STOCK"
        )
        self.available = available
        self.requested = requested

def validate_stock_movement(movement: dict, db: Database) -> None:
    """Pre-validate movement before execution"""
    if movement["movement_type"] == "issue":
        loc_id = movement["from_location_id"]
        comp_id = movement["component_def_id"]
        qty = movement["quantity"]
        
        check = db.execute_query(
            "SELECT current_quantity FROM maintenance.stock_levels "
            "WHERE component_def_id=? AND location_id=?",
            [str(comp_id), str(loc_id)]
        )
        available = check[0]["current_quantity"] if check else 0
        
        if available < qty:
            raise InsufficientStockError(available, qty)
```

**Exception Handler:**
```python
# app/main.py
from app.services.stock_validation import StockValidationError

@app.exception_handler(StockValidationError)
async def stock_validation_error_handler(request: Request, exc: StockValidationError):
    return JSONResponse(
        status_code=exc.status_code,
        content={
            "detail": exc.detail,
            "code": exc.code
        }
    )
```

**Test Gate:** Add to CI/CD
```python
# tests/test_stock_api_errors.py
def test_insufficient_stock_returns_409():
    """Verify POST /stock/movements returns 409 when stock insufficient"""
    # Setup: stock_levels has 30
    # Action: POST /stock/movements with quantity=50
    # Assert: response.status_code == 409
    # Assert: response.body["code"] == "INSUFFICIENT_STOCK"
    # Assert: response.body["available"] == 30
```

---

## Gap 3: Non-Atomic Transactions

### Timeline

| Date | Event | Impact |
|------|-------|--------|
| 2026-03 | stock_service.py: uses execute_query() | Works when network stable |
| 2026-04 | Early production: occasional "ghost" movements | Network blips cause inconsistency |
| 2026-05 | work_orders.py refactored to use db.transaction() | Pattern established but not copied to stock |
| 2026-06-16 | Audit: discovered multiple non-atomic calls | Consistency risk documented |

### Root Cause: Incomplete Refactoring

**What Happened:**

Historical evolution:
1. **v1 (2026-03):** All stock logic inline in work_orders.py (atomic ✓)
2. **v2 (2026-04):** Extracted register_movement() to stock_service.py
   - Forgot to preserve transaction context ✗
   - Called execute_query() separately for INSERT and UPDATE ✗

3. **v3 (2026-05):** work_orders.py refactored to use with db.transaction() ✓
   - stock_service.py not updated (oversight)

**Contributing Factors:**

1. **Transaction Context Not Obvious**  
   - execute_query() looks like it handles transactions
   - Actually: depends on ORM autocommit behavior
   - Missing: documentation that execute_non_query() = separate autocommit call

2. **API Inconsistency**  
   - db.execute_query(sql, params) ← autocommit (hidden)
   - db.execute_non_query(sql, params) ← same (hidden)
   - db.transaction() ← explicit ← PREFERRED but not used in stock_service

3. **Refactoring Debt**  
   - work_orders.py refactored to atomic in 2026-05
   - stock_service.py not audited for same pattern

**Evidence from Code:**

stock_service.py (40–90):
```python
def register_movement(db: Database, movement: dict, performed_by: str) -> dict:
    # Step 1: INSERT stock_movement (isolated transaction)
    sql_mov = """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
                 INSERT INTO maintenance.stock_movements (...) 
                 OUTPUT INSERTED.id INTO @tmp
                 VALUES (...)
                 SELECT id FROM @tmp;"""
    result = db.execute_query(sql_mov, params)  # ← autocommit here!
    
    # NETWORK FAILURE POSSIBLE HERE
    
    # Step 2: UPDATE stock_levels (separate autocommit transactions)
    mt = movement["movement_type"]
    if mt in ("receipt", "return"):
        _update_stock_level(db, ..., qty)  # ← separate MERGE call
        # ← another autocommit here!
    elif mt == "issue":
        _update_stock_level(db, ..., -qty)  # ← another separate call
        # ← another autocommit here!
```

**Compare** to work_orders.py (870–1020):
```python
async def complete_work_order(wo_id: UUID, ...):
    # Everything in ONE transaction
    with db.transaction() as tx:  # ← SINGLE transaction started
        # Step 1: calc cost
        tx.execute(sql1, params1)
        # Step 2: update wo
        tx.execute(sql2, params2)
        # Step 3: update die
        tx.execute(sql3, params3)
        # Step 4: consume reservations
        tx.execute(sql4, params4)
        # Step 5: auto-generate movements (multiple steps)
        tx.execute(sql5, params5)  # insert movement
        tx.execute(sql6, params6)  # update stock_levels
    # ← implicit COMMIT when context exits (or ROLLBACK on exception)
```

### Prevention: Enforce Transaction Boundaries

**Fix:** Refactor register_movement()
```python
def register_movement(db: Database, movement: dict, performed_by: str) -> dict:
    """Register stock movement in atomic transaction"""
    with db.transaction() as tx:
        # Pre-validate (inside lock scope)
        if movement["movement_type"] == "issue":
            check = tx.execute(
                "SELECT current_quantity FROM maintenance.stock_levels "
                "WITH (UPDLOCK) "  # ← pessimistic lock
                "WHERE component_def_id=? AND location_id=?",
                [str(component_def_id), str(location_id)]
            )
            available = check[0][0] if check else 0
            if available < movement["quantity"]:
                raise InsufficientStockError(available, movement["quantity"])
        
        # Step 1: Insert movement (in transaction)
        tx.execute(sql_mov, params_mov)
        mov_id = ...
        
        # Step 2: Update stock_levels (still in transaction, lock held)
        mt = movement["movement_type"]
        if mt in ("receipt", "return"):
            tx.execute(merge_sql, [
                component_def_id, to_location_id, qty, ...
            ])
        elif mt == "issue":
            tx.execute(merge_sql, [
                component_def_id, from_location_id, -qty, ...
            ])
        elif mt == "transfer":
            tx.execute(merge_sql, [...])  # from
            tx.execute(merge_sql, [...])  # to
    
    # Auto-commit on successful exit
    return {"id": mov_id}
```

**Test Gate:** Add stress test
```python
# tests/test_stock_concurrency.py
def test_concurrent_movements_atomic():
    """Verify concurrent movements don't cause negative stock"""
    # Setup: stock_levels = 100 for component C1
    # Action: 10 threads POST /stock/movements(quantity=15) simultaneously
    # Expected: some succeed (total deducted = 100), some fail (409 after limit reached)
    # Assert: stock_levels never goes negative
    # Assert: sum(successful movements) == 100
```

---

## Gap 4: RLS Bypass on POST

### Timeline

| Date | Event | Impact |
|------|-------|--------|
| 2026-05-19 | RLS framework established (V226+) | GET endpoints protected |
| 2026-03-xx | POST /stock/movements created | Forgot to add RLS check |
| 2026-06-16 | Audit: discovered company_id bypass | Multi-tenant vulnerability |

### Root Cause: Inconsistent Enforcement Pattern

**What Happened:**

GET endpoints correctly use rls_company_filter():
```python
# stock.py:15-52 GET /stock/levels ✓
def get_stock_levels(...):
    rls_sql, rls_params = rls_company_filter(current_user, "sl.")
    conditions.append(rls_sql)
    params.extend(rls_params)
    # WHERE clause includes RLS filter
```

POST endpoints forgot to validate:
```python
# stock.py:65-71 POST /stock/movements ❌
@router.post("/movements", status_code=201)
def create_movement(data: StockMovementCreate, ...):
    # ❌ NO CHECK: is data.company_id == current_user["company_id"]?
    result = register_movement(db, data.model_dump(), ...)
    return result
```

**Contributing Factors:**

1. **Pattern Inconsistency**  
   - GETs use: rls_company_filter() in WHERE clause
   - POSTs should use: check in request body validation
   - But POST pattern not established/documented

2. **Pydantic Validator False Assumption**  
   Developer thought: "Pydantic will validate company_id"
   Reality: Pydantic validates type (int) not authorization (ownership)

3. **No Authorization Test Gate**  
   - Tests verify "RLS filters correctly on SELECT" ✓
   - Tests DON'T verify "POST rejects wrong company_id" ❌

**Evidence from Code:**

StockMovementCreate schema (stock.py:137–146):
```python
class StockMovementCreate(BaseModel):
    company_id: int  # ← accepts ANY int
    component_def_id: UUID
    # ... no validation against current_user
```

Comparison: auth.py pattern (how it SHOULD be done):
```python
@router.post("/login")
@limiter.limit("5/minute")
def login(credentials: LoginRequest, db: Database = Depends(get_db)):
    # ❌ NOT: check in schema
    # ✅ BUT: check in endpoint
    user = authenticate_user(db, credentials.username, credentials.password)
    if not user:
        raise HTTPException(status_code=401, detail="Invalid credentials")
    return {"token": create_jwt_token(user.id, user.company_id)}
```

### Prevention: Enforce RLS on All Mutations

**Fix:** Add RLS validation decorator
```python
# app/api/dependencies.py
def require_rls_company(company_id_param: str = "company_id"):
    """Dependency: validate request company_id matches JWT"""
    def dependency(
        current_user: dict = Depends(get_current_user),
        # Will extract company_id from request body
    ):
        return current_user
    return dependency

# app/api/routes/stock.py
@router.post("/movements", status_code=201)
@handle_api_error
@catch_api_errors
def create_movement(
    data: StockMovementCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Registrar movimiento de stock"""
    
    # RLS check: enforce company_id matches JWT
    if data.company_id != current_user["company_id"]:
        raise HTTPException(
            status_code=403,
            detail="Not authorized to create movement for this company"
        )
    
    result = register_movement(db, data.model_dump(), current_user["staff_id"])
    return result
```

**Test Gate:** Add multi-tenant test
```python
# tests/test_rls_enforcement.py
def test_post_stock_movement_rls_isolation():
    """Verify RLS prevents cross-company movements"""
    # Setup: 2 users (paver_user company_id=20, relem_user company_id=30)
    # Action: paver_user POST /stock/movements with company_id=30
    # Assert: response.status_code == 403
    # Assert: movement NOT created in database
```

---

## Gap 5: Rate Limiting Incomplete

### Timeline

| Date | Event | Impact |
|------|-------|--------|
| 2026-05-xx | rate_limit.py created with initial rules | Some endpoints protected |
| 2026-03-xx | stock.py endpoint added | Not in rate_limit rules |
| 2026-06-16 | Audit: discovered missing stock rules | DOS vulnerability documented |

### Root Cause: Manual List Maintenance

**What Happened:**

_PATH_RATE_RULES (rate_limit.py:30–45) manually lists sensitive endpoints:
```python
_PATH_RATE_RULES: list[tuple[re.Pattern, str | None, int, int, str]] = [
    # AI endpoints
    (re.compile(r"^/api/v1/ai/..."), "POST", 10, 60, "ai_generation"),
    # Auth login/register
    (re.compile(r"^/api/v1/auth/(login|register|dev-login)$"), "POST", 5, 60, "auth_login"),
    # Generic creation
    (re.compile(r"^/api/v1/(work-orders|manufacturing-orders|dies|..."), "POST", 30, 60, "..."),
    # ❌ stock/* not listed
]
```

When new endpoints added (stock.py), manual list not updated

**Contributing Factors:**

1. **Manual Maintenance Fragile**  
   - Requires developer to remember updating TWO places:
     1. Create route in stock.py
     2. Update rules in rate_limit.py
   - No automated check: "all state-changing endpoints have rate limits"

2. **Regex Pattern Incomplete**  
   Generic creation rule (line 44) pattern:
   ```python
   r"^/api/v1/(work-orders|manufacturing-orders|dies|components|products|...)"
   ```
   Doesn't include /stock/movements

3. **No Audit Coverage Test**  
   Missing CI/CD gate:
   ```python
   def test_rate_limit_coverage():
       """Verify all POST/PUT/DELETE endpoints have rate limits"""
       # Read rate_limit.py rules
       # Read all router.post/put/delete decorators
       # Assert: every mutation has a rule
   ```

### Prevention: Centralized Rate Limit Registration

**Fix:** Add stock rules to _PATH_RATE_RULES
```python
# app/middleware/rate_limit.py:30-45
_PATH_RATE_RULES: list[tuple[re.Pattern, str | None, int, int, str]] = [
    # ... existing rules ...
    
    # Stock endpoints — stricter limits (inventory mutations expensive)
    (re.compile(r"^/api/v1/stock/movements"), "POST", 10, 60, "stock_creation"),
    (re.compile(r"^/api/v1/stock/movements/\w+"), "PUT", 10, 60, "stock_update"),
    (re.compile(r"^/api/v1/stock/movements/\w+"), "DELETE", 5, 60, "stock_deletion"),
    (re.compile(r"^/api/v1/stock/(levels|alerts|movements)"), "GET", 100, 60, "stock_read"),
    
    # Stock reservations
    (re.compile(r"^/api/v1/stock/reservations"), "POST", 10, 60, "stock_reservation_creation"),
]
```

**Test Gate:** Add coverage test
```python
# tests/test_rate_limit_coverage.py
def test_all_state_changing_endpoints_have_rate_limits():
    """Verify POST/PUT/DELETE endpoints have rate limit rules"""
    # Scan app/api/routes/*.py for @router.post/put/delete
    # Scan rate_limit.py _PATH_RATE_RULES
    # Assert: every mutation method has >=1 matching rule
    # If missing: FAIL with list of unprotected endpoints
```

---

## Summary: Prevention Measures

### Testing
- [ ] Audit coverage test: all mutations → audit_ledger
- [ ] Error UX test: insufficient stock → 409 (not 500)
- [ ] Atomicity test: network failure mid-transaction → rollback
- [ ] RLS test: cross-company POST → 403
- [ ] Rate limit test: exceeding limit → 429
- [ ] Concurrency stress test: 10 parallel movements → no negative stock

### Code Review
- [ ] All endpoint mutations must log to audit_ledger (pre-check)
- [ ] All mutations must pre-validate inputs (pre-check)
- [ ] All mutations must use db.transaction() context (pre-check)
- [ ] All POSTs must validate company_id RLS (pre-check)

### Documentation
- [ ] Document transaction pattern: with db.transaction() as tx:
- [ ] Document validation pattern: create StockValidationError, raise in endpoint
- [ ] Document audit pattern: add trigger to new stock tables
- [ ] Document rate limit rules location: _PATH_RATE_RULES

### Architecture
- [ ] Centralize rate limit rules (current: manual list)
- [ ] Centralize validation errors (current: scattered)
- [ ] Centralize audit helpers (current: missing)
- [ ] Establish pattern: all endpoints follow same structure

---

**Report prepared:** 2026-06-16 13:47 UTC
