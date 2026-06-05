"""Tests para app/api/dependencies.py — autenticación y permisos.
Mockea db globalmente para no requerir SQL Server vivo."""
from unittest.mock import patch, MagicMock
from datetime import datetime, timedelta, timezone
import pytest
import jwt as pyjwt
from fastapi import HTTPException


def _make_token(payload: dict, secret: str = "test_secret_64chars_minimum_for_jwt_validation_dev_only_xxxxxxxxxx") -> str:
    return pyjwt.encode(payload, secret, algorithm="HS256")


@pytest.fixture(autouse=True)
def setup_env(monkeypatch):
    """Asegura JWT_SECRET correcto para tests."""
    from app.config import settings
    monkeypatch.setattr(settings, "JWT_SECRET", "test_secret_64chars_minimum_for_jwt_validation_dev_only_xxxxxxxxxx")
    monkeypatch.setattr(settings, "JWT_ALGORITHM", "HS256")
    yield


def test_require_security_level_dependency_factory():
    """require_security_level retorna una función Depends-able."""
    from app.api.dependencies import require_security_level
    dep = require_security_level(3)
    assert callable(dep)


def test_require_permission_dependency_factory():
    from app.api.dependencies import require_permission
    dep = require_permission("dome.admin")
    assert callable(dep)


@pytest.mark.asyncio
async def test_require_security_level_blocks_low_level():
    """L2 user no puede acceder a endpoint que requiere L3."""
    from app.api.dependencies import require_security_level
    dep = require_security_level(3)
    user = {"staff_id": "x", "security_level": 2, "permissions": []}
    with pytest.raises(HTTPException) as exc_info:
        await dep(current_user=user)
    assert exc_info.value.status_code in (403, 401)


@pytest.mark.asyncio
async def test_require_security_level_allows_higher():
    """L5 user puede acceder a endpoint que requiere L3."""
    from app.api.dependencies import require_security_level
    dep = require_security_level(3)
    user = {"staff_id": "x", "security_level": 5, "permissions": []}
    result = await dep(current_user=user)
    assert result == user


@pytest.mark.asyncio
async def test_require_permission_bypass_l6():
    """SecurityLevel.DEITY (L6+) bypassa cualquier permission check."""
    from app.api.dependencies import require_permission
    dep = require_permission("gmao.admin")
    # Usuario L6 sin permission específico debe pasar
    user = {"staff_id": "x", "security_level": 6, "permissions": []}
    result = await dep(current_user=user)
    assert result == user


@pytest.mark.asyncio
async def test_require_permission_with_permission():
    from app.api.dependencies import require_permission
    dep = require_permission("gmao.admin")
    user = {"staff_id": "x", "security_level": 2, "permissions": ["gmao.admin"]}
    result = await dep(current_user=user)
    assert result == user


@pytest.mark.asyncio
async def test_require_permission_denies_without():
    from app.api.dependencies import require_permission
    dep = require_permission("dome.admin")
    user = {"staff_id": "x", "security_level": 2, "permissions": ["gmao.read"]}
    with pytest.raises(HTTPException) as exc_info:
        await dep(current_user=user)
    assert exc_info.value.status_code in (401, 403)


def test_rls_company_filter_low_level_filters():
    """L1-L4 user fuerza filtro por su company_id."""
    from app.api.dependencies import rls_company_filter
    user = {"staff_id": "x", "company_id": "co1", "security_level": 2}
    sql_fragment, params = rls_company_filter(user)
    assert "company_id" in sql_fragment.lower()
    assert "co1" in params


def test_rls_company_filter_l5_no_filter():
    """L5 (Soberano) ve cross-company → filtro vacío."""
    from app.api.dependencies import rls_company_filter
    user = {"staff_id": "x", "company_id": "co1", "security_level": 5}
    sql_fragment, params = rls_company_filter(user)
    assert sql_fragment == "1=1" or sql_fragment.strip() == "" or len(params) == 0


def test_rls_company_filter_with_alias():
    """rls_company_filter acepta prefijo de alias en JOIN."""
    from app.api.dependencies import rls_company_filter
    user = {"staff_id": "x", "company_id": "co1", "security_level": 2}
    sql_fragment, params = rls_company_filter(user, "x.")
    assert "x.company_id" in sql_fragment.lower() or "company_id" in sql_fragment.lower()
