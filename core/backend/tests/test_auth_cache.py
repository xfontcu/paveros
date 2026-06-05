"""Tests para app/core/auth_cache.py — cache TTL del perfil de usuario.
Sin Redis (forzamos fallback in-memory para tests deterministas)."""
import time
import pytest


@pytest.fixture(autouse=True)
def disable_redis(monkeypatch):
    """Fuerza fallback in-memory deshabilitando REDIS_URL."""
    from app.config import settings
    monkeypatch.setattr(settings, "REDIS_URL", "")
    # Reset módulo state
    from app.core import auth_cache
    auth_cache._inmem.clear()
    auth_cache._redis = False  # marca como "no disponible" → in-memory
    yield


def test_cache_miss_returns_none():
    from app.core.auth_cache import get_user_profile
    assert get_user_profile("nonexistent-id") is None


def test_set_and_get():
    from app.core.auth_cache import get_user_profile, set_user_profile
    payload = {"staff_id": "abc", "role": "OPERATOR"}
    set_user_profile("abc", payload, ttl=10)
    assert get_user_profile("abc") == payload


def test_ttl_expiry():
    from app.core.auth_cache import get_user_profile, set_user_profile
    set_user_profile("transient", {"x": 1}, ttl=1)
    assert get_user_profile("transient") == {"x": 1}
    time.sleep(1.1)
    assert get_user_profile("transient") is None


def test_invalidate():
    from app.core.auth_cache import get_user_profile, set_user_profile, invalidate_user
    set_user_profile("user-x", {"role": "ADMIN"}, ttl=60)
    assert get_user_profile("user-x") is not None
    invalidate_user("user-x")
    assert get_user_profile("user-x") is None


def test_inmem_lru_eviction():
    """Cuando excede _MAX_INMEM, se evictan los más antiguos."""
    from app.core import auth_cache
    auth_cache._MAX_INMEM = 5  # patch temporal para test rápido
    for i in range(10):
        auth_cache.set_user_profile(f"user-{i}", {"i": i}, ttl=60)
    # Solo los 5 últimos sobreviven
    assert auth_cache.get_user_profile("user-0") is None
    assert auth_cache.get_user_profile("user-9") == {"i": 9}
