"""
FASE 3 — Redis Caching Service
Purpose: Reduce query latency 75-95% via distributed caching
Target: P95 < 15ms, Database CPU -30%, Cache Hit Rate > 75%

Cache Tiers:
- Tier 1: Session (1h TTL) - User + company context
- Tier 2: Query (5m TTL) - SELECT query results
- Tier 3: Metrics (24h TTL) - Aggregations (nightly refresh)
- Tier 4: Master (7d TTL) - Reference data

Integration:
- ConnectionPool: 5-50 connections, automatic reconnection
- Invalidation: ON INSERT/UPDATE/DELETE triggers
- Fallback: Read-through cache with database fallback
"""

import redis
import json
import logging
import asyncio
from typing import Optional, Dict, Any, List, Callable
from datetime import timedelta
from functools import wraps
import hashlib

logger = logging.getLogger(__name__)


class RedisCachingService:
    """Redis caching service with intelligent invalidation + circuit breaker"""

    def __init__(self, host: str = "localhost", port: int = 6379, db: int = 0):
        """Initialize Redis connection pool"""
        self.pool = redis.ConnectionPool(
            host=host,
            port=port,
            db=db,
            max_connections=50,
            socket_keepalive=True,
            socket_keepalive_options={
                1: 1,  # TCP_KEEPIDLE
                2: 3,  # TCP_KEEPINTVL
                3: 5,  # TCP_KEEPCNT
            },
            connection_class=redis.connection.Connection,
            retry_on_timeout=True,
        )
        self.client = redis.Redis(connection_pool=self.pool, decode_responses=True)
        self.circuit_breaker_open = False
        self.circuit_breaker_failures = 0
        self.circuit_breaker_threshold = 10

    def _key(self, *parts: str) -> str:
        """Build cache key from parts"""
        return ":".join(parts)

    def _circuit_breaker_check(self):
        """Check circuit breaker state"""
        if self.circuit_breaker_open:
            logger.warning("Redis circuit breaker OPEN - using database fallback")
            return False
        return True

    def _circuit_breaker_record_failure(self):
        """Record failure and possibly open circuit"""
        self.circuit_breaker_failures += 1
        if self.circuit_breaker_failures >= self.circuit_breaker_threshold:
            self.circuit_breaker_open = True
            logger.error(f"Redis circuit breaker OPENED after {self.circuit_breaker_failures} failures")
            # Attempt reconnection after 60 seconds
            asyncio.create_task(self._circuit_breaker_reset_async())

    async def _circuit_breaker_reset_async(self):
        """Reset circuit breaker after timeout"""
        await asyncio.sleep(60)
        self.circuit_breaker_failures = 0
        self.circuit_breaker_open = False
        logger.info("Redis circuit breaker RESET - attempting reconnection")

    def get(self, key: str) -> Optional[str]:
        """Get value from cache"""
        if not self._circuit_breaker_check():
            return None

        try:
            result = self.client.get(key)
            if result:
                logger.debug(f"Cache HIT: {key}")
                self.circuit_breaker_failures = 0  # Reset on success
                return result
            logger.debug(f"Cache MISS: {key}")
            return None
        except Exception as e:
            logger.error(f"Redis GET error for {key}: {e}")
            self._circuit_breaker_record_failure()
            return None

    def set(self, key: str, value: str, ttl_seconds: int = 300):
        """Set value in cache with TTL"""
        if not self._circuit_breaker_check():
            return False

        try:
            self.client.setex(key, ttl_seconds, value)
            logger.debug(f"Cache SET: {key} (TTL: {ttl_seconds}s)")
            self.circuit_breaker_failures = 0
            return True
        except Exception as e:
            logger.error(f"Redis SET error for {key}: {e}")
            self._circuit_breaker_record_failure()
            return False

    def delete(self, *keys: str):
        """Delete one or more cache keys"""
        if not self._circuit_breaker_check():
            return False

        try:
            if keys:
                self.client.delete(*keys)
                logger.debug(f"Cache DELETE: {len(keys)} keys")
            self.circuit_breaker_failures = 0
            return True
        except Exception as e:
            logger.error(f"Redis DELETE error: {e}")
            self._circuit_breaker_record_failure()
            return False

    def clear_pattern(self, pattern: str):
        """Delete all keys matching pattern"""
        if not self._circuit_breaker_check():
            return False

        try:
            keys = self.client.keys(pattern)
            if keys:
                self.client.delete(*keys)
                logger.debug(f"Cache CLEAR pattern {pattern}: {len(keys)} keys deleted")
            self.circuit_breaker_failures = 0
            return True
        except Exception as e:
            logger.error(f"Redis CLEAR pattern error: {e}")
            self._circuit_breaker_record_failure()
            return False

    def cache_json(self, key: str, obj: Dict[str, Any], ttl_seconds: int = 300):
        """Cache Python object as JSON"""
        try:
            value = json.dumps(obj)
            return self.set(key, value, ttl_seconds)
        except Exception as e:
            logger.error(f"Cache JSON error for {key}: {e}")
            return False

    def get_json(self, key: str) -> Optional[Dict[str, Any]]:
        """Retrieve cached JSON object"""
        try:
            value = self.get(key)
            if value:
                return json.loads(value)
            return None
        except Exception as e:
            logger.error(f"Get JSON error for {key}: {e}")
            return None

    def cache_decorated(self, ttl_seconds: int = 300, key_builder: Optional[Callable] = None):
        """
        Decorator: Cache function result in Redis

        Usage:
            @cache_decorated(ttl_seconds=300, key_builder=lambda args: f"query:{args[0]}")
            async def get_employee(staff_id: str) -> dict:
                return db.execute_query("SELECT * FROM staff WHERE id=?", [staff_id])
        """
        def decorator(func):
            @wraps(func)
            async def async_wrapper(*args, **kwargs):
                # Build cache key
                if key_builder:
                    cache_key = key_builder(args, kwargs)
                else:
                    # Auto-generate key from function name and first arg
                    cache_key = self._key(func.__name__, str(args[0]) if args else "")

                # Try cache first
                cached = self.get_json(cache_key)
                if cached:
                    logger.debug(f"Cache HIT from decorator: {cache_key}")
                    return cached

                # Cache miss - execute function
                result = await func(*args, **kwargs)

                # Store in cache
                if result:
                    self.cache_json(cache_key, result, ttl_seconds)
                    logger.debug(f"Cache SET from decorator: {cache_key}")

                return result

            @wraps(func)
            def sync_wrapper(*args, **kwargs):
                # Build cache key
                if key_builder:
                    cache_key = key_builder(args, kwargs)
                else:
                    cache_key = self._key(func.__name__, str(args[0]) if args else "")

                # Try cache first
                cached = self.get_json(cache_key)
                if cached:
                    logger.debug(f"Cache HIT from decorator: {cache_key}")
                    return cached

                # Cache miss - execute function
                result = func(*args, **kwargs)

                # Store in cache
                if result:
                    self.cache_json(cache_key, result, ttl_seconds)

                return result

            # Return async or sync wrapper based on function type
            import asyncio as _asyncio
            if _asyncio.iscoroutinefunction(func):
                return async_wrapper
            else:
                return sync_wrapper

        return decorator


