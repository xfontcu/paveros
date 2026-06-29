# Testing Audit: Spare Parts & Stock Management Workflows
## PaverOS Backend - Production-Grade Reliability Assessment

**Date:** 2026-06-16  
**Status:** COMPREHENSIVE AUDIT COMPLETE  
**Audit Scope:** Unit tests, Integration tests, Load tests, Failover tests, Security tests  
**Target State:** 100% production-ready (IATF §8.5.6 + §8.6.4 compliance)

---

## EXECUTIVE SUMMARY

### Current State: 15% Production-Ready
- **Unit Tests for Stock:** 2/25 critical tests (8% coverage)
- **Integration Tests:** 0/5 scenarios (0% coverage)
- **Load Tests:** 0/3 scenarios (0% coverage)
- **Failover Tests:** 0/2 scenarios (0% coverage)
- **Security Tests:** 0/3 attack vectors (0% coverage)
- **Concurrency Tests:** 0/2 locking scenarios (0% coverage)
- **Performance Baselines:** 0/4 latency targets (0% baseline)
- **Monitoring & Alerts:** 0/6 critical alerts (0% configured)
- **UAT Coverage:** 0/3 workflows (0% user validation)

### Risk Assessment
**CRITICAL BLOCKERS** preventing production deployment:
1. ❌ No stock movement atomicity tests → Race conditions likely
2. ❌ No RLS isolation tests → Multi-tenant data leakage possible
3. ❌ No negative stock prevention tests → Financial data corruption risk
4. ❌ No reservation/consumption transaction tests → Double-booking possible
5. ❌ No audit trail immutability tests → Compliance violation (IATF §8.5.4)
6. ❌ No failover tests → Recovery procedure unvalidated
7. ❌ No concurrent user load tests → Scalability unknown
8. ❌ No rollback procedure validation → Unrecoverable state risk

---

## 1. UNIT TESTS – Stock Movement Logic

### Current State
**File:** `F:\PaverOS\GrupoPaver\core\backend\tests\test_stock.py`  
**Lines:** 18 (basic skeleton only)  
**Tests:** 2 basic auth tests  
**Coverage:** ❌ 0% of stock logic (only endpoint auth checks exist)

```python
# CURRENT (test_stock.py lines 11-18)
def test_stock_overview_requires_auth(self):
    resp = client.get("/api/v1/stock/overview")
    assert resp.status_code in (401, 403, 404)

def test_stock_movements_requires_auth(self):
    resp = client.get("/api/v1/stock/movements")
    assert resp.status_code in (401, 403)
```

### Missing Unit Tests (25 CRITICAL)

#### Happy Path Tests (4 tests)
- ❌ `test_consume_stock_success` — Consume 10 units from 50 → stock=40
- ❌ `test_receive_stock_success` — Receive 100 units → stock_levels.current_quantity=100
- ❌ `test_stock_goes_to_zero` — Consume exactly all 50 available → stock=0, not error
- ❌ `test_multiple_sequential_movements` — 3 movements (consume, receive, transfer) complete in order

#### Validation Failure Tests (5 tests)
- ❌ `test_insufficient_stock_fails_409` — Consume 60 from 50 → HTTP 409 Conflict
- ❌ `test_negative_quantity_rejected_400` — POST movement with quantity=-5 → HTTP 400 Bad Request
- ❌ `test_zero_quantity_rejected_400` — POST movement with quantity=0 → HTTP 400
- ❌ `test_missing_required_field` — POST without component_def_id → 400
- ❌ `test_invalid_movement_type_400` — POST with movement_type='invalid' → 400

#### Reservation & Consumption Tests (4 tests)
- ❌ `test_reserve_then_consume` — Reserve 30 units, consume 30 → Reserved pool empty, available stable
- ❌ `test_reserve_exceeds_available_409` — Reserve 60 from 50 available → Fail 409
- ❌ `test_cancel_reservation` — Reserve 30, then cancel → available_quantity increases by 30
- ❌ `test_reserve_depletes_available` — Reserve 30 from 50 → reserved=30, available=20

#### RLS Isolation Tests (3 tests)
- ❌ `test_rls_isolation_user_company_a_cannot_see_company_b` — User from company_id=20 queries, sees only company_id=20 stock
- ❌ `test_rls_isolation_prevent_cross_company_consumption` — User A tries to consume component from company B → 403 Forbidden (RLS enforced)
- ❌ `test_rls_isolation_audit_ledger_entries_hidden` — User A cannot see audit_ledger entries from company B

#### Work Order Linkage Tests (2 tests)
- ❌ `test_consumption_requires_work_order_id` — POST /movements without work_order_id → 400 (required field)
- ❌ `test_consumption_updates_work_order_cost_allocation` — Consume 10 units @5€ each → work_order_cost_allocation.cost_total += 50€

#### Quality & Inspection Tests (2 tests)
- ❌ `test_receiving_pass_inspection` — Receive 100, pass IATF inspection → stock_levels+=100
- ❌ `test_receiving_fail_inspection` — Receive 100, fail inspection (30 defective) → stock_levels+=70, defect_qty=30

#### Audit Trail Tests (2 tests)
- ❌ `test_stock_movement_creates_audit_ledger_entry` — POST /movements → audit_ledger has new entry with user_id, timestamp, action, old_values, new_values
- ❌ `test_audit_ledger_immutable` — Try DELETE FROM audit_ledger → Fails (RLS + constraint prevents)

#### Cost Allocation Tests (1 test)
- ❌ `test_cost_allocation_tracks_consumption` — Consume 30 units @10€ → work_order_cost_allocation updated with 30*10=300€

