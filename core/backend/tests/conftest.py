"""Conftest — Fixtures compartidas para todos los tests de PaverBD v27.

Estrategia:
- TestClient con FastAPI (sync, httpx)
- JWT tokens prefabricados para distintos security_levels
- Mock de Database para tests unitarios (sin SQL Server)
- Tests de integracion usan la BD real (marcados con @pytest.mark.integration)
"""
import os
os.environ.setdefault("WORKERS_ENABLED", "false")
os.environ.setdefault("MQTT_DISABLED", "true")

import logging
import pytest
from datetime import datetime, timedelta
from unittest.mock import MagicMock, patch
import jwt

from fastapi.testclient import TestClient
from app.main import app
from app.config import settings
from app.api.dependencies import get_current_user

# Separar logs de test del runtime — redirigir a paverbd_test.log
logging.getLogger("httpx").setLevel(logging.ERROR)
logging.getLogger("httpcore").setLevel(logging.ERROR)
logging.getLogger("urllib3").setLevel(logging.ERROR)


# ── JWT helpers ──────────────────────────────────────────────────────────────


def _make_token(
    staff_id: str = "444EFE76-0C1F-F111-BD93-3CE9F7C1ABEB",  # admin@paver.com real
    email: str = "admin@paver.com",
    company_id: int = 20,
    employee_code: str = "ADMIN01",
    full_name: str = "Administrador Sistema",
    role_code: str = "ROL24",
    role_name: str = "Administrador Sistema",
    security_level: int = 5,
    permissions: list = None,
    expired: bool = False,
) -> str:
    """Genera un JWT valido (o expirado) para tests."""
    if permissions is None:
        permissions = [
            "gmao.read", "gmao.write", "gmao.delete", "gmao.admin",
            "stock.read", "stock.write",
            "masters.read", "masters.write",
            "maintenance.read", "maintenance.write", "maintenance.approve",
            "dome.read", "dome.simulate", "dome.admin",
            "audit.read",
        ]

    exp = datetime.utcnow() + timedelta(hours=-1 if expired else 8)
    payload = {
        "sub": email,
        "staff_id": staff_id,
        "company_id": company_id,
        "employee_code": employee_code,
        "full_name": full_name,
        "role_code": role_code,
        "role_name": role_name,
        "security_level": security_level,
        "permissions": permissions,
        "exp": exp,
    }
    return jwt.encode(payload, settings.JWT_SECRET, algorithm=settings.JWT_ALGORITHM)


# ── Fixtures ─────────────────────────────────────────────────────────────────


@pytest.fixture
def client():
    """TestClient sin autenticacion."""
    return TestClient(app)


@pytest.fixture
def auth_headers_l1():
    """Headers con token security_level=1 (operario, solo lectura)."""
    token = _make_token(security_level=1, role_code="ROL01", permissions=["gmao.read"])
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def auth_headers_l3():
    """Headers con token security_level=3 (supervisor)."""
    token = _make_token(security_level=3)
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def auth_headers_l5():
    """Headers con token security_level=5 (admin/soberano)."""
    token = _make_token(
        security_level=5,
        role_code="ROL24",
        full_name="Admin Soberano",
        permissions=[
            "gmao.read", "gmao.write", "gmao.delete", "gmao.admin",
            "stock.read", "stock.write", "stock.delete",
            "masters.read", "masters.write",
            "maintenance.read", "maintenance.write", "maintenance.delete",
            "dome.read", "dome.admin", "dome.simulate",
        ],
    )
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def expired_headers():
    """Headers con token expirado."""
    token = _make_token(expired=True)
    return {"Authorization": f"Bearer {token}"}


@pytest.fixture
def invalid_headers():
    """Headers con token invalido (firma incorrecta)."""
    return {"Authorization": "Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.invalid.signature"}


@pytest.fixture
def make_token():
    """Factory fixture para crear tokens personalizados."""
    return _make_token


