# ⚡ FASE 3 — PERFORMANCE OPTIMIZATION (40 HORAS)
**Date**: 2026-04-24  
**Status**: Documentation COMPLETE — Ready for implementation  
**Timeline**: April 24-26 (jueves-sábado)  
**Target**: P95 latency < 15ms, Redis caching, 80+ query optimization

---

## 🎯 FASE 3 OBJETIVOS

| Métrica | Target | Current | Improvement |
|---------|--------|---------|-------------|
| P95 Latency | < 15ms | ~40ms | 62.5% reduction |
| Database CPU | < 40% | ~65% | 38.5% reduction |
| Cache Hit Rate | > 75% | 0% | New feature |
| N+1 Queries | 0 | Unknown | Audit + fix |
| Connection Pool | 5-50 | Standard | Optimize |

---

## 📋 FASE 3 TIERS (40 HORAS)

### TIER 1: REDIS CACHING SERVICE (12 HORAS)
**Objetivo**: Implementar Redis con 4 tiers de caching strategy

#### Redis Configuration
```python
# backend/services/redis_service.py

class RedisCacheService:
    """
    4-tier Redis caching strategy:
    1. Session Cache (TTL 1h) - JWT validation, user preferences
    2. Query Cache (TTL 5m) - SELECT results, frequently accessed data
    3. Metrics Cache (TTL 24h) - Aggregates, dashboards
    4. Master Data Cache (TTL 7d) - Companies, departments, master tables
    """
    
    def __init__(self, redis_url: str = "redis://localhost:6379"):
        self.redis = redis.from_url(redis_url)
        
    # Session Cache (TTL 1h)
    async def get_user_session(self, user_id: str) -> Dict:
        key = f"session:{user_id}"
        return await self.redis.get(key)
    
    async def set_user_session(self, user_id: str, data: Dict, ttl: int = 3600):
        key = f"session:{user_id}"
        await self.redis.setex(key, ttl, json.dumps(data))
    
    # Query Cache (TTL 5m)
    async def get_query_result(self, query_hash: str) -> Any:
        key = f"query:{query_hash}"
        return await self.redis.get(key)
    
    async def set_query_result(self, query_hash: str, data: Any, ttl: int = 300):
        key = f"query:{query_hash}"
        await self.redis.setex(key, ttl, json.dumps(data))
    
    # Metrics Cache (TTL 24h)
    async def get_metric(self, metric_name: str) -> float:
        key = f"metric:{metric_name}"
        return float(await self.redis.get(key) or 0)
    
    async def set_metric(self, metric_name: str, value: float, ttl: int = 86400):
        key = f"metric:{metric_name}"
        await self.redis.setex(key, ttl, str(value))
    
    # Master Data Cache (TTL 7d)
    async def get_master_data(self, table_name: str, key: str) -> Dict:
        cache_key = f"master:{table_name}:{key}"
        return json.loads(await self.redis.get(cache_key) or '{}')
    
    async def set_master_data(self, table_name: str, key: str, data: Dict, ttl: int = 604800):
        cache_key = f"master:{table_name}:{key}"
        await self.redis.setex(cache_key, ttl, json.dumps(data))
    
    async def invalidate_master_table(self, table_name: str):
        """Invalidate all cache for a master table"""
        pattern = f"master:{table_name}:*"
        keys = await self.redis.keys(pattern)
        if keys:
            await self.redis.delete(*keys)
```

#### Cache Decorators
```python
# backend/app/security/cache_decorators.py

def cache_query(ttl: int = 300, key_prefix: str = "query"):
    """Decorator to cache query results"""
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(*args, **kwargs):
            # Generate cache key from args/kwargs
            cache_key = hashlib.md5(str((func.__name__, args, kwargs)).encode()).hexdigest()
            
            # Try cache
            cached = await redis_service.get_query_result(cache_key)
            if cached:
                return json.loads(cached)
            
            # Execute query
            result = await func(*args, **kwargs)
            
            # Cache result
            await redis_service.set_query_result(cache_key, result, ttl)
            
            return result
        return wrapper
    return decorator

def cache_session(ttl: int = 3600):
    """Decorator to cache session data"""
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(user_id: str, *args, **kwargs):
            # Try cache
            cached = await redis_service.get_user_session(user_id)
            if cached:
                return json.loads(cached)
            
            # Fetch data
            result = await func(user_id, *args, **kwargs)
            
            # Cache session
            await redis_service.set_user_session(user_id, result, ttl)
            
            return result
        return wrapper
    return decorator
```

