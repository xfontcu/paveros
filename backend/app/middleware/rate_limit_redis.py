"""Redis-backed rate limiter — comparte cuenta entre múltiples workers/instancias.
Si REDIS_URL no está configurado, fallback transparente al in-memory limiter."""
from __future__ import annotations
import logging
import time
from typing import Optional
from app.config import settings

logger = logging.getLogger(__name__)

_redis_client = None


def _get_redis():
    global _redis_client
    if _redis_client is not None:
        return _redis_client
    if not settings.REDIS_URL:
        return None
    try:
        import redis
        _redis_client = redis.from_url(
            settings.REDIS_URL,
            decode_responses=True,
            socket_connect_timeout=2,
            socket_timeout=2,
            health_check_interval=30,
        )
        _redis_client.ping()
        logger.info("Redis rate limiter inicializado: %s", settings.REDIS_URL)
        return _redis_client
    except Exception as e:
        logger.warning("Redis no disponible (%s), fallback in-memory", e)
        _redis_client = False
        return None


def check_rate_limit(
    ip: str, rule_label: str, max_requests: int, window_seconds: int
) -> tuple[bool, int]:
    """Sliding window rate-limit con Redis.
    Devuelve (is_blocked, retry_after_seconds). Si Redis no disponible, devuelve (False, 0)
    para que el caller use el counter in-memory."""
    r = _get_redis()
    if r is None:
        return (False, 0)

    key = f"{settings.REDIS_RATE_LIMIT_PREFIX}{ip}:{rule_label}"
    now_ms = int(time.time() * 1000)
    window_ms = window_seconds * 1000
    cutoff = now_ms - window_ms

    try:
        pipe = r.pipeline()
        pipe.zremrangebyscore(key, 0, cutoff)
        pipe.zcard(key)
        pipe.zadd(key, {f"{now_ms}-{ip}": now_ms})
        pipe.expire(key, window_seconds + 1)
        _, count, _, _ = pipe.execute()

        if count >= max_requests:
            oldest_member = r.zrange(key, 0, 0, withscores=True)
            if oldest_member:
                oldest_ms = int(oldest_member[0][1])
                retry_after = max(1, (oldest_ms + window_ms - now_ms) // 1000 + 1)
            else:
                retry_after = window_seconds
            return (True, retry_after)
        return (False, 0)
    except Exception as e:
        logger.warning("Redis rate-limit error (%s), fallback in-memory", e)
        return (False, 0)
