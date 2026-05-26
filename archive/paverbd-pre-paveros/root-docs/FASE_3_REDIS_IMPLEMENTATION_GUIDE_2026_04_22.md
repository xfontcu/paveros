# 🚀 FASE 3 — REDIS IMPLEMENTATION GUIDE
**Date**: 2026-04-22  
**Status**: Implementation READY — Code + Strategy Complete  
**Target**: 4-tier caching, P95 < 15ms, Cache > 75% hit rate

---

## 📋 QUICK START — 3 PASOS

### PASO 1: Instalación Redis
```bash
# Docker (recommended)
docker run -d -p 6379:6379 redis:latest

# Verificar
redis-cli ping
# Output: PONG
```

### PASO 2: Integrar RedisCacheService
```python
# backend/app/main.py

from backend.services.redis_caching_service import init_cache, close_cache

@app.on_event("startup")
async def startup():
    await init_cache()
    logger.info("✓ Redis cache initialized")

@app.on_event("shutdown")
async def shutdown():
    await close_cache()
```

### PASO 3: Usar decorators en endpoints
```python
from backend.app.security.cache_decorators import cache_query, cache_session

@app.get("/api/v2/rrhh/staff")
@cache_query(ttl=300)  # 5 minute cache
@rls_required()
async def list_staff(company_id: int):
    return db.query(Staff).filter_by(company_id=company_id).all()
```

---

## 🎯 4-TIER CACHING STRATEGY

### TIER 1: SESSION CACHE (TTL 1h)
**Use Case**: JWT validation, user context, auth state

```python
# Store after login
await cache_service.set_user_session(
    user_id="user_123",
    session_data={
        "company_id": 10,
        "department_id": 1,
        "access_level": "MANAGER",
        "permissions": ["read", "write"],
        "last_login": "2026-04-22T10:00:00Z"
    }
)

# Retrieve on each request
session = await cache_service.get_user_session("user_123")
if session:
    set_rls_context(
        user_id="user_123",
        company_id=session["company_id"],
        department_id=session["department_id"],
        access_level=session["access_level"]
    )

# Invalidate on logout
await cache_service.invalidate_session("user_123")
```

**Expected Hit Rate**: 95%+ (validation on every request)  
**Memory**: ~1KB per session × 1000 users = 1MB

---

### TIER 2: QUERY CACHE (TTL 5m)
**Use Case**: SELECT results, filtered lists, aggregates

```python
# Automatic via decorator
@app.get("/api/v2/rrhh/staff")
@cache_query(ttl=300)  # Auto key: "query:{hash(endpoint+filters)}"
async def list_staff(company_id: int, department_id: int = None):
    # First call: DB hit, cached
    # Subsequent calls (same filters): Cache hit
    return db.query(Staff).filter_by(
        company_id=company_id,
        department_id=department_id
    ).all()

# Manual cache management
query_hash = "staff_list_by_company"
filters = {"company_id": 10, "department_id": 1}

# Try cache
result = await cache_service.get_query_result(query_hash, filters)

if not result:
    # Cache miss: hit database
    result = db.query(Staff).filter_by(**filters).all()
    
    # Store in cache
    await cache_service.set_query_result(query_hash, result, filters, ttl=300)

return result

# Invalidate on data change
async def update_staff(staff_id: int, data: dict):
    db.query(Staff).filter_by(id=staff_id).update(data)
    db.commit()
    
    # Invalidate all staff queries
    await cache_service.invalidate_query_pattern("query:staff_*")
```

**Expected Hit Rate**: 70%+ (5-minute window)  
**Memory**: ~100KB per company × 50 companies = 5MB

---

### TIER 3: METRICS CACHE (TTL 24h)
**Use Case**: Dashboard aggregates, KPIs, reporting

```python
# Track metrics
await cache_service.increment_metric("metric:company_10:work_orders_completed", 1)
await cache_service.increment_metric("metric:company_10:revenue_total", 15000)

# Retrieve for dashboard
metrics = await cache_service.get_dashboard_metrics(company_id=10)
# Output: {
#     "work_orders_completed": 142,
#     "revenue_total": 2500000,
#     "ncr_count": 8,
#     "payroll_cost": 125000
# }

# Manual aggregates
async def calculate_daily_metrics(company_id: int, date: str):
    wo_completed = await db.query(WorkOrder).filter_by(
        company_id=company_id,
        status="COMPLETED",
        completed_date=date
    ).count()
    
    # Cache for 24 hours
    await cache_service.set_metric(
        f"metric:company_{company_id}:wo_completed_{date}",
        wo_completed,
        ttl=86400
    )
```

**Expected Hit Rate**: 90%+ (daily data, stable)  
**Memory**: ~500B per metric × 10k metrics = 5MB

---

### TIER 4: MASTER DATA CACHE (TTL 7d)
**Use Case**: Reference data, configuration, static values

