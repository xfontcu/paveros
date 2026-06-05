"""Cache TTL corto del perfil de usuario para get_current_user.
Reduce 4+ queries a BD por request a 0 durante TTL (default 15s).

Usa Redis si REDIS_URL está disponible (compartido entre workers),
fallback a LRU en memoria. Invalidación automática por TTL."""
from __future__ import annotations
import json
import logging
import time
from collections import OrderedDict
from typing import Optional
from app.config import settings

logger = logging.getLogger(__name__)

_DEFAULT_TTL = 15
_MAX_INMEM = 2048
_inmem: OrderedDict[str, tuple[float, dict]] = OrderedDict()

_redis = None


def _get_redis():
    global _redis
    if _redis is not None:
        return _redis if _redis is not False else None
    if not settings.REDIS_URL:
        _redis = False
        return None
    try:
        import redis
        _redis = redis.from_url(settings.REDIS_URL, decode_responses=True, socket_timeout=1)
        _redis.ping()
        return _redis
    except Exception as e:
        logger.debug("auth_cache: Redis no disponible (%s), in-memory only", e)
        _redis = False
        return None


def get_user_profile(staff_id: str) -> Optional[dict]:
    """Devuelve el perfil cacheado o None si miss/expired."""
    r = _get_redis()
    if r is not None:
        try:
            raw = r.get(f"auth:user:{staff_id}")
            if raw:
                return json.loads(raw)
        except Exception:
            pass
    entry = _inmem.get(staff_id)
    if entry:
        expires_at, payload = entry
        if expires_at > time.time():
            _inmem.move_to_end(staff_id)
            return payload
        _inmem.pop(staff_id, None)
    return None


def set_user_profile(staff_id: str, payload: dict, ttl: int = _DEFAULT_TTL) -> None:
    """Cachea el perfil. ttl en segundos."""
    r = _get_redis()
    if r is not None:
        try:
            r.setex(f"auth:user:{staff_id}", ttl, json.dumps(payload, default=str))
            return
        except Exception:
            pass
    _inmem[staff_id] = (time.time() + ttl, payload)
    if len(_inmem) > _MAX_INMEM:
        _inmem.popitem(last=False)


def invalidate_user(staff_id: str) -> None:
    """Invalida cache de un staff_id (llamar tras cambios de rol o desactivación)."""
    r = _get_redis()
    if r is not None:
        try:
            r.delete(f"auth:user:{staff_id}")
        except Exception:
            pass
    _inmem.pop(staff_id, None)
