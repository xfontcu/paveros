# Testing Quick Reference Guide
## Stock Management Workflows — Test Execution & Troubleshooting

**Last Updated:** 2026-06-16  
**For:** QA Engineers, Backend Engineers, SRE Team

---

## QUICK START

### Run All Stock Tests
```bash
# Unit tests only (fast, <1 min)
pytest tests/test_stock.py -v

# Integration tests (slower, with real DB)
pytest tests/test_stock.py -m integration -v

# Security tests
pytest tests/test_stock.py -m security -v

# All tests
pytest tests/test_stock*.py -v

# With coverage report
pytest tests/test_stock*.py --cov=app.services.stock_service --cov=app.api.routes.stock --cov-report=html
```

### Run Load Tests
```bash
# Normal load (10 users, 30 min)
k6 run load-tests/test_stock_load_normal.js

# Peak load (50 users, 10 min)
k6 run load-tests/test_stock_load_peak.js

# Spike load (100 users, 5 min)
k6 run load-tests/test_stock_load_spike.js

# With custom metrics output
k6 run load-tests/test_stock_load_normal.js -o json=results/load_test.json
```

---

## TEST CATEGORIES & FILES

### Unit Tests (25 tests)
**File:** `tests/test_stock_unit_template.py`  
**Time:** <30 sec  
**Requires:** pytest (mock DB, no SQL Server)

**What they test:**
- Stock movement logic (consume, receive, transfer)
- Input validation (negative qty, missing fields)
- Reservation & pool management
- Cost tracking
- Audit logging

**Key tests:**
| Test | Purpose | Expected |
|------|---------|----------|
| test_consume_stock_success | Happy path | qty decreased by 10 |
| test_insufficient_stock_fails | Validation | HTTP 409 or exception |
| test_negative_quantity_rejected | Validation | HTTP 400 or exception |
| test_reserve_then_consume | Reservation logic | Isolated pools |
| test_rls_isolation_user_company_a | RLS | Only company_id=20 data visible |

### Integration Tests (5 scenarios)
**File:** `tests/test_stock_integration_template.py`  
**Time:** 5-10 min per scenario  
**Requires:** Real SQL Server DB (PAVER-TEC-6)

**What they test:**
- Full workflows (PO → Receipt → Inspect → Consume)
- Multi-step transactions
- RLS enforcement across tables
- Audit trail completeness
- Concurrent user isolation

**Key scenarios:**
1. **Full Happy Path** — PO to consumption
2. **Quality Defects** — Receiving failure + CAR
3. **Concurrent Movements** — 3 users, no negative stock
4. **RLS Isolation** — Multi-tenant data safety
5. **Audit Trail** — 10 operations fully logged

### Load Tests (3 scenarios)
**Files:** `load-tests/test_stock_load_*.js`  
**Time:** 30+10+5 min total  
**Requires:** k6, backend running on 127.0.0.1:8012

**What they test:**
- Throughput (req/sec)
- Latency (p50, p95, p99)
- Error rates under load
- Database stability
- Connection pool health

**Key scenarios:**
1. **Normal Load** — 10 users, 100 movements/min, 30 min
2. **Peak Load** — 50 users, 500 movements/min, 10 min
3. **Spike Load** — 100 users, 5 min (Black Friday)

### Security Tests (3 scenarios)
**File:** `tests/test_stock.py -m security`  
**Time:** ~10 min  
**Requires:** pytest + FastAPI TestClient

**What they test:**
- SQL injection prevention
- Rate limiting
- Authorization & RLS

**Key tests:**
| Test | Payload | Expected |
|------|---------|----------|
| test_sql_injection_prevention | `1 OR 1=1` | Rejected (400 or empty result) |
| test_sql_injection_union | `1' UNION SELECT *` | Rejected, no DB error in response |
| test_rate_limiting | 20 requests/sec | 429 after limit |
| test_auth_prevents_deletion | DELETE audit_ledger (L1 user) | 403 Forbidden |

