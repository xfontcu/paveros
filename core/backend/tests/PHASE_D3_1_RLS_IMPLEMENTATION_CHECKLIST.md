# PHASE D3.1: RLS Implementation Verification Checklist

**Objective**: Verify that RLS framework components are correctly implemented before running tests.

**Date**: 2026-06-15  
**Status**: PRE-EXECUTION VERIFICATION  
**Time**: 10 minutes

---

## Checklist 1: RLS Decorator Framework

### File: `app/security/rls_decorator.py`

- [ ] **File exists** at `F:/PaverOS/GrupoPaver/core/backend/app/security/rls_decorator.py`
  ```bash
  # Verify
  ls -la F:\PaverOS\GrupoPaver\core\backend\app\security\rls_decorator.py
  # Should show file exists
  ```

- [ ] **RLSFilterBuilder class exists**
  ```python
  # Check in file:
  class RLSFilterBuilder:
      def __init__(self, current_user: dict, allow_cross_company_level: int = 5):
      def add_table_filter(self, table_name: str, ...) -> Tuple[str, list]:
      def get_filter(self, table_name: str) -> Tuple[str, list]:
      def audit_log(self, db_connection=None):
  ```
  - [ ] Constructor accepts `current_user` dict and `allow_cross_company_level`
  - [ ] Method `add_table_filter()` returns `(where_clause, params)` tuple
  - [ ] Method generates parameterized WHERE: `"company_id = ?"` with `[user.company_id]`
  - [ ] L5 users return `"1=1"` with `[]` params (bypass with logging)

- [ ] **SQLValidator class exists**
  ```python
  class SQLValidator:
      DANGEROUS_PATTERNS = [r"\bUNION\b", r"\bINTERSECT\b", ...]
      @classmethod
      def validate_where_clause(cls, where_clause: str, ...) -> bool:
      @classmethod
      def validate_parameter_types(cls, params: list) -> bool:
  ```
  - [ ] Blocks UNION, subqueries, comment injection
  - [ ] Validates parameter types (no objects, only primitives)

- [ ] **@rls_required decorator exists**
  ```python
  def rls_required(*table_names: str, company_id_column: str = "company_id", allow_cross_company: bool = True):
      def decorator(func: Callable) -> Callable:
          async def wrapper(*args, **kwargs):
              # Extract current_user, build filters, inject into kwargs
  ```
  - [ ] Decorator extracts `current_user` from kwargs
  - [ ] Creates `RLSFilterBuilder` for each table
  - [ ] Injects `current_user["rls_filters"]` dict into function
  - [ ] Logs RLS decisions

- [ ] **check_company_match() function exists**
  ```python
  def check_company_match(current_user: dict, record_company_id: int) -> bool:
      # L5+ bypass (logged)
      # L1-L4: enforce company match or raise HTTPException(403)
  ```
  - [ ] Allows L5+ users with logging
  - [ ] Blocks L1-L4 users with 403 Forbidden

---

## Checklist 2: Endpoint Integration

### File: `app/api/routes/paveros/component_instances_paveros.py`

- [ ] **File exists**
  ```bash
  ls -la F:\PaverOS\GrupoPaver\core\backend\app\api\routes\paveros\component_instances_paveros.py
  ```

- [ ] **Imports are correct**
  ```python
  from app.api.dependencies import get_current_user, require_permission, rls_company_filter
  from app.api.error_handler_fixed import catch_api_errors
  from app.database import Database, get_db
  ```
  - [ ] `rls_company_filter` function imported
  - [ ] `get_current_user` imported

- [ ] **Endpoint: GET /component-instances**
  ```python
  @router.get("/component-instances", ...)
  @handle_api_error
  @catch_api_errors
  def list_component_instances(
      quality_status: Optional[str] = Query(None, ...),
      component_def_id: Optional[str] = Query(None, ...),
      db: Database = Depends(get_db),
      current_user: dict = Depends(get_current_user),
  ):
  ```
  - [ ] Route path is `/component-instances` (no RLS decorator here — uses function call instead)
  - [ ] Receives `current_user` via `Depends(get_current_user)`
  - [ ] Receives `db` via `Depends(get_db)`