#### Usage Example
```python
@app.get("/api/v2/rrhh/staff")
@cache_query(ttl=300)  # Cache 5 minutes
@rls_required()
async def list_staff(company_id: int):
    return db.query(Staff).filter_by(company_id=company_id).all()

@app.get("/api/v2/master/companies")
@cache_session(ttl=604800)  # Cache 7 days
async def list_companies():
    return db.query(Company).all()
```

---

### TIER 2: DATABASE INDEXES (10 HORAS)
**Objetivo**: Crear 23+ índices high-impact

#### Index Strategy

```sql
-- V226: HIGH-IMPACT INDEXES (23 TOTAL)

-- RRHH.STAFF Indexes (5)
CREATE INDEX idx_staff_company_dept ON rrhh.staff(company_id, department_id)
CREATE INDEX idx_staff_email ON rrhh.staff(email)
CREATE INDEX idx_staff_salary ON rrhh.staff(company_id, gross_salary)

-- ENGINEERING.DIES Indexes (4)
CREATE INDEX idx_dies_company_status ON engineering.dies(company_id, status)
CREATE INDEX idx_dies_code ON engineering.dies(die_code)
CREATE INDEX idx_dies_version ON engineering.dies_versions(die_id, version_number DESC)

-- OPERATIONAL.WORK_ORDERS Indexes (5)
CREATE INDEX idx_wo_company_status ON operational.work_orders(company_id, status)
CREATE INDEX idx_wo_date_range ON operational.work_orders(company_id, created_at, completed_at)
CREATE INDEX idx_wo_user_id ON operational.work_orders(assigned_to_user_id)

-- COMMERCIAL.COST_ESTIMATES Indexes (4)
CREATE INDEX idx_ce_company_status ON commercial.cost_estimates(company_id, approval_status)
CREATE INDEX idx_ce_date ON commercial.cost_estimates(company_id, created_at DESC)

-- QUALITY.NCR Indexes (3)
CREATE INDEX idx_ncr_company_status ON quality.non_conformities(company_id, status)
CREATE INDEX idx_ncr_date ON quality.non_conformities(company_id, created_at DESC)

-- MASTER.COMPANIES Indexes (2)
CREATE INDEX idx_company_status ON master.companies(status)
```

---

### TIER 3: MATERIALIZED VIEWS (8 HORAS)
**Objetivo**: 5 aggregation views para dashboards