### Failover Tests (2 scenarios)
**File:** `tests/test_stock_failover.py`  
**Time:** 10-15 min  
**Requires:** Chaos engineering setup (kill connections, simulate crashes)

**What they test:**
- Transaction atomicity during crashes
- Automatic rollback (no partial updates)
- Connection pool recovery
- Reservation durability

---

## COMMON TROUBLESHOOTING

### Issue: Unit tests timeout
**Cause:** Mock DB not configured correctly  
**Fix:**
```python
# Verify mock_db fixture is used
def test_something(self, mock_db):  # Pass mock_db as parameter
    assert mock_db is not None
```

### Issue: Integration tests fail with "Connection refused"
**Cause:** SQL Server not running on PAVER-TEC-6:1433  
**Fix:**
```bash
# Check DB connectivity
sqlcmd -S PAVER-TEC-6 -U sa -P $SA_PASSWORD -Q "SELECT 1"

# Or from Python
python -c "from app.database import get_db; db = get_db(); print(db.execute_query('SELECT 1'))"
```

### Issue: Load test shows high latency (p99 >5s)
**Cause:** Database query slow, connection pool exhausted, or CPU high  
**Fix:**
```bash
# Check DB query plan
EXPLAIN PLAN SELECT * FROM maintenance.stock_levels WHERE company_id = 20;

# Monitor pool health during load test
watch -n 1 "psql ... -c 'SELECT count(*) FROM pg_stat_activity'"

# Check backend CPU/memory
top | grep python

# Reduce concurrent users and retry
k6 run load-tests/test_stock_load_normal.js --vus=5 --duration=5m
```

### Issue: Integration test shows negative stock
**Cause:** Race condition in concurrent movements (pessimistic locking not working)  
**Fix:**
```python
# Check if stock_movements table has HOLD LOCK in MERGE statement
# Verify test is using serializable transaction isolation level
SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

# Check for deadlocks
sp_who2;  # SQL Server

# If deadlock, optimize query or add retry logic
```

### Issue: RLS test shows data leakage (user sees other company's data)
**Cause:** RLS filter not applied or WHERE clause missing  
**Fix:**
```python
# Verify rls_company_filter() called in route
from app.api.dependencies import rls_company_filter

# Check WHERE clause includes RLS predicate
# Example:
sql = f"""SELECT * FROM maintenance.stock_levels 
          WHERE {rls_sql} AND component_id = ?"""  # rls_sql MUST be included
```

### Issue: UAT user says "Time to complete is 5 min, target is <2 min"
**Cause:** UI is slow, missing shortcuts, or bad UX  
**Fix:**
```
1. Record user session → identify bottleneck step
2. Add keyboard shortcuts or bulk operations
3. Optimize slow endpoint (if backend issue)
4. Retest with same user → measure time again
5. Iterate until target met
```

---

## PERFORMANCE TARGETS CHECKLIST

### Latency Targets
| Endpoint | Operation | p50 | p95 | p99 | Status |
|----------|-----------|-----|-----|-----|--------|
| `/stock/levels` | GET 1000 records | <50ms | <100ms | <200ms | ❓ |
| `/stock/movements` | GET with pagination | <100ms | <200ms | <300ms | ❓ |
| `/stock/movements` | POST (full atomicity) | <500ms | <1s | <1s | ❓ |
| `/audit-trail` | GET 10K records | <200ms | <400ms | <500ms | ❓ |

**Action:** Fill in actual latencies from load tests. If p99 >target:
1. Run `EXPLAIN PLAN` on slow query
2. Check if missing index
3. Profile backend (check for N+1 queries)
4. Optimize or denormalize if necessary

### Load Test Results Template
```
Test: Normal Load (10 users, 30 min)
Date: 2026-06-22
p50 latency: ____ ms (target <500ms)
p95 latency: ____ ms (target <1.5s)
p99 latency: ____ ms (target <2s)
Error rate: ____ % (target <1%)
Throughput: ____ req/sec
Database CPU: ____ % (target <80%)
Database Connections: ____ / 150 (pool not exhausted)
Result: [PASS / FAIL]
Notes: ____
```