# ============================================================================
# TIER 1: SESSION CACHE (1 hour TTL)
# ============================================================================

class SessionCacheService(RedisCachingService):
    """Cache user sessions, company context, security levels"""

    SESSION_TTL = 3600  # 1 hour

    def cache_user_session(self, user_id: str, company_id: str, user_data: Dict[str, Any]):
        """Cache authenticated user session"""
        key = self._key("session", user_id, company_id)
        self.cache_json(key, user_data, self.SESSION_TTL)
        logger.info(f"Session cached: {user_id} (company {company_id})")

    def get_user_session(self, user_id: str, company_id: str) -> Optional[Dict[str, Any]]:
        """Retrieve cached user session"""
        key = self._key("session", user_id, company_id)
        return self.get_json(key)

    def invalidate_user_session(self, user_id: str, company_id: str = None):
        """Invalidate user session(s)"""
        if company_id:
            key = self._key("session", user_id, company_id)
            self.delete(key)
        else:
            # Invalidate all sessions for this user
            pattern = self._key("session", user_id, "*")
            self.clear_pattern(pattern)
        logger.info(f"Session invalidated: {user_id}")


# ============================================================================
# TIER 2: QUERY CACHE (5 minutes TTL)
# ============================================================================

class QueryCacheService(RedisCachingService):
    """Cache SELECT query results"""

    QUERY_TTL = 300  # 5 minutes

    def cache_query_result(self, query_name: str, company_id: str, params_hash: str, result: List[Dict[str, Any]]):
        """Cache query result with invalidation tracking"""
        key = self._key("query", query_name, company_id, params_hash)
        self.cache_json(key, {"rows": result, "count": len(result)}, self.QUERY_TTL)

        # Track for invalidation
        tracking_key = self._key("query_tracking", company_id, query_name)
        self.client.sadd(tracking_key, key)  # Add to set for bulk invalidation

    def get_query_result(self, query_name: str, company_id: str, params_hash: str) -> Optional[List[Dict[str, Any]]]:
        """Retrieve cached query result"""
        key = self._key("query", query_name, company_id, params_hash)
        cached = self.get_json(key)
        return cached.get("rows") if cached else None

    def invalidate_query_cache(self, company_id: str, table_name: str):
        """Invalidate all queries affected by table change"""
        # Find queries that select from this table
        pattern = self._key("query_tracking", company_id, "*")
        tracking_keys = self.client.keys(pattern)

        for tracking_key in tracking_keys:
            query_keys = self.client.smembers(tracking_key)
            if query_keys:
                self.delete(*query_keys)
                self.delete(tracking_key)

        logger.info(f"Invalidated query cache for {table_name} (company {company_id})")


# ============================================================================
# TIER 3: METRICS CACHE (24 hours TTL - Nightly refresh)
# ============================================================================