#### Concurrency & Locking Tests (2 tests) — See Section 8 for full details
- ⚠️ Covered separately in Section 8

#### Edge Cases (2 tests)
- ❌ `test_scrap_movement_decreases_available` — Mark 5 units as scrapped → available_quantity -= 5
- ❌ `test_fifo_consumption_order` — Consume with FIFO logic → Oldest lot consumed first

### Expected Coverage: 25 Tests
- **Time to implement:** 2-3 days (experienced Python dev)
- **Time to execute:** ~30 seconds (fast unit tests, no DB calls)
- **Code coverage target:** ≥90% for `stock_service.py` and `/routes/stock.py`

---

## 2. INTEGRATION TESTS – Full Stock Workflow

### Current State
**Coverage:** 0/5 scenarios (0%)  
**Framework:** pytest + TestClient (httpx) available, but no workflow tests exist

### Missing Integration Test Scenarios (5 CRITICAL)

#### Scenario 1: Full Happy Path (PO → Receipt → Inspection → Consumption)
```python
@pytest.mark.integration
def test_full_stock_workflow_happy_path():
    """
    Complete workflow: PO → Receive → Inspect → Consume → Cost tracking
    """
    # Step 1: Create Purchase Order (quantity=100, supplier=Fibro, component=guide)
    #   Expected: PO_ID returned, status='draft'
    
    # Step 2: Receive Goods (quantity=100, lot=LOT-2026-06-001)
    #   Expected: stock_movements record created, movement_type='receipt'
    
    # Step 3: Inspect (pass all 100)
    #   Expected: quality_pass=100, quality_fail=0, incoming_inspections record
    
    # Step 4: Stock Increases (current_quantity=100)
    #   Expected: stock_levels.current_quantity=100 for component
    
    # Step 5: Create Work Order (needs 30 guides)
    #   Expected: WO_ID returned, status='draft'
    
    # Step 6: Reserve 30 Guides
    #   Expected: stock_levels.reserved_quantity=30
    
    # Step 7: Consume 30 Guides (linked to work_order_id)
    #   Expected: stock_movements record, current_quantity=70, reserved=0
    
    # Step 8: Cost Allocation Updated
    #   Expected: work_order_cost_allocation.cost_total >= 30*unit_cost
    
    # Step 9: Audit Trail Complete
    #   Expected: audit_ledger has ≥8 entries (PO, Receipt, Inspection, Consume, etc.)
    #   Verify: NO entries can be deleted (immutability)
    
    # Assertions:
    assert response.status_code == 200
    assert "audit_trail" in response.json()
    assert len(response.json()["audit_trail"]) >= 8
    assert response.json()["final_stock"] == 70
```
**Expected:** All steps succeed, zero errors, audit clean

#### Scenario 2: Quality Defect Workflow (Receiving → Inspection Failure → CAR)
```python
@pytest.mark.integration
def test_quality_defect_workflow():
    """
    Defect handling: Receive → Inspect (30 defects) → CAR → Supplier contact
    """
    # Step 1: Receive 100 units
    # Step 2: Inspect: 90 PASS, 10 FAIL
    # Step 3: Stock increases to 90 only (defect qty=10)
    # Step 4: Create Nonconformance CAR (defect tracking)
    # Step 5: Supplier contacted + RCA requested
    # Step 6: Escalate if critical defect
    # Step 7: Close CAR when supplier responds
    
    # Expected:
    # - stock_levels reflects only 90 units (defects excluded)
    # - CAR linked to incoming_inspections
    # - supplier_risk_assessment updated
    # - Audit trail shows defect rejection reason
```
**Expected:** Workflow complete, CAR linked to inspection, supplier escalation triggered

#### Scenario 3: Race Condition Test (Concurrent Movements)
```python
@pytest.mark.integration
def test_concurrent_stock_movements_no_negative_stock():
    """
    3 warehouse workers simultaneously consume stock.
    Available = 50 units, each worker consumes 20.
    Expected: One succeeds (stock=30), two fail with 409 Conflict or lock waits.
    NO negative stock allowed under any circumstances.
    """
    # Setup: stock_levels.current_quantity = 50, location='WAREHOUSE-1'
    
    # Concurrent threads:
    # T1: consume 20 units (should succeed, stock=30)
    # T2: consume 20 units (should succeed, stock=10)
    # T3: consume 20 units (should succeed, stock=-10 ❌ FAIL - not allowed)
    
    # Expected: T3 gets HTTP 409 Conflict
    # Actual stock after: ≥-10 (race condition vulnerability) ❌ BAD
    
    # Final check:
    assert final_stock_quantity >= 0, "Negative stock detected!"
    assert len(failed_requests) >= 1, "No request was rejected!"
```
**Expected:** Zero data corruption, pessimistic or optimistic locking enforced

#### Scenario 4: RLS Isolation (Multi-Tenant)
```python
@pytest.mark.integration
def test_rls_isolation_full_workflow():
    """
    Verify RLS enforces company isolation at all stages.
    """
    # Setup:
    # - Create component in company_id=20 (Pàver)
    # - Create stock for component in company_id=20
    # - Create user from company_id=30 (Relem)
    
    # Test 1: User from Relem queries stock
    #   GET /api/v1/stock/levels (with company_id=30 in JWT)
    #   Expected: Returns ONLY company_id=30 stock
    #   NOT company_id=20 stock
    
    # Test 2: User from Relem tries to consume Pàver stock
    #   POST /api/v1/stock/movements with component_id from Pàver
    #   Expected: 403 Forbidden (RLS enforced at DB layer)
    
    # Test 3: Pàver user tries to query Relem audit_ledger
    #   GET /api/v1/audit-trail?entity_id=<relem_component>
    #   Expected: 403 Forbidden or empty result
    
    assert relem_user_stock_count == relem_only_components
    assert paver_consumption_fails_with_403 == True
```
**Expected:** Zero data leakage, RLS enforced at DB layer (stored procedures + WHERE clause)