---

## MONITORING & ALERTS CHECKLIST

### 6 Critical Alerts to Test

| Alert | Trigger | Test | Expected |
|-------|---------|------|----------|
| **Low Stock** | qty < min_stock | Manually set qty < min, wait 5 min | Alert fires in <2 min |
| **Critical Stock** | qty = 0 | Consume all, check Prometheus | CRITICAL alert + Slack ping |
| **Negative Stock** | qty < 0 (should never happen) | Inject negative qty via SQL | CRITICAL alert + page on-call |
| **High Defect Rate** | defect% > 5% | Create inspection with 10% defects | Alert fires, escalate to Quality |
| **Overdue CAR** | CAR.due_date < TODAY | Create CAR, advance clock by 1 day | Daily alert, escalate if still open |
| **RLS Policy Loss** | COUNT(RLS policies) < 576 | Disable RLS trigger | CRITICAL alert <1 min, page DBA |

**Test command:**
```bash
# Trigger low stock alert
UPDATE maintenance.stock_levels 
SET current_quantity = 5 
WHERE component_def_id = 'comp-xyz';

# Check alert in Prometheus
curl http://127.0.0.1:9090/api/v1/alerts

# Check AlertManager
curl http://127.0.0.1:9093/api/v1/alerts

# Verify Slack notification received (or check webhook logs)
```

---

## PRE-DEPLOYMENT CHECKLIST

### 1 Week Before Deployment

- [ ] **Unit Tests:** All 25 tests PASS, coverage ≥90%
  ```bash
  pytest tests/test_stock*.py --cov=app.services.stock_service --cov-fail-under=90
  ```

- [ ] **Integration Tests:** All 5 scenarios PASS
  ```bash
  pytest tests/test_stock*.py -m integration -v
  ```

- [ ] **Load Test:** p99 <5s, errors <1%
  ```bash
  k6 run load-tests/test_stock_load_normal.js --summary-export=results/summary.json
  cat results/summary.json | grep "p99"  # Should show <5000ms
  ```

- [ ] **Security Tests:** All PASS, no injections found
  ```bash
  pytest tests/test_stock*.py -m security -v
  ```

- [ ] **Performance Baselines:** Captured & documented
  ```bash
  # Run query and capture EXPLAIN PLAN
  SET STATISTICS IO, TIME ON;
  SELECT * FROM maintenance.stock_levels WHERE company_id = 20;
  -- Check actual query time in execution plan
  ```

- [ ] **Monitoring & Alerts:** All 6 alerts tested
  ```bash
  # For each alert, verify:
  # 1. Alert rule exists in Prometheus
  # 2. Alert fires when condition met
  # 3. Notification (Slack/email) received
  ```

- [ ] **UAT Feedback:** All blocking issues resolved
  ```
  - Warehouse staff: Can complete receiving in <2 min ✓
  - Planning team: Can reserve parts easily ✓
  - Admin: Can adjust stock & export audit trail ✓
  ```

- [ ] **Rollback Plan:** Tested & documented
  ```
  IF production goes down:
  1. Revert to previous API version (git rollback)
  2. Restore DB from backup (SQL Server restore)
  3. Run tests to verify rollback successful
  - Target RTO: <5 min
  - Target RPO: <1 hour
  ```

### Day of Deployment

- [ ] All tests still PASS on latest commit
- [ ] Backup taken before deployment
- [ ] Monitoring alerts verified working
- [ ] On-call engineer on standby
- [ ] Rollback procedure reviewed with ops team
- [ ] Deployment checklist signed off

---

## COMMON TEST PATTERNS

### Pattern 1: Happy Path (Everything Works)
```python
def test_something_works():
    # Setup
    # Action
    # Assert success
    assert response.status_code in (200, 201)
    assert "error" not in response.json()
```

### Pattern 2: Validation (Reject Invalid Input)
```python
def test_invalid_input_rejected():
    # Setup: bad input
    # Action: POST with invalid data
    # Assert rejection
    assert response.status_code == 400
    assert "error" in response.json()
```