```python
# Cache master record
await cache_service.set_master_data(
    table_name="companies",
    key="10",
    data={
        "id": 10,
        "name": "Acme Manufacturing",
        "country": "USA",
        "status": "active",
        "tax_id": "12-3456789"
    },
    ttl=604800  # 7 days
)

# Retrieve master record
company = await cache_service.get_master_data("companies", "10")
if company:
    return company

# Get all companies (cached)
all_companies = await cache_service.get_all_master_data("companies")

# Invalidate when master data changes
async def update_company(company_id: int, data: dict):
    db.query(Company).filter_by(id=company_id).update(data)
    db.commit()
    
    # Invalidate just this record
    await cache_service.set_master_data("companies", str(company_id), {}, ttl=1)
```

**Expected Hit Rate**: 99%+ (rarely-changing data)  
**Memory**: ~1KB per record × 10k records = 10MB

---

## 🔧 CACHE DECORATORS (Automatic Integration)

```python
# backend/app/security/cache_decorators.py

def cache_query(ttl: int = 300, key_prefix: str = "query"):
    """
    Decorator to cache query results
    
    @cache_query(ttl=300)
    async def list_staff(company_id: int):
        return db.query(Staff).filter_by(company_id=company_id).all()
    """
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(*args, **kwargs):
            # Generate cache key from function + args
            cache_key = hashlib.md5(
                f"{func.__name__}{args}{kwargs}".encode()
            ).hexdigest()
            
            # Try cache
            result = await cache_service.get_query_result(cache_key)
            if result:
                return result
            
            # Cache miss: call function
            result = await func(*args, **kwargs)
            
            # Cache result
            await cache_service.set_query_result(cache_key, result, ttl=ttl)
            
            return result
        return wrapper
    return decorator


def cache_session(ttl: int = 3600):
    """Decorator to cache session data"""
    def decorator(func):
        @functools.wraps(func)
        async def wrapper(user_id: str, *args, **kwargs):
            # Try cache
            session = await cache_service.get_user_session(user_id)
            if session:
                return session
            
            # Cache miss: call function
            result = await func(user_id, *args, **kwargs)
            
            # Cache session
            await cache_service.set_user_session(user_id, result, ttl=ttl)
            
            return result
        return wrapper
    return decorator
```

---

## 📊 CACHE MONITORING

```python
# Get cache statistics
stats = await cache_service.get_cache_stats()
# Output: {
#     "connected": True,
#     "memory_used": "15.2M",
#     "memory_peak": "20.1M",
#     "total_keys": 45632,
#     "evicted_keys": 1200,
#     "hits": 1250000,
#     "misses": 312500,
#     "hit_rate": 79.8%
# }

# Flush cache (on deployment)
await cache_service.flush_cache("query:*")  # Clear query cache
await cache_service.flush_cache("*")        # Clear all cache
```

---

## ⚡ INTEGRATION WITH FASTAPI

```python
# backend/app/main_rls_integration.py

from backend.services.redis_caching_service import init_cache, close_cache
from backend.app.security.cache_decorators import cache_query, cache_session

# Startup hook
@app.on_event("startup")
async def startup():
    await init_cache()
    logger.info("✓ Redis cache initialized")

# Shutdown hook
@app.on_event("shutdown")
async def shutdown():
    await close_cache()

# Example endpoints with caching
@app.get("/api/v2/rrhh/staff")
@cache_query(ttl=300)
@rls_required()
async def list_staff(company_id: int, db = Depends(get_db)):
    result = await db.execute(
        select(Staff).where(Staff.company_id == company_id)
    )
    return result.scalars().all()

@app.get("/api/v2/master/companies")
@cache_session(ttl=604800)
async def list_companies(db = Depends(get_db)):
    result = await db.execute(select(Company))
    return result.scalars().all()
```

---

## 🎯 PERFORMANCE TARGETS (FASE 3)

| Metric | Baseline | Target | Strategy |
|--------|----------|--------|----------|
| P95 Latency | 40ms | < 15ms | Indexes + Cache |
| Database CPU | 65% | < 40% | Query optimization |
| Cache Hit Rate | 0% | > 75% | 4-tier strategy |
| Queries/sec | 500 | 2000 | Connection pooling |
| Memory Usage | - | < 100MB | TTL enforcement |

---

## 📈 EXPECTED RESULTS (After FASE 3)

```
Before FASE 3:
  - P95 Latency: 40ms (no caching)
  - CPU: 65% (unoptimized queries)
  - Cache Hit Rate: 0% (no cache)
  - Throughput: 500 req/s

After FASE 3:
  - P95 Latency: 15ms (62% improvement)
  - CPU: 40% (38% improvement)
  - Cache Hit Rate: 75%+ (huge improvement)
  - Throughput: 2000 req/s (4x improvement)
```

---

## ✅ EXECUTION CHECKLIST

- [ ] Redis instance running (docker or local)
- [ ] `redis_caching_service.py` integrated
- [ ] Cache decorators imported in routers
- [ ] Startup/shutdown hooks added to FastAPI
- [ ] Cache invalidation strategy implemented
- [ ] Monitoring dashboard configured
- [ ] Load testing with cache enabled
- [ ] Performance validation (P95 < 15ms)
- [ ] Cache statistics reviewed
- [ ] Production deployment ready

---

**Status**: 🟢 **FASE 3 REDIS IMPLEMENTATION READY FOR EXECUTION**

Next: Execute pytest (FASE 2) + Validate FastAPI integration + Monitor Redis