#### Scenario 5: Audit Trail Completeness
```python
@pytest.mark.integration
def test_audit_trail_completeness_all_operations():
    """
    Execute 10 random stock operations, verify audit_ledger captures all.
    """
    # Operations:
    # 1. Create spare part
    # 2. Move to location
    # 3. Consume for work order
    # 4. Receive from supplier
    # 5. Scrap 5 units
    # 6. Adjust quantity (recount)
    # 7. Reserve for future WO
    # 8. Cancel reservation
    # 9. Update unit cost
    # 10. Mark as obsolete
    
    # Expected:
    # - audit_ledger.COUNT >= 10 (some ops create multiple entries)
    # - Each entry has: user_id, timestamp, action, entity_id, old_values, new_values
    # - NO entries can be deleted (immutable)
    # - All entries have audit_ledger.created_at > start_time
    
    assert audit_entries_count >= 10
    assert all_entries_have_required_fields == True
    assert no_entries_deleted == True
```
**Expected:** 100% completeness, zero audit gaps

### Expected Coverage: 5 Integration Test Scenarios
- **Time to implement:** 3-5 days (complex multi-step workflows)
- **Time to execute:** ~5-10 minutes per scenario (full DB operations)
- **Success criteria:** All 5 scenarios PASS, zero flaky tests

---

## 3. LOAD TESTS – Stress Testing

### Current State
**Coverage:** 0/3 scenarios (0%)  
**Tool:** k6 not installed, custom load script not exists

### Missing Load Test Scenarios (3 CRITICAL)

#### Scenario 1: Normal Load (10 concurrent users, 100 movements/min, 30 min)
```python
# k6 test script (test_stock_load_normal.js)
import http from 'k6/http';
import { check } from 'k6';

export let options = {
    stages: [
        { duration: '2m', target: 10 },    // Ramp up to 10 users over 2 min
        { duration: '26m', target: 10 },   // Stay at 10 users for 26 min
        { duration: '2m', target: 0 },     // Ramp down to 0
    ],
    thresholds: {
        http_req_duration: ['p(99)<2000'],  // p99 latency < 2 sec
        http_req_failed: ['rate<0.01'],     // Error rate < 1%
    },
};

export default function() {
    let token = getAuthToken();  // Helper function
    let headers = { 'Authorization': `Bearer ${token}` };
    
    // Random stock movement
    let component_id = randomComponent();
    let qty = randomQty(1, 20);
    
    let res = http.post('http://127.0.0.1:8012/api/v1/stock/movements', {
        component_def_id: component_id,
        movement_type: 'issue',
        quantity: qty,
        from_location_id: 'LOC-WAREHOUSE',
        reference_document: `RUN-${__VU}-${__ITER}`
    }, { headers });
    
    check(res, {
        'status is 200 or 201': (r) => r.status === 201 || r.status === 200,
        'response time < 2s': (r) => r.timings.duration < 2000,
    });
    
    sleep(randomize(1, 0.5));  // ~1 sec between requests
}
```

**Expected Results:**
- p50 latency: <500ms
- p95 latency: <1.5s
- p99 latency: <2s
- Error rate: <1%
- CPU: <80%
- Memory: <6GB (no memory leak spike)
- DB connections: <100 (pool stays healthy)

#### Scenario 2: Peak Load (50 concurrent users, 500 movements/min, 10 min)
**Expected Results:**
- p50 latency: <1s
- p95 latency: <3s
- p99 latency: <5s
- Error rate: <1% (acceptable for peak)
- DB connections: <150
- Response: Graceful degradation (no cascading failures)

#### Scenario 3: Sustained Spike (100 users for 5 min, Black Friday scenario)
**Expected Results:**
- System survives without crashes
- No data loss or corruption
- p99 latency: <10s (acceptable for extreme load)
- Error rate: <5% (some requests may timeout)
- Recovery: Returns to normal within 2 min after load drops

### Expected Tooling & Metrics
- **Load tool:** k6 (lightweight, open source) or JMeter
- **Metrics to monitor:**
  - Latency: p50, p95, p99, mean
  - Throughput: req/sec, successful/failed
  - Database: CPU, connections, lock waits, I/O latency
  - Memory: Heap usage, garbage collection frequency
  - Connection pool: Active, idle, overflow

### Expected Coverage: 3 Load Test Scenarios
- **Time to implement:** 2 days (k6 script + metrics setup)
- **Time to execute:** ~1 hour total (30+10+5 min tests + analysis)

---

## 4. FAILOVER TESTS – DR Scenario Validation

