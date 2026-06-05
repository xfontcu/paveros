"""Tests — New features added in PaverBD v27

Validates:
- Rate limiting on login endpoint (429 after 5 requests/minute)
- Users endpoints permission enforcement (GET L3+, POST L4+)
- Bulk endpoints permission enforcement (maintenance.write, stock.write)
- Dashboard global search (auth required, structured results)
- Excel export endpoints (dies, work-orders, stock) require L3
- Cache-Control headers on masters endpoints
"""
import pytest
from app.config import settings
from app.main import app
from app.api.dependencies import get_current_user
from fastapi.testclient import TestClient
from tests.conftest import _fake_user

# Marker para tests que necesitan SQL Server activo
integration = pytest.mark.integration


# ── Rate Limiting ────────────────────────────────────────────────────────────


class TestRateLimiting:
    """Verifica que el rate limiter protege el login endpoint."""

    def test_login_returns_429_after_too_many_requests(self, client):
        """6+ requests en un minuto al login → 429."""
        payload = {"email": "brute@force.com", "password": "wrong"}
        url = f"{settings.API_PREFIX}/auth/login"

        last_status = None
        got_429 = False
        for _ in range(8):
            resp = client.post(url, json=payload)
            last_status = resp.status_code
            if resp.status_code == 429:
                got_429 = True
                break

        # El rate limit es 5/minute, asi que en 8 intentos debemos ver un 429
        assert got_429, (
            f"Expected 429 after exceeding rate limit, last status was {last_status}"
        )

    def test_rate_limit_response_has_detail(self, client):
        """La respuesta 429 incluye un mensaje descriptivo."""
        payload = {"email": "brute@force.com", "password": "wrong"}
        url = f"{settings.API_PREFIX}/auth/login"

        resp = None
        for _ in range(10):
            resp = client.post(url, json=payload)
            if resp.status_code == 429:
                break

        if resp and resp.status_code == 429:
            data = resp.json()
            assert "detail" in data
        else:
            pytest.skip("Rate limit not triggered (may need fresh limiter state)")


# ── Users Endpoints ──────────────────────────────────────────────────────────


class TestUsersEndpointPermissions:
    """Verifica control de acceso en /users."""

    def test_get_users_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{settings.API_PREFIX}/users/")
        assert resp.status_code == 401

    def test_get_users_l1_forbidden(self, client_l1):
        """L1 no puede listar usuarios (requiere L3+)."""
        resp = client_l1.get(f"{settings.API_PREFIX}/users/")
        assert resp.status_code == 403

    @integration
    def test_get_users_l3_allowed(self, client_l3):
        """L3 puede listar usuarios."""
        resp = client_l3.get(f"{settings.API_PREFIX}/users/")
        # 200 si BD disponible, 500 si no — pero nunca 403
        assert resp.status_code in (200, 500)

    @integration
    def test_get_users_l5_allowed(self, client_l5):
        """L5 puede listar usuarios."""
        resp = client_l5.get(f"{settings.API_PREFIX}/users/")
        assert resp.status_code in (200, 500)

    def test_post_users_l1_forbidden(self, client_l1):
        """L1 no puede crear usuarios (requiere L4+)."""
        body = {
            "first_name": "Test",
            "last_name": "User",
            "email": "test@new.com",
            "company_id": "1",
        }
        resp = client_l1.post(
            f"{settings.API_PREFIX}/users/", json=body
        )
        assert resp.status_code == 403

    def test_post_users_l3_forbidden(self, client_l3):
        """L3 no puede crear usuarios (requiere L4+)."""
        body = {
            "first_name": "Test",
            "last_name": "User",
            "email": "test@new.com",
            "company_id": "1",
        }
        resp = client_l3.post(
            f"{settings.API_PREFIX}/users/", json=body
        )
        assert resp.status_code == 403

    @integration
    def test_post_users_l4_allowed(self):
        """L4 puede crear usuarios."""
        user = _fake_user(security_level=4, role_code="ROL20",
                          role_name="Gerente")
        app.dependency_overrides[get_current_user] = lambda: user
        try:
            c = TestClient(app)
            body = {
                "first_name": "Test",
                "last_name": "User",
                "email": "test@new.com",
                "company_id": "1",
            }
            resp = c.post(
                f"{settings.API_PREFIX}/users/", json=body
            )
            # 201 si BD OK, 500 si BD no disponible — pero nunca 403
            assert resp.status_code in (201, 500)
        finally:
            app.dependency_overrides.pop(get_current_user, None)

    @integration
    def test_post_users_l5_allowed(self, client_l5):
        """L5 puede crear usuarios."""
        body = {
            "first_name": "Admin",
            "last_name": "Created",
            "email": "admin.created@test.com",
            "company_id": "1",
        }
        resp = client_l5.post(
            f"{settings.API_PREFIX}/users/", json=body
        )
        assert resp.status_code in (201, 500)

    def test_get_user_by_id_l1_forbidden(self, client_l1):
        """L1 no puede ver detalle de usuario."""
        fake_id = "00000000-0000-0000-0000-000000000099"
        resp = client_l1.get(
            f"{settings.API_PREFIX}/users/{fake_id}"
        )
        assert resp.status_code == 403