- [ ] **RLS filter is applied (line ~58)**
  ```python
  rls_sql, rls_params = rls_company_filter(current_user, "ci.")
  
  conds = [rls_sql]
  params: list = list(rls_params)
  
  # ... more conditions ...
  
  where = " AND ".join(conds)
  return db.execute_query(
      f"""SELECT ... FROM engineering.component_instances ci
          WHERE {where}
          ORDER BY ci.created_at DESC""",
      params,
  )
  ```
  - [ ] Calls `rls_company_filter(current_user, "ci.")` at start
  - [ ] Uses returned `rls_sql` and `rls_params` in query
  - [ ] Parameterizes query properly (no f-string injection)
  - [ ] Passes `params` list to `execute_query()`

- [ ] **Endpoint: POST /component-instances/{instance_id}/release**
  ```python
  @router.post("/component-instances/{instance_id}/release", ...)
  @handle_api_error
  @catch_api_errors
  def release_component_instance(
      instance_id: str,
      data: ComponentInstanceQualityReleaseRequest,
      db: Database = Depends(get_db),
      current_user: dict = Depends(require_permission("quality.approve")),
  ):
  ```
  - [ ] Route requires `require_permission("quality.approve")`
  - [ ] Fetches component instance by ID
  - [ ] Checks quality_status is "quality_hold"
  - [ ] Updates via parameterized query (no SQL injection)

---

## Checklist 3: Dependencies & Authentication

### File: `app/api/dependencies.py`

- [ ] **get_current_user() function exists**
  ```python
  async def get_current_user(request: Request) -> dict:
      # Extracts JWT from cookie/header
      # Returns: {staff_id, company_id, security_level, roles, ...}
  ```
  - [ ] Returns dict with `company_id` field
  - [ ] Returns dict with `security_level` field (1-5)
  - [ ] Returns dict with `staff_id` field

- [ ] **rls_company_filter() function exists**
  ```python
  def rls_company_filter(current_user: dict, table_prefix: str = "") -> Tuple[str, list]:
      # Returns: ("company_id = ?", [user.company_id])
      # Or: (f"{table_prefix}company_id = ?", [user.company_id])
  ```
  - [ ] Returns parameterized WHERE clause with `?` placeholder
  - [ ] Includes `table_prefix` if provided (e.g., "ci.company_id = ?")
  - [ ] Returns params as list (not dict)

- [ ] **require_permission() decorator exists** (for quality.approve)
  ```python
  def require_permission(permission_name: str):
      def dependency(current_user: dict = Depends(get_current_user)) -> dict:
          # Check current_user has permission_name
          # Return current_user or raise HTTPException(403)
  ```

---

## Checklist 4: Database Configuration

### SQL Server RLS Policy

- [ ] **RLS policy exists** on `engineering.component_instances`
  ```sql
  -- Execute in SQL Server Management Studio:
  USE PaverBD;
  SELECT name, is_enabled FROM sys.security_policies
  WHERE object_id IN (
      SELECT object_id FROM sys.tables WHERE name = 'component_instances'
  );
  -- Should return 1 row with is_enabled = 1
  ```

- [ ] **RLS predicate exists**
  ```sql
  SELECT predicate_definition, predicate_type
  FROM sys.security_predicates
  WHERE object_id = OBJECT_ID('engineering.component_instances');
  -- Should show: company_id = CONVERT(INT, SESSION_CONTEXT(...)) or similar
  -- predicate_type = 1 (FILTER)
  ```

- [ ] **Session context is set**
  ```sql
  -- In your database connection (before RLS query):
  EXEC sp_set_session_context @key=N'company_id', @value=20;
  -- Then RLS automatically filters to company_id=20
  ```

- [ ] **Audit log table exists**
  ```sql
  SELECT * FROM dome_sec.rls_audit_log LIMIT 1;
  -- Should show columns: audit_id, timestamp, staff_id, security_level, 
  --                      table_name, company_id, rls_decision, where_clause, ...
  ```

---

## Checklist 5: Test Data Prerequisites

### Data Verification

- [ ] **Pàver company (20) has 28+ component instances**
  ```sql
  USE PaverBD;
  SELECT COUNT(*) as count FROM engineering.component_instances
  WHERE company_id = 20;
  -- Should return: 28 or more
  ```

- [ ] **Relem company (30) has 0 component instances**
  ```sql
  SELECT COUNT(*) as count FROM engineering.component_instances
  WHERE company_id = 30;
  -- Should return: 0
  ```

- [ ] **Fontime company (40) has 0 component instances**
  ```sql
  SELECT COUNT(*) as count FROM engineering.component_instances
  WHERE company_id = 40;
  -- Should return: 0
  ```