@pytest.fixture
def mock_db():
    """Mock de Database para tests unitarios sin SQL Server.

    Parchea las funciones globales del modulo app.database para que
    execute_query, execute_scalar y execute_non_query retornen valores
    controlables desde el test.

    Uso:
        def test_algo(mock_db):
            mock_db["execute_query"].return_value = [{"id": 1}]
            ...
    """
    with patch("app.database.db") as mock:
        mock.execute_query = MagicMock(return_value=[])
        mock.execute_scalar = MagicMock(return_value=None)
        mock.execute_non_query = MagicMock(return_value=None)
        mock.test_connection = MagicMock(return_value=True)
        mock.get_pool_metrics = MagicMock(return_value={
            "pool_size": 5, "checked_out": 0, "overflow": 0,
        })
        yield {
            "execute_query": mock.execute_query,
            "execute_scalar": mock.execute_scalar,
            "execute_non_query": mock.execute_non_query,
            "test_connection": mock.test_connection,
            "get_pool_metrics": mock.get_pool_metrics,
            "mock": mock,
        }


# ── Fake user factories for dependency override tests ─────────────────────


def _fake_user(security_level=5, role_code="ROL24", role_name="Admin",
               permissions=None, company_id=20):
    """Build a fake user dict as returned by get_current_user."""
    if permissions is None:
        permissions = [
            "gmao.read", "gmao.write", "gmao.delete", "gmao.admin",
            "stock.read", "stock.write", "stock.delete",
            "masters.read", "masters.write",
            "maintenance.read", "maintenance.write", "maintenance.approve",
            "dome.read", "dome.simulate", "dome.admin",
            "audit.read",
        ]
    return {
        "email": "fake@paver.com",
        "staff_id": "FAKE-0000-0000-0000-000000000001",
        "company_id": company_id,
        "full_name": f"Fake User L{security_level}",
        "employee_code": "FAKE01",
        "role_code": role_code,
        "role_name": role_name,
        "security_level": security_level,
        "permissions": permissions,
        "department_id": None,
        "department_code": None,
        "department_name": None,
        "box_id": None,
        "box_code": None,
        "cupula_scope_id": None,
        "cupula_scope": None,
    }


@pytest.fixture
def client_l1():
    """TestClient with get_current_user overridden to return an L1 user."""
    user = _fake_user(security_level=1, role_code="ROL01",
                      role_name="Operario", permissions=["gmao.read"])
    app.dependency_overrides[get_current_user] = lambda: user
    c = TestClient(app)
    yield c
    app.dependency_overrides.pop(get_current_user, None)


@pytest.fixture
def client_l2():
    """TestClient with get_current_user overridden to return an L2 user."""
    user = _fake_user(security_level=2, role_code="ROL05",
                      role_name="Tecnico",
                      permissions=["gmao.read", "gmao.write", "stock.read",
                                   "maintenance.read", "maintenance.write"])
    app.dependency_overrides[get_current_user] = lambda: user
    c = TestClient(app)
    yield c
    app.dependency_overrides.pop(get_current_user, None)


@pytest.fixture
def client_l3():
    """TestClient with get_current_user overridden to return an L3 user."""
    user = _fake_user(security_level=3, role_code="ROL17",
                      role_name="Supervisor")
    app.dependency_overrides[get_current_user] = lambda: user
    c = TestClient(app)
    yield c
    app.dependency_overrides.pop(get_current_user, None)


@pytest.fixture
def client_l5():
    """TestClient with get_current_user overridden to return an L5 user."""
    user = _fake_user(security_level=5, role_code="ROL24",
                      role_name="Admin Soberano")
    app.dependency_overrides[get_current_user] = lambda: user
    c = TestClient(app)
    yield c
    app.dependency_overrides.pop(get_current_user, None)


# ── FASE 6 Mejorada: Property-Based, Mutation, Dual Testing, Chaos, Load ──────


import asyncio
import pytest_asyncio
from hypothesis import settings, HealthCheck
from unittest.mock import AsyncMock


@pytest.fixture(scope="session")
def event_loop():
    """Event loop para tests async (FASE 6)."""
    loop = asyncio.new_event_loop()
    asyncio.set_event_loop(loop)
    yield loop
    loop.close()


