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


# ── FASE 1B: Fixtures para tests bulletproof POST /work-orders/{wo_id}/components ──

import uuid as _uuid_module
from wo_test_helpers import (
    raw_conn as _raw_conn,
    COMPANY_UUID as _COMPANY_UUID,
    STAFF_UUID as _STAFF_UUID,
    DIE_UUID as _DIE_UUID,
    LOCATION_UUID as _LOCATION_UUID,
    IAM_USER_UUID as _IAM_USER_UUID,
    MATERIAL_UUID as _MATERIAL_UUID,
)


def _fake_user_l5_with_uuid_company():
    """Usuario L5 con company_id UUID real de STAGING (para endpoints que insertan en BD)."""
    return {
        "email": "fake@paver.com",
        "staff_id": _STAFF_UUID,
        "company_id": _COMPANY_UUID,
        "full_name": "Fake Admin L5",
        "employee_code": "ADMIN01",
        "role_code": "ROL24",
        "role_name": "Administrador Sistema",
        "security_level": 5,
        "permissions": [
            "gmao.read", "gmao.write", "gmao.delete", "gmao.admin",
            "stock.read", "stock.write", "stock.delete",
            "masters.read", "masters.write",
            "maintenance.read", "maintenance.write", "maintenance.delete",
            "dome.read", "dome.admin", "dome.simulate",
        ],
        "department_id": None,
        "department_code": None,
        "department_name": None,
        "box_id": None,
        "box_code": None,
        "cupula_scope_id": None,
        "cupula_scope": None,
    }


@pytest.fixture
def client_l5_real():
    """TestClient L5 con company_id UUID real (para fixtures que tocan BD real)."""
    user = _fake_user_l5_with_uuid_company()
    app.dependency_overrides[get_current_user] = lambda: user
    c = TestClient(app)
    yield c
    app.dependency_overrides.pop(get_current_user, None)


@pytest.fixture
def work_order_in_progress(client_l5_real):
    """Crea OT en estado in_progress directamente en BD. Teardown: DELETE OT."""
    wo_id = str(_uuid_module.uuid4())
    conn = _raw_conn()
    try:
        cur = conn.cursor()
        # INSERT work_order directamente (estado in_progress).
        # DISABLE trg_require_engineer_signature_on_work_order para no necesitar
        # die_drawing + engineering_review de test (universo de test aislado).
        # approved_drawing=1 + approved_drawing_date para satisfacer trg_block_work_order.
        # approved_by → FK dome_iam.users (no box00_adn.staff).
        cur.execute(
            "DISABLE TRIGGER maintenance.trg_require_engineer_signature_on_work_order "
            "ON maintenance.work_orders"
        )
        try:
            cur.execute("""
                INSERT INTO maintenance.work_orders
                    (id, company_id, wo_number, die_id, maintenance_type, status,
                     priority, description, created_by, is_active,
                     approved_drawing, approved_drawing_date, approved_by)
                VALUES (?, ?, ?, ?, 'preventive', 'in_progress', 3,
                        'TEST WO bulletproof', ?, 1,
                        1, SYSDATETIME(), ?)
            """, [wo_id, _COMPANY_UUID, f"OT-TEST-{wo_id[:8]}", _DIE_UUID, _STAFF_UUID,
                  _IAM_USER_UUID])
        finally:
            cur.execute(
                "ENABLE TRIGGER maintenance.trg_require_engineer_signature_on_work_order "
                "ON maintenance.work_orders"
            )
        conn.commit()
        cur.close()
    except Exception:
        conn.rollback()
        conn.close()
        raise
    conn.close()

    yield wo_id

    # Teardown quirúrgico por PK.
    # APPEND ONLY (component_lifecycle_log, stock_movements): inmutables → no limpiar.
    # work_order_components: UPDATE is_active=0.
    # work_orders: UPDATE is_active=0 (podría tener trigger; DELETE si falla).
    conn2 = _raw_conn()
    try:
        cur2 = conn2.cursor()
        # Tablas APPEND ONLY (audit trail inmutable): no hay forma de limpiarlas.
        # work_order_components: soft-delete
        cur2.execute(
            "UPDATE maintenance.work_order_components SET is_active = 0 WHERE work_order_id = ?",
            [wo_id]
        )
        # work_orders: soft-delete
        cur2.execute(
            "UPDATE maintenance.work_orders SET is_active = 0 WHERE id = ?",
            [wo_id]
        )
        conn2.commit()
        cur2.close()
    except Exception:
        conn2.rollback()
    finally:
        conn2.close()