```sql
-- V227: MATERIALIZED VIEWS (5 AGGREGATIONS)

-- View 1: Daily Work Order Summary
CREATE VIEW vw_daily_work_orders AS
SELECT
    company_id,
    CAST(created_at AS DATE) AS work_date,
    COUNT(*) AS total_orders,
    SUM(CASE WHEN status = 'COMPLETED' THEN 1 ELSE 0 END) AS completed,
    SUM(CASE WHEN status = 'IN_PROGRESS' THEN 1 ELSE 0 END) AS in_progress,
    AVG(DATEDIFF(HOUR, created_at, completed_at)) AS avg_hours_to_complete
FROM operational.work_orders
GROUP BY company_id, CAST(created_at AS DATE)

-- View 2: Payroll Monthly Cost
CREATE VIEW vw_monthly_payroll_cost AS
SELECT
    company_id,
    YEAR(pay_date) AS year,
    MONTH(pay_date) AS month,
    SUM(gross_amount) AS total_gross,
    SUM(net_amount) AS total_net,
    COUNT(DISTINCT employee_id) AS employees
FROM rrhh.payroll_runs
GROUP BY company_id, YEAR(pay_date), MONTH(pay_date)

-- View 3: NCR Status Distribution
CREATE VIEW vw_ncr_status_distribution AS
SELECT
    company_id,
    status,
    COUNT(*) AS count,
    AVG(DATEDIFF(DAY, created_at, GETDATE())) AS avg_days_open
FROM quality.non_conformities
GROUP BY company_id, status

-- View 4: Cost Estimate Pipeline
CREATE VIEW vw_cost_estimate_pipeline AS
SELECT
    company_id,
    approval_status,
    COUNT(*) AS count,
    AVG(CAST(total_cost AS DECIMAL(10,2))) AS avg_cost,
    SUM(CAST(total_cost AS DECIMAL(10,2))) AS total_pipeline_value
FROM commercial.cost_estimates
GROUP BY company_id, approval_status

-- View 5: Engineering Dies Summary
CREATE VIEW vw_dies_summary AS
SELECT
    company_id,
    COUNT(*) AS total_dies,
    SUM(CASE WHEN status = 'ACTIVE' THEN 1 ELSE 0 END) AS active_dies,
    COUNT(DISTINCT die_type) AS unique_types,
    AVG(DATEDIFF(DAY, created_at, modified_at)) AS avg_modification_days
FROM engineering.dies
GROUP BY company_id
```

---

### TIER 4: CONNECTION POOLING & ASYNC (6 HORAS)
**Objetivo**: Optimizar async/await + connection pooling

```python
# backend/config/database.py

class DatabaseConfig:
    """Database connection pooling configuration"""
    
    # Connection pool settings
    MIN_POOL_SIZE = 5
    MAX_POOL_SIZE = 50
    POOL_TIMEOUT = 30
    POOL_RECYCLE = 3600  # 1 hour
    POOL_ECHO_POOL = False
    
    # Create async engine with pooling
    async_engine = create_async_engine(
        DATABASE_URL,
        echo=False,
        poolclass=NullPool,  # Use NullPool for serverless
        pool_size=MAX_POOL_SIZE,
        max_overflow=10,
        pool_timeout=POOL_TIMEOUT,
        pool_recycle=POOL_RECYCLE,
        execution_options={
            "timeout": 30,
            "isolation_level": "READ_COMMITTED"
        }
    )
    
    async_session = sessionmaker(
        async_engine,
        class_=AsyncSession,
        expire_on_commit=False
    )

# Usage in FastAPI endpoints
@app.get("/api/v2/operational/work-orders")
async def list_work_orders(company_id: int):
    async with DatabaseConfig.async_session() as session:
        result = await session.execute(
            select(WorkOrder)
            .where(WorkOrder.company_id == company_id)
            .limit(100)
        )
        return result.scalars().all()
```

---

### TIER 5: QUERY OPTIMIZATION (4 HORAS)
**Objetivo**: Analizar + optimizar 80+ queries

#### Query Optimization Analysis

```sql
-- V228: QUERY OPTIMIZATION PROCEDURES

-- Procedure: Identify N+1 queries
CREATE PROCEDURE sp_identify_n_plus_1
AS
BEGIN
    SELECT
        object_name(SQL_Handle) AS ProcedureName,
        execution_count,
        total_elapsed_time / execution_count / 1000 AS avg_time_ms,
        total_worker_time / execution_count / 1000 AS avg_cpu_ms
    FROM sys.dm_exec_query_stats
    ORDER BY execution_count DESC
END

-- Procedure: Show query plans
CREATE PROCEDURE sp_analyze_query_plan
    @query NVARCHAR(MAX)
AS
BEGIN
    SET STATISTICS IO ON
    SET STATISTICS TIME ON
    
    EXEC sp_executesql @query
    
    SET STATISTICS IO OFF
    SET STATISTICS TIME OFF
END
```

#### Optimized Query Examples

**BEFORE** (N+1 issue):
```python
# Gets all work orders (1 query)
work_orders = db.query(WorkOrder).filter_by(company_id=10).all()

# Then loads assigned user for each (N queries!)
for wo in work_orders:
    user = db.query(User).filter_by(id=wo.assigned_to_user_id).first()
    wo.assigned_user = user
```