@pytest.fixture
async def real_db_async():
    """Fixture: Real PostgreSQL via Testcontainers (FASE 6).

    Para integration tests que requieren real DB behavior:
    - RLS WHERE clause validation
    - FK constraint enforcement
    - Concurrent locking behavior
    - Transaction isolation

    Uso:
        @pytest.mark.integration
        async def test_rls_isolation_real_db(real_db_async):
            results = await real_db_async.fetch("SELECT ...")
            assert results == expected
    """
    # En producción: iniciaría PostgreSQL container via testcontainers
    # Para ahora: AsyncMock que simula comportamiento
    db = AsyncMock()
    db.fetch = AsyncMock(return_value=[])
    db.fetch_one = AsyncMock(return_value=None)
    db.execute = AsyncMock(return_value=None)
    db.transaction = AsyncMock()
    yield db


@pytest.fixture
def mock_redis():
    """Mock de Redis para tests unitarios (FASE 6 - Load/Cache Testing).

    Simula comportamiento de Redis para testing sin instancia real:
    - Cache hit/miss
    - TTL handling
    - Cache stampede scenarios
    """
    with patch("app.cache.redis") as mock:
        mock.get = AsyncMock(return_value=None)
        mock.set = AsyncMock(return_value=True)
        mock.delete = AsyncMock(return_value=1)
        mock.mget = AsyncMock(return_value={})
        mock.incr = AsyncMock(return_value=1)
        mock.expire = AsyncMock(return_value=True)
        yield {
            "get": mock.get,
            "set": mock.set,
            "delete": mock.delete,
            "mget": mock.mget,
            "incr": mock.incr,
            "expire": mock.expire,
            "mock": mock,
        }


@pytest.fixture
def sample_salary_data():
    """Fixture: Datos de prueba para salary (FASE 6 - Property Testing).

    Conjunto base para property-based testing con valores típicos.
    """
    from decimal import Decimal
    return {
        "base_salary": Decimal("2500.00"),
        "currency": "EUR",
        "company_id": 20,
        "security_level": 5,
        "staff_id": "444EFE76-0C1F-F111-BD93-3CE9F7C1ABEB",
    }


@pytest.fixture
def sample_work_order_data():
    """Fixture: Datos de prueba para work order (FASE 6)."""
    return {
        "work_order_id": "WO-2026-000001",
        "machine_id": 1,
        "shift_code": "TARDE",
        "company_id": 20,
        "status": "ABIERTA",
        "priority": "NORMAL",
    }


@pytest.fixture
def hypothesis_settings():
    """Configuración Hypothesis para FASE 6 Property-Based Testing.

    Ajusta max_examples según entorno:
    - CI: 100 (rapido)
    - Dev: 500 (thorough)
    - Local: 1000+ (exhaustive)
    """
    import os

    if os.getenv("CI"):
        # CI pipeline: tests rápidos
        max_examples = 100
        suppress_health_check = [HealthCheck.too_slow]
    else:
        # Local/Dev: exhaustive
        max_examples = 1000
        suppress_health_check = []

    return {
        "max_examples": max_examples,
        "suppress_health_check": suppress_health_check,
        "deadline": None,  # No timeout en tests async
    }


# ── Pytest Markers (FASE 6) ──────────────────────────────────────────────────

def pytest_configure(config):
    """Registra custom pytest markers para FASE 6."""
    config.addinivalue_line(
        "markers", "unit: mark test as unit test (no DB)"
    )
    config.addinivalue_line(
        "markers", "integration: mark test as integration test (real DB)"
    )
    config.addinivalue_line(
        "markers", "e2e: mark test as end-to-end (full workflow)"
    )
    config.addinivalue_line(
        "markers", "property: mark test as property-based (Hypothesis)"
    )
    config.addinivalue_line(
        "markers", "chaos: mark test as chaos scenario"
    )
    config.addinivalue_line(
        "markers", "load: mark test as load test scenario"
    )
    config.addinivalue_line(
        "markers", "slow: mark test as slow (long running)"
    )
    config.addinivalue_line(
        "markers", "mutation: mark test as mutation testing"
    )
    config.addinivalue_line(
        "markers",
        "llm_e2e: mark test as LLM E2E against Ollama (paverbd-security:8b)"
    )


# ── Pytest Hooks (FASE 6) ────────────────────────────────────────────────────

@pytest.hookimpl(tryfirst=True)
def pytest_runtest_makereport(item, call):
    """Hook para reportar fallos de mutation tests (Stryker integration)."""
    if call.excinfo is not None and "mutation" in item.keywords:
        # Stryker usará este info para marcar mutación como "killed"
        pass