- [ ] **Test users exist in dome_iam.users** (or will be created in tests)
  ```sql
  SELECT id, email, company_id FROM dome_iam.users
  WHERE email IN ('user@paver.es', 'user@relem.es', 'user@fontime.es');
  -- If empty, test will use mock users
  ```

---

## Checklist 6: Test Framework

- [ ] **pytest is installed**
  ```bash
  cd F:\PaverOS\GrupoPaver\core\backend
  pip list | grep pytest
  # Should show: pytest (any recent version)
  ```

- [ ] **FastAPI TestClient works**
  ```bash
  python -c "from fastapi.testclient import TestClient; print('OK')"
  # Should output: OK
  ```

- [ ] **pytest fixtures work**
  ```bash
  pytest --fixtures | grep "user_paver"
  # Should find: user_paver_company_20 fixture (may be empty before test import)
  ```

---

## Checklist 7: Application Configuration

### Backend .env

- [ ] **Backend can start**
  ```bash
  cd F:\PaverOS\GrupoPaver\core\backend
  python -m app.main  # or: uvicorn app.main:app --reload
  # Should start without errors (CTRL+C to stop)
  ```

- [ ] **Database connection works**
  ```bash
  python -c "from app.database import db; db.execute_query('SELECT 1'); print('OK')"
  # Should output: OK
  ```

- [ ] **JWT/Auth endpoint exists**
  ```bash
  curl http://127.0.0.1:8012/api/v1/auth/me -v 2>&1 | grep -i "401\|200\|unauthorized"
  # Should return: 401 Unauthorized (since no auth header)
  # NOT: 404 Not Found
  ```

---

## Pre-Execution Verification Script

```bash
#!/bin/bash
# Run this to verify all components before executing tests

echo "PHASE D3.1 PRE-EXECUTION VERIFICATION"
echo "========================================"

# 1. Check RLS decorator file
echo ""
echo "[1/7] Checking RLS decorator file..."
if [ -f "F:/PaverOS/GrupoPaver/core/backend/app/security/rls_decorator.py" ]; then
    echo "  ✓ RLS decorator exists"
    grep -q "class RLSFilterBuilder" && echo "  ✓ RLSFilterBuilder class found"
    grep -q "def rls_required" && echo "  ✓ @rls_required decorator found"
    grep -q "def check_company_match" && echo "  ✓ check_company_match function found"
else
    echo "  ✗ CRITICAL: RLS decorator file missing!"
    exit 1
fi

# 2. Check component_instances endpoint
echo ""
echo "[2/7] Checking component_instances endpoint..."
if grep -q "rls_company_filter" F:/PaverOS/GrupoPaver/core/backend/app/api/routes/paveros/component_instances_paveros.py 2>/dev/null; then
    echo "  ✓ RLS filter applied in endpoint"
else
    echo "  ✗ WARNING: rls_company_filter not found in endpoint"
fi

# 3. Check pytest
echo ""
echo "[3/7] Checking pytest installation..."
pip list 2>/dev/null | grep -q pytest && echo "  ✓ pytest installed" || echo "  ✗ pytest not found"

# 4. Check test file
echo ""
echo "[4/7] Checking test suite file..."
if [ -f "F:/PaverOS/GrupoPaver/core/backend/tests/test_phase_d3_1_rls_isolation.py" ]; then
    echo "  ✓ Test suite exists"
    grep -q "class TestRLSFilterBuilderIsolation" && echo "  ✓ RLS filter tests found"
    grep -q "class TestComponentInstancesEndpointIsolation" && echo "  ✓ Endpoint isolation tests found"
else
    echo "  ✗ CRITICAL: Test suite file missing!"
    exit 1
fi

# 5. Check SQL verification script
echo ""
echo "[5/7] Checking SQL verification script..."
if [ -f "F:/SQL-Scripts/PHASE_D3_1_RLS_Verification.sql" ]; then
    echo "  ✓ SQL verification script exists"
else
    echo "  ✗ WARNING: SQL script not found"
fi

# 6. Check documentation
echo ""
echo "[6/7] Checking documentation..."
for doc in "PHASE_D3_1_TEST_EXECUTION_GUIDE.md" "PHASE_D3_1_EXECUTIVE_SUMMARY.md"; do
    if [ -f "F:/PaverOS/GrupoPaver/core/backend/tests/$doc" ]; then
        echo "  ✓ $doc exists"
    else
        echo "  ✗ Missing: $doc"
    fi
done

# 7. Quick database check
echo ""
echo "[7/7] Checking database connectivity..."
sqlcmd -S PAVER-TEC-6 -d PaverBD -Q "SELECT 'OK'" 2>/dev/null | grep -q "OK" && echo "  ✓ Database accessible" || echo "  ✗ Database not accessible"

echo ""
echo "========================================"
echo "PRE-EXECUTION VERIFICATION COMPLETE"
echo "========================================"
```