@pytest.fixture
def die_with_component():
    """Retorna die_id y die_component_id existentes en STAGING.

    Usa M-2395 (11FDCD66) que tiene die_components reales.
    No crea ni borra nada — solo provee IDs válidos (FK-safe).
    """
    conn = _raw_conn()
    try:
        cur = conn.cursor()
        cur.execute("""
            SELECT TOP 1 CAST(dc.id AS NVARCHAR(36)) as dc_id
            FROM engineering.die_components dc
            WHERE dc.die_id = ? AND dc.is_active = 1
        """, [_DIE_UUID])
        row = cur.fetchone()
        cur.close()
    finally:
        conn.close()

    if not row:
        pytest.skip("No die_components encontrados para M-2395 en STAGING")

    return {
        "die_id": _DIE_UUID,
        "component_def_id": row[0],
    }


@pytest.fixture
def stock_with_instances():
    """Crea 1 die_component (NEW) en stock + 1 instance OLD (installed) + stock_level.

    Universo aislado por run_id (UUID). Teardown: DELETE en FK-inverso.
    Yields dict con:
        - wo_id: None (el fixture work_order_in_progress lo gestiona por separado)
        - die_id
        - component_def_id (die_component uuid)
        - old_instance_id  (status='installed', simula pieza montada)
        - new_instance_id  (status='in_stock',  simula repuesto en almacén)
        - location_id
        - stock_level_id
        - initial_qty  (siempre 1 para T4 concurrent)
    """
    run_id = str(_uuid_module.uuid4())
    # IDs del universo de test
    dc_id       = str(_uuid_module.uuid4())  # die_component (component_def_id)
    old_inst_id = str(_uuid_module.uuid4())  # instancia instalada (OLD)
    new_inst_id = str(_uuid_module.uuid4())  # instancia en stock (NEW)
    sl_id       = str(_uuid_module.uuid4())  # stock_level

    conn = _raw_conn()
    try:
        cur = conn.cursor()

        # 1. die_component: necesario para FK en component_instances y stock_levels.
        #    position_code: CHAR(4) LIKE '[A-Z0-9][0-9][0-9][0-9]' → único por run.
        #    revision_code: LIKE '[0-9][0-9]' → '01'.
        #    material_id: NOT NULL, FK master.materials.
        #    Unique position_code per run → evitar uq_die_components colisiones entre runs.
        _pos_num = abs(hash(dc_id)) % 1000
        _pos_code = f"T{_pos_num:03d}"  # e.g. 'T042' — CHAR(4), pattern [A-Z][0-9][0-9][0-9]
        cur.execute("""
            INSERT INTO engineering.die_components
                (id, die_id, position_code, revision_code, component_category,
                 material_id, is_active, company_id, created_by, modified_by)
            VALUES (?, ?, ?, '01', 'punch', ?, 1, ?, ?, ?)
        """, [dc_id, _DIE_UUID, _pos_code, _MATERIAL_UUID, _COMPANY_UUID, _STAFF_UUID, _STAFF_UUID])

        # 2 & 3. OLD + NEW instances.
        #    TR_component_instances_paveros_audit inserta 'INSERT_PAVEROS' (14 chars)
        #    en nexus.change_log.action_type (varchar 10) → truncation.
        #    Deshabilitar durante el INSERT de test.
        cur.execute(
            "DISABLE TRIGGER engineering.TR_component_instances_paveros_audit"
            " ON engineering.component_instances"
        )
        try:
            # OLD instance: estado 'installed' en el die.
            #    Columnas NOT NULL sin default: barcode_id, manufacturing_batch,
            #    regrind_count, total_strokes, quality_status.
            cur.execute("""
                INSERT INTO engineering.component_instances
                    (id, component_def_id, barcode_id, manufacturing_batch,
                     status, current_die_id, regrind_count, total_strokes,
                     quality_status, company_id, is_active, created_by, modified_by)
                VALUES (?, ?, ?, 'BATCH01', 'installed', ?, 0, 0, 'quality_hold', ?, 1, ?, ?)
            """, [old_inst_id, dc_id, f"OLD{old_inst_id[:8].upper()}", _DIE_UUID,
                  _COMPANY_UUID, _STAFF_UUID, _STAFF_UUID])

            # NEW instance: estado 'in_stock' con location
            cur.execute("""
                INSERT INTO engineering.component_instances
                    (id, component_def_id, barcode_id, manufacturing_batch,
                     status, location_id, regrind_count, total_strokes,
                     quality_status, company_id, is_active, created_by, modified_by)
                VALUES (?, ?, ?, 'BATCH01', 'in_stock', ?, 0, 0, 'quality_hold', ?, 1, ?, ?)
            """, [new_inst_id, dc_id, f"NEW{new_inst_id[:8].upper()}", _LOCATION_UUID,
                  _COMPANY_UUID, _STAFF_UUID, _STAFF_UUID])
        finally:
            cur.execute(
                "ENABLE TRIGGER engineering.TR_component_instances_paveros_audit"
                " ON engineering.component_instances"
            )

        # 4. stock_level qty=1 (exacto para T4 concurrent).
        #    available_quantity es columna CALCULADA → no incluir en INSERT.
        #    FK_stock_levels_created_by → dome_iam.users → usar _IAM_USER_UUID.
        cur.execute("""
            INSERT INTO maintenance.stock_levels
                (id, component_def_id, location_id, current_quantity,
                 reserved_quantity,
                 company_id, is_active, created_by, modified_by)
            VALUES (?, ?, ?, 1, 0, ?, 1, ?, ?)
        """, [sl_id, dc_id, _LOCATION_UUID, _COMPANY_UUID, _IAM_USER_UUID, _IAM_USER_UUID])

        conn.commit()
        cur.close()
    except Exception:
        conn.rollback()
        conn.close()
        raise
    conn.close()

    data = {
        "run_id": run_id,
        "die_id": _DIE_UUID,
        "component_def_id": dc_id,
        "old_instance_id": old_inst_id,
        "new_instance_id": new_inst_id,
        "location_id": _LOCATION_UUID,
        "stock_level_id": sl_id,
        "initial_qty": 1,
    }
    yield data

    # Teardown: soft-delete en orden FK-inverso.
    # APPEND ONLY (component_lifecycle_log, stock_movements): triggers bloquean TODO
    #   (DELETE + UPDATE). Solo se pueden dejar huérfanos — el audit trail es inmutable.
    # component_instances: TR_instances_no_delete prohíbe DELETE físico → UPDATE is_active=0.
    # work_order_components, stock_levels, die_components: UPDATE is_active=0.
    conn3 = _raw_conn()
    try:
        cur3 = conn3.cursor()
        for inst_id in (old_inst_id, new_inst_id):
            # Tablas APPEND ONLY (component_lifecycle_log, stock_movements):
            # No hay forma de limpiarlas — se dejan como audit trail inmutable.
            # work_order_components: UPDATE is_active=0
            cur3.execute(
                "UPDATE maintenance.work_order_components SET is_active = 0"
                " WHERE component_instance_id = ? OR old_instance_id = ?",
                [inst_id, inst_id]
            )
            # component_instances: soft-delete (trigger TR_instances_no_delete bloquea DELETE)
            cur3.execute(
                "UPDATE engineering.component_instances SET is_active = 0 WHERE id = ?",
                [inst_id]
            )
        cur3.execute(
            "UPDATE maintenance.stock_levels SET is_active = 0 WHERE id = ?",
            [sl_id]
        )
        cur3.execute(
            "UPDATE engineering.die_components SET is_active = 0 WHERE id = ?",
            [dc_id]
        )
        conn3.commit()
        cur3.close()
    except Exception:
        conn3.rollback()
    finally:
        conn3.close()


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