### Pattern 3: Authorization (Permission Check)
```python
def test_unauthorized_user_rejected():
    # Setup: low privilege user
    # Action: try admin operation
    # Assert rejection
    assert response.status_code == 403
```

### Pattern 4: RLS (Multi-tenant Isolation)
```python
def test_rls_isolation():
    # Setup: user from company_id=20
    # Action: query with RLS filter
    # Assert: only company_id=20 data returned
    assert all(row["company_id"] == 20 for row in response.json())
```

### Pattern 5: Load Test
```python
import http from 'k6/http';

export let options = {
    stages: [
        { duration: '2m', target: 10 },    // Ramp up
        { duration: '5m', target: 10 },    // Hold
        { duration: '2m', target: 0 },     // Ramp down
    ],
    thresholds: {
        'http_req_duration': ['p(99)<5000'],  // p99 < 5 sec
        'http_req_failed': ['rate<0.01'],     // <1% errors
    },
};

export default function() {
    let response = http.post('http://127.0.0.1:8012/api/v1/stock/movements', {...});
    check(response, {
        'status 201': (r) => r.status === 201,
    });
}
```

---

## USEFUL SQL QUERIES FOR TESTING

### Check Stock Levels
```sql
SELECT 
    sl.id,
    sl.component_def_id,
    dc.position_code,
    sl.current_quantity,
    sl.reserved_quantity,
    (sl.current_quantity - sl.reserved_quantity) AS available_quantity,
    sl.last_movement_at,
    sl.modified_at
FROM maintenance.stock_levels sl
JOIN engineering.die_components dc ON dc.id = sl.component_def_id
WHERE sl.company_id = 20
ORDER BY sl.current_quantity ASC;
```

### Check Recent Stock Movements
```sql
SELECT TOP 20
    sm.id,
    sm.movement_type,
    sm.quantity,
    dc.position_code,
    sm.performed_by,
    sm.created_at,
    sm.reference_document
FROM maintenance.stock_movements sm
JOIN engineering.die_components dc ON dc.id = sm.component_def_id
WHERE sm.company_id = 20
ORDER BY sm.created_at DESC;
```

### Check Audit Trail
```sql
SELECT TOP 20
    al.id,
    al.action,
    al.entity_id,
    al.old_values,
    al.new_values,
    al.user_id,
    al.timestamp
FROM audit_ledger al
WHERE al.entity_id IN (SELECT id FROM maintenance.stock_levels)
ORDER BY al.timestamp DESC;
```

### Check for Negative Stock
```sql
SELECT 
    sl.id,
    sl.component_def_id,
    sl.current_quantity,
    sl.reserved_quantity
FROM maintenance.stock_levels sl
WHERE sl.current_quantity < 0
   OR sl.reserved_quantity < 0;
```

### Check RLS Policies
```sql
SELECT COUNT(*) AS rls_policy_count
FROM sys.security_policies;

SELECT * FROM sys.security_predicates;
```

---

## ESCALATION CONTACTS

| Issue | Contact | Channel |
|-------|---------|---------|
| Test fails, unsure why | QA Lead | Slack #qa |
| DB query slow | DBA | Email/Slack #database |
| Performance regression | SRE Lead | Slack #sre |
| Security concern | Security Eng | Email (urgent) |
| Production issue | On-call Engineer | Phone (24/7) |

---

## NEXT STEPS

1. **Copy test templates** from `test_stock_templates_framework.py`
2. **Implement 25 unit tests** (Days 1-2)
3. **Set up CI/CD** to run tests on every commit
4. **Execute integration tests** (Days 3-5)
5. **Run load tests** (Days 6-7)
6. **Conduct UAT** (Days 8-10)
7. **Sign-off for production** (Day 11)

**Questions?** See TESTING_AUDIT_SPARE_PARTS_2026_06_16.md for full context.

---

**Document Version:** 1.0  
**Last Updated:** 2026-06-16