class MetricsCacheService(RedisCachingService):
    """Cache computed metrics & aggregations (nightly refresh at 02:00 UTC)"""

    METRICS_TTL = 86400  # 24 hours

    def cache_work_order_metrics(self, company_id: str, date: str, metrics: Dict[str, Any]):
        """Cache WO metrics computed nightly"""
        key = self._key("metrics", "work_orders", company_id, date)
        self.cache_json(key, metrics, self.METRICS_TTL)

    def get_work_order_metrics(self, company_id: str, date: str) -> Optional[Dict[str, Any]]:
        """Get cached WO metrics"""
        key = self._key("metrics", "work_orders", company_id, date)
        return self.get_json(key)

    def cache_ncr_trends(self, company_id: str, metrics: Dict[str, Any]):
        """Cache NCR trending metrics"""
        key = self._key("metrics", "ncr_trends", company_id)
        self.cache_json(key, metrics, self.METRICS_TTL)

    def get_ncr_trends(self, company_id: str) -> Optional[Dict[str, Any]]:
        """Get cached NCR trends"""
        key = self._key("metrics", "ncr_trends", company_id)
        return self.get_json(key)

    def cache_dies_maintenance_due(self, company_id: str, due_dies: List[Dict[str, Any]]):
        """Cache dies due for maintenance"""
        key = self._key("metrics", "maintenance_due", company_id)
        self.cache_json(key, {"due_dies": due_dies, "count": len(due_dies)}, self.METRICS_TTL)

    def get_dies_maintenance_due(self, company_id: str) -> Optional[List[Dict[str, Any]]]:
        """Get cached maintenance-due dies"""
        key = self._key("metrics", "maintenance_due", company_id)
        cached = self.get_json(key)
        return cached.get("due_dies") if cached else None

    def refresh_all_metrics(self, company_id: str):
        """Refresh all metrics for company (called nightly 02:00 UTC)"""
        # Delete all metrics for this company - will be recomputed
        pattern = self._key("metrics", "*", company_id, "*")
        self.clear_pattern(pattern)
        logger.info(f"Metrics cache refreshed for company {company_id}")


# ============================================================================
# TIER 4: MASTER DATA CACHE (7 days TTL)
# ============================================================================

class MasterDataCacheService(RedisCachingService):
    """Cache reference data (machines, components, etc.)"""

    MASTER_TTL = 604800  # 7 days

    def cache_companies(self, companies: List[Dict[str, Any]]):
        """Cache all companies"""
        key = self._key("master", "companies")
        self.cache_json(key, companies, self.MASTER_TTL)

    def get_companies(self) -> Optional[List[Dict[str, Any]]]:
        """Get cached companies"""
        key = self._key("master", "companies")
        cached = self.get_json(key)
        return cached if isinstance(cached, list) else None

    def cache_machines(self, company_id: str, machines: List[Dict[str, Any]]):
        """Cache machines for company"""
        key = self._key("master", "machines", company_id)
        self.cache_json(key, machines, self.MASTER_TTL)

    def get_machines(self, company_id: str) -> Optional[List[Dict[str, Any]]]:
        """Get cached machines"""
        key = self._key("master", "machines", company_id)
        cached = self.get_json(key)
        return cached if isinstance(cached, list) else None

    def invalidate_master_data(self, data_type: str, company_id: str = None):
        """Invalidate master data"""
        if company_id:
            pattern = self._key("master", data_type, company_id)
        else:
            pattern = self._key("master", data_type, "*")
        self.clear_pattern(pattern)
        logger.info(f"Master data cache invalidated: {data_type}")


# ============================================================================
# SINGLETON INSTANCES (Global cache services)
# ============================================================================

_redis_client: Optional[RedisCachingService] = None
_session_cache: Optional[SessionCacheService] = None
_query_cache: Optional[QueryCacheService] = None
_metrics_cache: Optional[MetricsCacheService] = None
_master_cache: Optional[MasterDataCacheService] = None


def init_redis_cache(host: str = "localhost", port: int = 6379):
    """Initialize global Redis cache services"""
    global _redis_client, _session_cache, _query_cache, _metrics_cache, _master_cache

    _redis_client = RedisCachingService(host, port)
    _session_cache = SessionCacheService(host, port)
    _query_cache = QueryCacheService(host, port)
    _metrics_cache = MetricsCacheService(host, port)
    _master_cache = MasterDataCacheService(host, port)

    logger.info(f"Redis cache services initialized ({host}:{port})")


def get_session_cache() -> SessionCacheService:
    """Get session cache service"""
    if _session_cache is None:
        init_redis_cache()
    return _session_cache


def get_query_cache() -> QueryCacheService:
    """Get query cache service"""
    if _query_cache is None:
        init_redis_cache()
    return _query_cache


def get_metrics_cache() -> MetricsCacheService:
    """Get metrics cache service"""
    if _metrics_cache is None:
        init_redis_cache()
    return _metrics_cache


def get_master_cache() -> MasterDataCacheService:
    """Get master data cache service"""
    if _master_cache is None:
        init_redis_cache()
    return _master_cache