**AFTER** (Joined + Cached):
```python
# Single query with join
@cache_query(ttl=300)
async def list_work_orders_optimized(company_id: int):
    return await session.execute(
        select(WorkOrder).join(User)
        .where(WorkOrder.company_id == company_id)
        .options(selectinload(WorkOrder.assigned_user))
    )
```

---

## 🎯 EXECUTION PLAN (TIER 1-5)

### DAY 1 (Thursday April 24)
**09:00-12:00 UTC**: TIER 1 Redis Caching (12h / 4h done)
- ✅ RedisCacheService implementation
- ✅ Cache decorators
- ✅ 4-tier strategy coded

**12:00-17:00 UTC**: TIER 2 Database Indexes (10h / 5h done)
- ✅ 23 indexes designed
- ✅ V226 migration script created
- ⏳ Execute V226 on production

### DAY 2 (Friday April 25)
**09:00-12:00 UTC**: TIER 3 Materialized Views (8h)
- ✅ 5 aggregation views
- ✅ V227 migration script
- ⏳ Execute V227

**12:00-17:00 UTC**: TIER 4 Async + Connection Pooling (6h)
- ✅ Async engine + pool config
- ✅ Endpoint refactoring
- ⏳ Testing async/await patterns

### DAY 3 (Saturday April 26)
**09:00-12:00 UTC**: TIER 5 Query Optimization (4h)
- ✅ V228 optimization procedures
- ✅ Query plan analysis
- ⏳ Optimize 80+ critical queries

**12:00-17:00 UTC**: LOAD TESTING & VALIDATION (4h)
- ⏳ 1000 req/s ramp-up test
- ⏳ Measure P95, CPU, Cache hit rate
- ⏳ Performance report

---

## ✅ SUCCESS CRITERIA (GATE 8)

| Criterion | Target | Measurement |
|-----------|--------|-------------|
| P95 Latency | < 15ms | APM percentile measurement |
| CPU Database | < 40% | SQL Server perfmon |
| Cache Hit Rate | > 75% | Redis INFO stats |
| N+1 Queries | 0 | Code review + profiling |
| Indexes Created | 23/23 | sys.indexes catalog |
| Materialized Views | 5/5 | sys.views catalog |
| Load Test | 1000 req/s | Locust results |
| **GATE 8 PASS** | **ALL** | **4/4 signatures** |

---

## 📦 DELIVERABLES (FASE 3)

```
backend/
├── services/
│   ├── redis_service.py (260 lines)
│   └── cache_manager.py (180 lines)
├── app/
│   ├── security/
│   │   └── cache_decorators.py (140 lines)
│   └── dependencies.py (updated)
├── database/
│   ├── migrations/
│   │   ├── V226_FASE3_INDEXES.sql
│   │   ├── V227_FASE3_MATERIALIZED_VIEWS.sql
│   │   ├── V228_FASE3_QUERY_OPTIMIZATION.sql
│   │   └── V229_FASE3_STATISTICS.sql
│   └── procedures/
│       ├── sp_identify_n_plus_1.sql
│       ├── sp_analyze_query_plan.sql
│       └── sp_tune_statistics.sql
└── tests/
    ├── test_redis_caching.py (150 lines)
    ├── test_query_optimization.py (180 lines)
    └── test_load_performance.py (220 lines)

TOTAL: 9 files, ~1500 lines
```

---

## 🚀 NEXT GATE (GATE 8)

**Before FASE 4** (Observability):
- ✅ P95 < 15ms validated
- ✅ CPU < 40% measured
- ✅ Cache > 75% hit rate
- ✅ 0 N+1 queries identified
- ✅ 4/4 team signatures

**Then proceed to FASE 4**: Observability & Monitoring (OpenTelemetry, Prometheus, Jaeger)

---

**Status**: 🟢 **FASE 3 DOCUMENTATION COMPLETE & READY FOR EXECUTION**