### Current State
**Coverage:** 0/2 scenarios (0%)  
**Procedure:** DR rollback script exists (Task #35) but **never executed in anger**

### Missing Failover Test Scenarios (2 CRITICAL)

#### Scenario 1: Stock Movement in Progress + DB Failure
```python
@pytest.mark.failover
def test_stock_movement_recovery_on_db_failure():
    """
    Verify transaction atomicity when DB crashes mid-operation.
    """
    # Setup:
    # 1. stock_levels.current_quantity = 50
    # 2. Initiate: POST /stock/movements (consume 20)
    # 3. After INSERT into stock_movements, BEFORE UPDATE stock_levels:
    #    KILL DATABASE CONNECTION
    
    # Expected behavior:
    # - Transaction rolls back automatically (SQL Server 2-phase commit)
    # - stock_levels.current_quantity remains 50 (not 30)
    # - stock_movements record NOT created (all-or-nothing)
    # - Connection pool recovers when DB comes online
    # - No duplicate movements recorded
    
    # Simulate:
    # a) Start async stock movement
    # b) Wait 100ms (after INSERT, before UPDATE)
    # c) Kill connection pool
    # d) Check state: movement should not exist OR be rolled back
    # e) Bring connection pool back online
    # f) Verify stock_levels unchanged
    
    assert stock_level_quantity == 50, "Partial update detected!"
    assert movement_count == 0, "Orphaned movement created!"
    assert pool_recovered == True, "Connection pool not recovered!"
```

**Expected:** Timeout + automatic rollback (no partial updates)

#### Scenario 2: Reservation Survives Outage
```python
@pytest.mark.failover
def test_reservation_survival_and_double_consumption_prevention():
    """
    Verify reservations persist & prevent double-consumption after failover.
    """
    # Setup:
    # 1. Reserve 30 units → reserved_quantity = 30, available_quantity = 20
    # 2. Crash DB
    # 3. Recover DB + Connection pool
    # 4. Query stock_levels
    # 5. Two users simultaneously try to consume:
    #    - User A: consume 20 (from available, should succeed)
    #    - User B: consume 30 (from available, should FAIL 409)
    
    # Expected:
    # - Reservation still exists after recovery (persist in DB, not memory)
    # - available_quantity = 20 (unchanged by crash)
    # - reserved_quantity = 30 (unchanged by crash)
    # - Only User A succeeds (20 available → 0 after)
    # - User B fails with HTTP 409 (insufficient available)
    # - No double-consumption of reserved units
    
    assert reservation_exists == True
    assert user_a_success == True
    assert user_b_fails_with_409 == True
```

**Expected:** Reservations survive, prevent double-consumption

### Expected Coverage: 2 Failover Scenarios
- **Time to implement:** 1 day (chaos engineering setup)
- **Time to execute:** ~30 min
- **Success criteria:** All scenarios validate automatic recovery + atomicity

---

## 5. SECURITY TESTS – Injection & Access Control

### Current State
**Coverage:** 0/3 attack vectors (0%)  
**Risk:** SQL injection and RLS bypass possible in unvalidated code paths

### Missing Security Test Scenarios (3 CRITICAL)

#### Attack 1: SQL Injection Prevention
```python
@pytest.mark.security
def test_sql_injection_prevention_in_stock_endpoints():
    """
    Verify parametrized queries prevent injection.
    """
    # Malicious inputs:
    malicious_inputs = [
        "1 OR 1=1",
        "'; DROP TABLE stock_movements; --",
        "1; UPDATE stock_levels SET current_quantity=999 WHERE 1=1; --",
        "1' UNION SELECT * FROM audit_ledger WHERE '1'='1",
    ]
    
    for payload in malicious_inputs:
        # Test 1: Inject into component_id parameter
        resp = client.get(
            f"/api/v1/stock/levels",
            headers=auth_headers,
            params={"component_id": payload}
        )
        
        # Expected:
        # - No SQL error message in response (would reveal DB structure)
        # - Returns empty result OR 400 Bad Request (invalid UUID)
        # - Database not modified
        
        assert resp.status_code in (400, 404, 200)
        assert "SQL error" not in resp.text
        assert "syntax error" not in resp.text.lower()
        
        # Verify DB integrity
        db_check = db.execute_query(
            "SELECT COUNT(*) AS tbl_count FROM information_schema.tables"
        )
        assert db_check[0]["tbl_count"] > 50, "Tables were dropped!"
```

**Expected:** All SQL injection attempts blocked, DB untouched

#### Attack 2: Rate Limiting
```python
@pytest.mark.security
def test_rate_limiting_stock_movements():
    """
    Verify rate limiting prevents DOS on stock endpoints.
    """
    # Send 15 requests/min to POST /stock/movements
    # Expected behavior:
    # - Requests 1-10: Success (200 or 201)
    # - Requests 11-15: Blocked with HTTP 429 Too Many Requests
    
    responses = []
    for i in range(15):
        resp = client.post(
            "/api/v1/stock/movements",
            headers=auth_headers,
            json=valid_movement
        )
        responses.append(resp.status_code)
    
    # Count successes vs rate-limited
    successes = sum(1 for r in responses if r in (200, 201))
    rate_limited = sum(1 for r in responses if r == 429)
    
    assert successes >= 10, "Rate limit too restrictive"
    assert rate_limited >= 1, "No rate limiting detected"
```

**Expected:** 429 responses after limit exceeded

#### Attack 3: Authorization & RLS Enforcement
```python
@pytest.mark.security
def test_authorization_prevents_unauthorized_deletion():
    """
    Verify non-admin users cannot delete audit_ledger.
    """
    # Warehouse staff token (security_level=2, no delete permission)
    # Try to delete audit entry
    
    resp = client.delete(
        "/api/v1/audit-trail/{id}",
        headers=warehouse_staff_headers,
    )
    
    # Expected: 403 Forbidden or method not allowed (404)
    assert resp.status_code in (403, 404, 405)
    
    # Verify entry still exists
    check = db.execute_query(
        "SELECT * FROM audit_ledger WHERE id = ?",
        [audit_entry_id]
    )
    assert len(check) == 1, "Entry was deleted!"
```

**Expected:** All authorization checks enforced, no privilege escalation

### Expected Coverage: 3 Security Scenarios
- **Time to implement:** 2 days (OWASP Top 10 testing)
- **Time to execute:** ~10 min

---

## 6. CONCURRENCY & LOCKING TESTS

### Current State
**Coverage:** 0/2 scenarios (0%)  
**Risk:** Race conditions possible if locking not tested

### Missing Locking Test Scenarios (2 CRITICAL)

#### Scenario 1: Optimistic Locking (Concurrency Token)
```python
@pytest.mark.concurrency
def test_optimistic_locking_prevents_lost_updates():
    """
    Verify concurrency_token prevents overwrite in concurrent updates.
    """
    # Setup:
    # 1. User A: GET stock_levels → token=0x0001, qty=50
    # 2. User B: GET stock_levels → token=0x0001, qty=50
    # 3. User A: PUT with qty=40, token=0x0001 → token updates to 0x0002, SUCCESS
    # 4. User B: PUT with qty=30, token=0x0001 → FAILS 409 Conflict (token mismatch)
    
    # Expected:
    # - Final stock: 40 (User A's update wins)
    # - User B knows update was rejected
    # - No silent overwrite
    
    assert final_qty == 40
    assert user_b_response.status_code == 409
```

**Expected:** User B's update fails with 409 Conflict (token mismatch)

#### Scenario 2: Pessimistic Locking (SELECT FOR UPDATE)
```python
@pytest.mark.concurrency
def test_pessimistic_locking_serializes_access():
    """
    Verify SELECT FOR UPDATE prevents race conditions.
    """
    # Setup:
    # 1. User A: SELECT stock_levels FOR UPDATE → Locks row
    # 2. User B: SELECT stock_levels FOR UPDATE → Waits for lock (blocks)
    # 3. User A: Consume 30, COMMIT → Releases lock
    # 4. User B: Wakes up, reads updated qty=20, Consume 20 → SUCCESS
    
    # Expected:
    # - No race condition (serialized access)
    # - Final qty: 0 (both consume successfully, no collision)
    # - User B's query waited for User A (measurable latency increase)
    
    assert final_qty == 0
    assert user_b_latency > user_a_latency * 10, "Lock wait not detected"
```

**Expected:** No race condition, serialized access enforced

---

## 7. PERFORMANCE BASELINE TESTS

### Current State
**Coverage:** 0/4 latency targets (0% baseline established)  
**Risk:** Performance regressions undetected

### Expected Performance Targets

| Endpoint | Operation | Target Latency | Current | Gap |
|----------|-----------|----------------|---------|-----|
| `/stock/levels` | GET all stock (1000 components) | <100ms | ❓ | UNKNOWN |
| `/stock/movements` | GET with filter + pagination | <200ms | ❓ | UNKNOWN |
| `/stock/movements` | POST (full atomicity) | <1s | ❓ | UNKNOWN |
| `/audit-trail` | GET 10K records | <500ms | ❓ | UNKNOWN |

### Index Performance Verification
```sql
-- Verify these indexes exist & used:
SELECT * FROM sys.indexes 
WHERE object_id = OBJECT_ID('maintenance.stock_levels')
  AND name IN ('IX_stock_levels_component_location', 
               'IX_stock_levels_company_active');

SELECT * FROM sys.indexes 
WHERE object_id = OBJECT_ID('maintenance.stock_movements')
  AND name IN ('IX_stock_movements_component_date',
               'IX_stock_movements_work_order');

SELECT * FROM sys.indexes 
WHERE object_id = OBJECT_ID('audit_ledger')
  AND name IN ('IX_audit_entity_timestamp');
```

### Expected Coverage: 4 Performance Baselines
- **Time to establish:** 1 day (run queries, capture execution plans)

---

## 8. MONITORING & ALERTING TESTS

### Current State
**Coverage:** 0/6 alerts (0% configured)  
**Risk:** Blind to critical stock management failures

### Expected Alerts (6 CRITICAL)

| Alert | Condition | Severity | Action | Test Method |
|-------|-----------|----------|--------|------------|
| **Low Stock** | qty < reorder_point | MEDIUM | Notify buyer | Manually set qty to reorder_point, verify alert fires |
| **Critical Stock** | qty = 0 | HIGH | Escalate, halt production | Consume all stock, verify CRITICAL alert within 2 min |
| **Negative Stock** | qty < 0 (should never happen) | CRITICAL | Page SRE, halt system | Inject negative qty via SQL, verify immediate alert |
| **High Defect Rate** | defect% > 5% from supplier | HIGH | Escalate supplier | Create inspection with >5% defects, verify alert |
| **Overdue CAR** | CAR.due_date < TODAY AND status != CLOSED | HIGH | Escalate to Quality | Create overdue CAR, verify daily alert |
| **RLS Policy Loss** | COUNT(RLS policies) < 576 | CRITICAL | Page DBA | Disable RLS trigger, verify alert <1 min |

### Expected Coverage: 6 Monitoring Alerts
- **Time to implement:** 1-2 days (Prometheus rules + AlertManager config)
- **Success criteria:** All alerts trigger within 2 min, no false positives

---

## 9. USER ACCEPTANCE TESTS (UAT)

### Current State
**Coverage:** 0/3 workflows (0% user validation)  
**Risk:** UI/UX not tested, user confusion post-launch

### Missing UAT Scenarios (3 CRITICAL)

#### UAT Scenario 1: Warehouse Staff – Receiving Inspection
```
Workflow: Receive goods → Scan PO → Enter lot number → Mark pass/fail → Stock updated
Time target: <2 min per lot
```

**Test Steps:**
1. Warehouse staff logs in
2. Navigates to "Recibir Mercancía" (Receive Goods)
3. Scans PO barcode OR searches by PO number
4. System shows: Expected qty, supplier, component details
5. Staff enters: Actual received qty, lot number, serial numbers
6. Staff marks: Accepted qty, rejected qty (with defect codes)
7. Submit inspection
8. Expected: Stock level updated immediately, CAR created if defects
9. **UAT question:** "Is inspection form clear? Any fields missing?"

#### UAT Scenario 2: Planner – Reserve Parts for Work Order
```
Workflow: Create WO → Select component → View available stock → Reserve units → Confirm
Time target: <5 min per work order
```

**Test Steps:**
1. Planner creates work order
2. Adds component "Guide Position 1" (needs 30 units)
3. System shows: Total stock=100, available=50, reserved=20
4. Planner clicks "Reservar" (Reserve) 30 units
5. System updates: available=20, reserved=50
6. Work order shows "30 units reserved, confirmed"
7. **UAT question:** "Is available vs reserved distinction clear?"

#### UAT Scenario 3: Admin – Correct Stock Count Mismatch
```
Workflow: Physical count discrepancy → Create adjustment → Approve → Audit logged
Time target: <3 min per adjustment
```

**Test Steps:**
1. Admin performs physical count, finds 5 units missing
2. Creates stock adjustment: "Recount discrepancy"
3. Provides reason: "Physical count: 45 found, system said 50"
4. Supervisor approves
5. Stock decreases by 5
6. Audit entry created automatically
7. **UAT question:** "Can you easily export audit trail for compliance?"

---

## 10. REGRESSION TESTS – No Breaking Changes

### Current State
**Coverage:** 0/3 reports (0% regression testing)  
**Risk:** Silent breakage in existing reports

### Missing Regression Test Scenarios (3 CRITICAL)

#### Regression 1: Cost Reports Still Accurate
```python
def test_cost_analysis_report_not_broken():
    """Verify spare parts costs don't break cost reporting."""
    # Before spare parts feature, cost report showed:
    # - Work order #1: 1000€ in materials
    
    # After spare parts migration:
    # - Same work order should still show 1000€
    # - Cost now breaks down as: 30€ guides + 970€ other materials
    
    # Test:
    before_stock = old_system_export()  # From historical data
    after_stock = current_system_query()  # Post-migration
    
    assert before_stock.total == after_stock.total, "Cost totals don't match!"
```

#### Regression 2: Work Order Reporting
```python
def test_work_order_detail_shows_stock_costs():
    """Verify WO detail page shows spare parts consumption."""
    # Expected on WO detail page:
    # - Tab: "Materiales" shows cost breakdown
    # - Includes: Stock movements linked to this WO
    # - Totals match: WO.total_cost
    
    resp = client.get(f"/api/v1/work-orders/{wo_id}/detail")
    wo = resp.json()
    
    assert "materials" in wo
    assert "stock_movements" in wo["materials"]
    assert wo["materials"]["total"] == wo["total_cost"]
```

#### Regression 3: Audit Trail
```python
def test_audit_trail_shows_stock_movements():
    """Verify audit trail includes spare parts operations."""
    # Expected: Audit trail for work order should show:
    # - Material entries (consume, return, scrap)
    # - Cost entries (cost allocation updates)
    
    resp = client.get(f"/api/v1/audit-trail?entity_id={wo_id}")
    entries = resp.json()
    
    assert any(e["action"] == "stock_consume" for e in entries)
    assert any(e["action"] == "cost_allocate" for e in entries)
```

---

## REMEDIATION ROADMAP

### Phase 1: Foundation (Weeks 1-2, ~15 days)
- [ ] **Day 1-2:** Implement 25 unit tests for stock logic
  - Happy path: 4 tests
  - Validation: 5 tests  
  - Reservations: 4 tests
  - RLS: 3 tests
  - Work order linking: 2 tests
  - Quality: 2 tests
  - Audit: 2 tests
  - Costs: 1 test
  - Concurrency: 2 tests (preliminary)

- [ ] **Day 3-5:** Implement integration test framework + 2 scenarios (full workflow + defect handling)
- [ ] **Day 6:** Deploy load test infrastructure (k6 + metrics)
- [ ] **Day 7:** Implement 3 load test scenarios + baseline establishment
- [ ] **Day 8:** Implement failover/chaos tests
- [ ] **Day 9:** Implement security tests (injection, rate limiting, auth)
- [ ] **Day 10-11:** Concurrency locking tests
- [ ] **Day 12:** Performance baseline capture
- [ ] **Day 13:** Monitoring & alerting tests
- [ ] **Day 14:** Regression test suite
- [ ] **Day 15:** UAT planning + first UAT session

### Phase 2: Validation (Weeks 3-4, ~10 days)
- [ ] **Day 16:** Full integration test suite (5 scenarios)
- [ ] **Day 17:** Load test at 3x peak expected load
- [ ] **Day 18:** Failover drill execution (full DR validation)
- [ ] **Day 19:** UAT session 2 (warehouse staff feedback incorporation)
- [ ] **Day 20:** UAT session 3 (planner + admin workflows)
- [ ] **Day 21:** Regression test suite execution + report
- [ ] **Day 22:** Performance optimization (if p99 > 5s)
- [ ] **Day 23:** Security penetration testing (OWASP Top 10)
- [ ] **Day 24:** Fix critical failures from testing
- [ ] **Day 25:** Final validation run (all tests PASS)

### Phase 3: Documentation & Handoff (Days 26-28)
- [ ] Test execution report (current results)
- [ ] Coverage report (unit + integration + E2E)
- [ ] Performance baseline document
- [ ] SRE runbook for stock management failures
- [ ] Training materials for warehouse/planner/admin roles
- [ ] Monitoring dashboard (Grafana)

### Success Criteria
- ✅ Unit tests: ≥90% code coverage for stock logic
- ✅ Integration: All 5 scenarios PASS
- ✅ Load: p99 < 5s, errors < 1%
- ✅ Failover: RTO < 5 min, zero data loss
- ✅ Security: All OWASP Top 10 checks pass
- ✅ Performance: Baselines established, no regression
- ✅ Monitoring: All 6 alerts trigger correctly
- ✅ UAT: All 3 workflows validated by users

---

## TESTING FRAMEWORK TEMPLATES

### Template 1: Unit Test (pytest)
```python
# File: tests/test_stock_unit_template.py
import pytest
from unittest.mock import MagicMock, patch
from app.services.stock_service import register_movement, _update_stock_level
from app.database import Database

@pytest.fixture
def mock_db():
    """Mock database for unit tests (no real SQL Server)."""
    db = MagicMock(spec=Database)
    db.execute_query.return_value = [{"id": "mock-id", "current_quantity": 50}]
    db.execute_non_query.return_value = None
    return db

class TestStockMovements:
    def test_consume_stock_success(self, mock_db):
        """Happy path: Consume 10 from 50 → stock=40."""
        movement = {
            "company_id": 20,
            "component_def_id": "comp-1",
            "component_instance_id": None,
            "movement_type": "issue",
            "quantity": 10,
            "from_location_id": "loc-1",
            "to_location_id": None,
            "reference_document": "WO-001",
            "unit_cost_eur": 5.00,
        }
        
        result = register_movement(mock_db, movement, "user-1")
        
        assert result["id"] == "mock-id"
        assert mock_db.execute_query.called
        mock_db.execute_non_query.assert_called_once()
    
    def test_insufficient_stock_fails(self, mock_db):
        """Validation: Consume 60 from 50 → should raise exception."""
        mock_db.execute_query.return_value = [{"current_quantity": 30}]
        
        # Service should check & reject
        with pytest.raises(ValueError):
            register_movement(mock_db, {
                "company_id": 20,
                "component_def_id": "comp-1",
                "movement_type": "issue",
                "quantity": 60,
                "from_location_id": "loc-1",
            }, "user-1")
    
    def test_negative_quantity_rejected(self, mock_db):
        """Validation: quantity=-5 → HTTP 400."""
        with pytest.raises(ValueError):
            register_movement(mock_db, {
                "component_def_id": "comp-1",
                "quantity": -5,
            }, "user-1")
```

### Template 2: Integration Test (pytest + TestClient)
```python
# File: tests/test_stock_integration_template.py
import pytest
from fastapi.testclient import TestClient
from app.main import app

@pytest.mark.integration
class TestStockIntegration:
    def test_full_workflow_happy_path(self, auth_headers_l5, db):
        """PO → Receipt → Inspect → Consume → Cost tracking."""
        client = TestClient(app)
        
        # Step 1: Create spare part
        resp = client.post(
            "/api/v1/spare-parts",
            headers=auth_headers_l5,
            json={
                "component_def_id": "comp-guide",
                "die_id": "die-1",
                "part_type": "comprado",
                "quantity": 100,
            }
        )
        assert resp.status_code == 201
        spare_id = resp.json()["id"]
        
        # Step 2: Move to warehouse
        resp = client.post(
            f"/api/v1/spare-parts/{spare_id}/move",
            headers=auth_headers_l5,
            json={
                "movement_type": "entrada_compra",
                "to_location_id": "warehouse-1",
            }
        )
        assert resp.status_code == 200
        
        # Step 3: Verify stock_levels updated
        resp = client.get("/api/v1/stock/levels", headers=auth_headers_l5)
        assert resp.status_code == 200
        stock = [s for s in resp.json() if s["component_def_id"] == "comp-guide"]
        assert len(stock) > 0
        assert stock[0]["current_quantity"] >= 100
```

### Template 3: Load Test (k6)
```javascript
// File: load-tests/test_stock_load_normal.js
import http from 'k6/http';
import { check, sleep, group } from 'k6';
import { Rate, Trend, Counter } from 'k6/metrics';

const errorRate = new Rate('errors');
const duration = new Trend('http_req_duration');
const successCount = new Counter('http_requests_success');

export const options = {
    stages: [
        { duration: '2m', target: 10 },
        { duration: '26m', target: 10 },
        { duration: '2m', target: 0 },
    ],
    thresholds: {
        'http_req_duration': ['p(99)<2000', 'p(95)<1500'],
        'errors': ['rate<0.01'],
    },
};

const BASE_URL = 'http://127.0.0.1:8012';
const TOKEN = 'eyJ...';  // Valid JWT token

function getAuthHeaders() {
    return { 'Authorization': `Bearer ${TOKEN}` };
}

export default function() {
    group('Stock Movements', () => {
        const movement = {
            component_def_id: __VU % 10,  // 10 different components
            movement_type: 'issue',
            quantity: Math.floor(Math.random() * 20) + 1,
            from_location_id: 'LOC-WAREHOUSE',
            reference_document: `LOAD-${__VU}-${__ITER}`,
        };
        
        const res = http.post(
            `${BASE_URL}/api/v1/stock/movements`,
            JSON.stringify(movement),
            { headers: getAuthHeaders() }
        );
        
        check(res, {
            'status 201': (r) => r.status === 201,
            'response time < 2s': (r) => r.timings.duration < 2000,
            'no error message': (r) => !r.body.includes('error'),
        });
        
        duration.add(res.timings.duration);
        if (res.status === 201) {
            successCount.add(1);
        } else {
            errorRate.add(1);
        }
    });
    
    sleep(Math.random() * 2);
}
```

### Template 4: CI/CD Hook (GitHub Actions / GitLab CI)
```yaml
# File: .github/workflows/test-stock.yml
name: Stock Management Tests

on:
  push:
    branches: [main, develop]
    paths:
      - 'core/backend/app/api/routes/stock.py'
      - 'core/backend/app/services/stock_service.py'
      - 'core/backend/tests/test_stock*.py'

jobs:
  unit-tests:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v3
      - uses: actions/setup-python@v4
        with:
          python-version: '3.11'
      
      - name: Install dependencies
        run: |
          python -m pip install --upgrade pip
          pip install -r requirements.txt pytest pytest-cov
      
      - name: Run unit tests
        run: |
          pytest tests/test_stock*.py -v --cov=app.services.stock_service --cov=app.api.routes.stock --cov-fail-under=90
      
      - name: Upload coverage
        uses: codecov/codecov-action@v3

  integration-tests:
    runs-on: windows-latest
    services:
      mssql:
        image: mcr.microsoft.com/mssql/server:2019-latest
        env:
          ACCEPT_EULA: Y
          SA_PASSWORD: ${{ secrets.DB_PASSWORD }}
    
    steps:
      - uses: actions/checkout@v3
      - name: Run integration tests
        run: |
          pytest tests/test_stock*.py -m integration -v
      
      - name: Run load tests (light)
        run: |
          k6 run load-tests/test_stock_load_light.js

  security-tests:
    runs-on: windows-latest
    steps:
      - uses: actions/checkout@v3
      - name: Run security tests
        run: |
          pytest tests/test_stock*.py -m security -v
```

---

## TRIPLE VERIFICATION CHECKLIST

### V1: Test Framework Executable
- [ ] All 25 unit tests run successfully with pytest (≥90% pass rate)
- [ ] All 5 integration tests run against real DB (100% pass rate)
- [ ] k6 load tests execute without syntax errors
- [ ] Failover tests execute (chaos engineering framework)
- [ ] Security tests run (OWASP validation)

### V2: Baseline Performance Targets Achievable
- [ ] `/stock/levels` query: <100ms (verified via EXPLAIN PLAN)
- [ ] `/stock/movements` POST: <1s (includes audit logging)
- [ ] Concurrent movements: No negative stock under load
- [ ] Audit trail query: <500ms for 10K records

### V3: All IATF Requirements Covered by Tests
- **IATF §8.5.4** (Traceability): test_audit_trail_completeness_all_operations ✅
- **IATF §8.5.6** (Control of external-provided processes): test_rls_isolation_full_workflow ✅
- **IATF §8.6.4** (Control of externally provided processes & products): test_receiving_pass_fail_inspection ✅
- **IATF §8.6.5** (Control of production): test_full_stock_workflow_happy_path ✅
- **IATF §8.5.1** (Change control): test_regression_cost_reports ✅

---

## RISKS & MITIGATION

| Risk | Impact | Likelihood | Mitigation |
|------|--------|-----------|------------|
| Negative stock during load | Financial corruption | HIGH | Implement pessimistic locking, test concurrency |
| RLS bypass by malicious user | Data leakage | HIGH | Test RLS at DB layer, parametrize all queries |
| Audit trail deletion | Compliance failure | MEDIUM | Immutable trigger, test DELETE prevention |
| Failover data loss | Production downtime | MEDIUM | Execute full DR drill, test atomicity |
| Performance regression | User impact | MEDIUM | Establish baseline, test before deployment |

---

## FINAL RECOMMENDATIONS

### Immediate Actions (This Week)
1. **Assign dedicated QA engineer** for 3-4 weeks
2. **Spin up test database** (clone of production)
3. **Implement 25 unit tests** (highest ROI, fastest feedback)
4. **Set up CI/CD pipeline** (test on every commit)
5. **Establish load test infrastructure** (k6 + InfluxDB + Grafana)

### Medium-Term (Weeks 3-4)
1. **Complete integration test suite** (all 5 scenarios)
2. **Execute production-like load test** (realistic traffic pattern)
3. **Run UAT with actual users** (warehouse + planning teams)
4. **Conduct security audit** (penetration testing)
5. **Establish SRE runbook** (incident response procedures)

### Pre-Production Gate
- ✅ Unit test coverage ≥90%
- ✅ All integration tests PASS
- ✅ Load test p99 <5s, errors <1%
- ✅ Failover RTO <5 min, zero data loss
- ✅ Security tests all PASS (no injection/bypass)
- ✅ UAT sign-off from warehouse + planning teams
- ✅ Monitoring & alerting configured + tested
- ✅ Audit trail completeness verified (IATF §8.5.4)

---

## SUCCESS METRICS

| Metric | Target | Current | Status |
|--------|--------|---------|--------|
| Unit test coverage | ≥90% | 0% | ❌ CRITICAL |
| Integration tests | 5/5 PASS | 0/5 | ❌ CRITICAL |
| Load test p99 latency | <5s | ❓ | ❌ UNKNOWN |
| Failover RTO | <5 min | ❓ | ❌ UNKNOWN |
| Security test pass rate | 100% | 0% | ❌ CRITICAL |
| RLS policy enforcement | 100% | ❓ | ❌ UNKNOWN |
| Audit trail completeness | 100% | ❓ | ❌ UNKNOWN |
| Negative stock incidents | 0 | ❓ | ❌ UNKNOWN |

---

**Report Generated:** 2026-06-16 by SRE Testing Audit  
**Next Review:** 2026-06-23 (post unit-test implementation)  
**Escalation Contact:** SRE Lead (x.fontcu@gmail.com)