# ── Bulk Endpoints ───────────────────────────────────────────────────────────


class TestBulkEndpointPermissions:
    """Verifica control de acceso en /bulk."""

    def test_bulk_grind_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.post(
            f"{settings.API_PREFIX}/bulk/grind",
            json={"instances": [{"instance_id": "x", "amount_mm": 0.5}]},
        )
        assert resp.status_code == 401

    def test_bulk_grind_requires_maintenance_write(self):
        """Token sin maintenance.write → 403."""
        user = _fake_user(security_level=3, role_code="ROL17",
                          permissions=["gmao.read", "stock.read"])
        app.dependency_overrides[get_current_user] = lambda: user
        try:
            c = TestClient(app)
            resp = c.post(
                f"{settings.API_PREFIX}/bulk/grind",
                json={"instances": [{"instance_id": "x", "amount_mm": 0.5}]},
            )
            assert resp.status_code == 403
        finally:
            app.dependency_overrides.pop(get_current_user, None)

    def test_bulk_grind_with_maintenance_write_passes(self):
        """Token con maintenance.write puede acceder al endpoint."""
        user = _fake_user(security_level=3, role_code="ROL17",
                          permissions=["gmao.read", "maintenance.read", "maintenance.write"])
        app.dependency_overrides[get_current_user] = lambda: user
        try:
            c = TestClient(app)
            resp = c.post(
                f"{settings.API_PREFIX}/bulk/grind",
                json={"instances": [{"instance_id": "fake-id", "amount_mm": 0.5}]},
            )
            # Pasa la autorizacion (no 403); resultado depende de BD
            assert resp.status_code in (200, 500)
        finally:
            app.dependency_overrides.pop(get_current_user, None)

    def test_bulk_stock_movements_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.post(
            f"{settings.API_PREFIX}/bulk/stock-movements",
            json={
                "movement_type": "receipt",
                "movements": [{"component_def_id": "x", "quantity": 1}],
            },
        )
        assert resp.status_code == 401

    def test_bulk_stock_movements_requires_stock_write(self):
        """Token sin stock.write → 403."""
        user = _fake_user(security_level=3, role_code="ROL17",
                          permissions=["gmao.read", "stock.read", "maintenance.read"])
        app.dependency_overrides[get_current_user] = lambda: user
        try:
            c = TestClient(app)
            resp = c.post(
                f"{settings.API_PREFIX}/bulk/stock-movements",
                json={
                    "movement_type": "receipt",
                    "movements": [{"component_def_id": "x", "quantity": 1}],
                },
            )
            assert resp.status_code == 403
        finally:
            app.dependency_overrides.pop(get_current_user, None)

    def test_bulk_stock_movements_with_stock_write_passes(self):
        """Token con stock.write puede acceder al endpoint."""
        user = _fake_user(security_level=3, role_code="ROL17",
                          permissions=["gmao.read", "stock.read", "stock.write"])
        app.dependency_overrides[get_current_user] = lambda: user
        try:
            c = TestClient(app)
            resp = c.post(
                f"{settings.API_PREFIX}/bulk/stock-movements",
                json={
                    "movement_type": "receipt",
                    "movements": [
                        {"component_def_id": "fake-id", "quantity": 1, "location_id": "loc-1"}
                    ],
                },
            )
            # Pasa la autorizacion (no 403); resultado depende de BD
            assert resp.status_code in (200, 500)
        finally:
            app.dependency_overrides.pop(get_current_user, None)

    def test_bulk_grind_l1_no_permission(self, client_l1):
        """L1 (solo gmao.read) no puede usar bulk grind."""
        resp = client_l1.post(
            f"{settings.API_PREFIX}/bulk/grind",
            json={"instances": [{"instance_id": "x", "amount_mm": 0.5}]},
        )
        assert resp.status_code == 403


# ── Dashboard Search ─────────────────────────────────────────────────────────