---

## Pre-Test Checklist (Day-of-Execution)

### 1 hour before execution:

- [ ] Review all documentation (10 min)
- [ ] Verify RLS decorator code is correct (5 min)
- [ ] Verify endpoint has rls_company_filter call (5 min)
- [ ] Verify test data exists (company 20=28, 30=0, 40=0) (10 min)
- [ ] Verify database RLS policy is enabled (5 min)
- [ ] Gather test team and assign roles (5 min)
- [ ] Prepare sign-off sheets (5 min)

### 30 minutes before execution:

- [ ] Start test environment
  - [ ] Database is online and healthy
  - [ ] Backend can start (test: `python -m app.main` then CTRL+C)
  - [ ] No critical errors in logs

### 15 minutes before execution:

- [ ] Open SSMS and prepare RLS verification script
- [ ] Open terminal and navigate to backend directory
- [ ] Have pytest ready to run
- [ ] Print sign-off documents (4 copies)
- [ ] Open executable guide document

### 5 minutes before execution:

- [ ] Team huddle (5 minutes)
  - [ ] Review test timeline (30 minutes total)
  - [ ] Assign roles: Runner, Scribe, Reviewer, Approver
  - [ ] Confirm escalation contacts
  - [ ] Confirm rollback procedure (if needed)

---

## If Any Verification FAILS

### RLS Decorator Missing or Incomplete

❌ **Issue**: RLSFilterBuilder not found or incomplete

**Action**:
1. Check file: `F:/PaverOS/GrupoPaver/core/backend/app/security/rls_decorator.py`
2. Verify against code sample in `PHASE_D3_1_EXECUTIVE_SUMMARY.md`
3. If missing methods: Consult Security Team
4. If incomplete: DO NOT PROCEED — escalate

### rls_company_filter Not Called in Endpoint

❌ **Issue**: Endpoint doesn't call rls_company_filter

**Action**:
1. Check line ~58 in `component_instances_paveros.py`
2. Must have: `rls_sql, rls_params = rls_company_filter(current_user, "ci.")`
3. If missing: Add before query execution
4. If exists but not used: Verify it's in WHERE clause

### Test Data Missing

❌ **Issue**: Pàver company has < 28 components

**Action**:
1. Insert test data:
   ```sql
   -- In SQL Server, add components to company_id=20
   INSERT INTO engineering.component_instances (...)
   VALUES (...)  -- repeat 28 times
   ```
2. Or run test with mock data (tests use @patch by default)
3. Verify count before test: `SELECT COUNT(*) FROM engineering.component_instances WHERE company_id=20`

### Database RLS Policy Disabled

❌ **Issue**: RLS policy not enabled

**Action**:
1. Check: `SELECT is_enabled FROM sys.security_policies WHERE name LIKE '%component%'`
2. If disabled, enable:
   ```sql
   ALTER SECURITY POLICY rls_component_instances_company_filter STATE = ON;
   ```
3. Verify re-enabled before test

---

## Final Verification Before Execution

| Item | Status | Verified By | Time |
|------|--------|-------------|------|
| RLS decorator framework | ✓ | _________ | _____ |
| Endpoint RLS integration | ✓ | _________ | _____ |
| Test data exists (28,0,0) | ✓ | _________ | _____ |
| Database RLS policy | ✓ | _________ | _____ |
| Test suite ready | ✓ | _________ | _____ |
| pytest installed | ✓ | _________ | _____ |
| Backend functional | ✓ | _________ | _____ |
| All docs reviewed | ✓ | _________ | _____ |
| Team assembled | ✓ | _________ | _____ |
| Escalation contacts ready | ✓ | _________ | _____ |

---

**Status**: ✓ READY FOR EXECUTION  
**Date**: 2026-06-15  
**Time to Test**: ~30 minutes

---

**PROCEED TO PHASE D3.1 EXECUTION GUIDE**