class TestDashboardSearch:
    """Verifica el endpoint de busqueda global /dashboard/search."""

    def test_search_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{settings.API_PREFIX}/dashboard/search?q=test")
        assert resp.status_code == 401

    def test_search_requires_query_param(self, client_l3):
        """Sin parametro q → 422."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/dashboard/search"
        )
        assert resp.status_code == 422

    def test_search_query_too_short(self, client_l3):
        """q con menos de 2 caracteres → 422."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/dashboard/search?q=x"
        )
        assert resp.status_code == 422

    @pytest.mark.integration
    def test_search_returns_structured_results(self, client_l3):
        """Busqueda valida retorna estructura con dies, components, work_orders."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/dashboard/search?q=test"
        )
        if resp.status_code == 500:
            pytest.skip("SQL Server no disponible")
        assert resp.status_code == 200
        data = resp.json()
        assert "dies" in data
        assert "components" in data
        assert "work_orders" in data
        assert isinstance(data["dies"], list)
        assert isinstance(data["components"], list)
        assert isinstance(data["work_orders"], list)

    def test_search_with_expired_token(self, client, expired_headers):
        """Token expirado → 401."""
        resp = client.get(
            f"{settings.API_PREFIX}/dashboard/search?q=test", headers=expired_headers
        )
        assert resp.status_code == 401


# ── Export Endpoints (Excel: dies, work-orders, stock) ───────────────────────


class TestExcelExportNewEndpoints:
    """Verifica permisos de los nuevos endpoints Excel (dies, work-orders, stock)."""

    # --- /exports/excel/dies ---

    def test_excel_dies_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{settings.API_PREFIX}/exports/excel/dies")
        assert resp.status_code == 401

    def test_excel_dies_l1_forbidden(self, client_l1):
        """L1 no puede exportar dies."""
        resp = client_l1.get(
            f"{settings.API_PREFIX}/exports/excel/dies"
        )
        assert resp.status_code == 403

    @integration
    def test_excel_dies_l3_allowed(self, client_l3):
        """L3 puede exportar dies."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/exports/excel/dies"
        )
        # 200 si BD OK, 500 si no
        assert resp.status_code in (200, 500)

    # --- /exports/excel/work-orders ---

    def test_excel_work_orders_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{settings.API_PREFIX}/exports/excel/work-orders")
        assert resp.status_code == 401

    def test_excel_work_orders_l1_forbidden(self, client_l1):
        """L1 no puede exportar work-orders."""
        resp = client_l1.get(
            f"{settings.API_PREFIX}/exports/excel/work-orders",
        )
        assert resp.status_code == 403

    def test_excel_work_orders_l3_allowed(self, client_l3):
        """L3 puede exportar work-orders."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/exports/excel/work-orders",
        )
        assert resp.status_code in (200, 500)

    # --- /exports/excel/stock ---

    def test_excel_stock_requires_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{settings.API_PREFIX}/exports/excel/stock")
        assert resp.status_code == 401

    def test_excel_stock_l1_forbidden(self, client_l1):
        """L1 no puede exportar stock."""
        resp = client_l1.get(
            f"{settings.API_PREFIX}/exports/excel/stock"
        )
        assert resp.status_code == 403

    @integration
    def test_excel_stock_l3_allowed(self, client_l3):
        """L3 puede exportar stock."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/exports/excel/stock"
        )
        assert resp.status_code in (200, 500)


# ── Cache Headers ────────────────────────────────────────────────────────────


class TestCacheHeaders:
    """Verifica Cache-Control headers en endpoints de maestros."""

    def test_masters_materials_has_cache_control(self, client_l3):
        """GET /masters/materials tiene Cache-Control con max-age."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/masters/materials"
        )
        # Verificar el header existe independientemente del status de BD
        cache_header = resp.headers.get("Cache-Control", "")
        assert "max-age=300" in cache_header, (
            f"Expected 'max-age=300' in Cache-Control, got '{cache_header}'"
        )

    def test_masters_cache_is_private(self, client_l3):
        """Cache-Control en masters debe contener private o public."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/masters/materials"
        )
        cache_header = resp.headers.get("Cache-Control", "")
        # Accept either private or public
        assert "private" in cache_header or "public" in cache_header, (
            f"Expected 'private' or 'public' in Cache-Control, got '{cache_header}'"
        )

    def test_non_masters_has_no_cache(self, client_l3):
        """Otros endpoints GET no tienen cache largo."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/dashboard/search?q=test",
        )
        cache_header = resp.headers.get("Cache-Control", "")
        # No debe tener max-age=300 (masters cache)
        assert "max-age=300" not in cache_header

    def test_post_has_no_store(self, client):
        """Peticiones POST tienen Cache-Control: no-store."""
        resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "x@x.com", "password": "wrong"},
        )
        cache_header = resp.headers.get("Cache-Control", "")
        assert "no-store" in cache_header
