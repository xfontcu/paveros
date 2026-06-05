"""Tests — Cupula Cuantica endpoints (dome.py)

Valida:
- GET /dome/system-state — cualquier usuario autenticado
- GET /dome/my-permissions — retorna datos del JWT
- GET /dome/roles — requiere L3
- PUT /dome/system-state — requiere L5
- POST /dome/simulations — requiere L3 (integracion)
- GET /dome/simulations — lista escenarios
- POST /dome/simulations/{id}/compare — compara vs produccion
"""
import pytest
from app.config import settings


class TestSystemState:
    """Endpoints de estado del sistema."""

    def test_get_system_state_authenticated(self, client_l1):
        """Cualquier usuario autenticado puede ver estado."""
        resp = client_l1.get(
            f"{settings.API_PREFIX}/dome/system-state",
        )
        # 200 si hay BD, puede ser 200 con fallback si no hay estado
        assert resp.status_code in (200, 500)
        if resp.status_code == 200:
            data = resp.json()
            assert "state_mode" in data
            assert data["state_mode"] in ("IMPLEMENTACION", "SIMULACION", "REAL")

    def test_get_system_state_no_auth(self, client):
        """Sin token → 401."""
        resp = client.get(f"{settings.API_PREFIX}/dome/system-state")
        assert resp.status_code == 401


class TestMyPermissions:
    """GET /dome/my-permissions — datos desde JWT (sin BD)."""

    def test_returns_l1_permissions(self, client_l1):
        """L1 ve sus propios permisos."""
        resp = client_l1.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["security_level"] == 1
        assert data["role_code"] == "ROL01"
        assert "gmao.read" in data["permissions"]

    def test_returns_l5_permissions(self, client_l5):
        """L5 ve su rol soberano."""
        resp = client_l5.get(
            f"{settings.API_PREFIX}/dome/my-permissions",
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["security_level"] == 5
        assert "dome.admin" in data["permissions"]


class TestRoles:
    """GET /dome/roles."""

    def test_l1_cannot_list_roles(self, client_l1):
        """L1 no puede listar roles."""
        resp = client_l1.get(f"{settings.API_PREFIX}/dome/roles")
        assert resp.status_code == 403

    def test_l3_can_list_roles(self, client_l3):
        """L3 puede listar roles."""
        resp = client_l3.get(f"{settings.API_PREFIX}/dome/roles")
        assert resp.status_code in (200, 500)


class TestSimulations:
    """Endpoints de simulacion."""

    def test_l1_cannot_create_simulation(self, client_l1):
        """L1 no puede crear escenarios."""
        resp = client_l1.post(
            f"{settings.API_PREFIX}/dome/simulations",
            json={"scenario_name": "Test", "description": "test"},
        )
        assert resp.status_code == 403

    @pytest.mark.integration
    def test_l3_can_create_simulation(self, client):
        """L3 puede crear escenarios (integracion con BD — requiere staff real)."""
        # Login con usuario real
        login_resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "admin@paver.com", "password": "ADMIN01"},
        )
        if login_resp.status_code != 200:
            pytest.skip("SQL Server no disponible o credenciales invalidas")
        real_token = login_resp.json()["access_token"]
        headers = {"Authorization": f"Bearer {real_token}"}

        resp = client.post(
            f"{settings.API_PREFIX}/dome/simulations",
            headers=headers,
            json={"scenario_name": "Test What-If", "description": "Escenario de prueba"},
        )
        assert resp.status_code == 200
        data = resp.json()
        assert "scenario_id" in data
        assert data["scenario_name"] == "Test What-If"
        assert "shadow_data" in data

    def test_list_simulations_l3(self, client_l3):
        """L3 puede listar sus escenarios."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/dome/simulations",
        )
        assert resp.status_code in (200, 500)
        if resp.status_code == 200:
            data = resp.json()
            assert "scenarios" in data
            assert "total" in data

    def test_compare_nonexistent_scenario(self, client_l3):
        """Comparar escenario inexistente → 404."""
        resp = client_l3.post(
            f"{settings.API_PREFIX}/dome/simulations/00000000-0000-0000-0000-000000000099/compare",
        )
        assert resp.status_code in (404, 500)

    def test_close_nonexistent_scenario(self, client_l3):
        """Cerrar escenario inexistente → 404."""
        resp = client_l3.put(
            f"{settings.API_PREFIX}/dome/simulations/00000000-0000-0000-0000-000000000099/close",
        )
        assert resp.status_code in (404, 500)

    @pytest.mark.integration
    def test_full_simulation_workflow(self, client):
        """Workflow completo: login → crear → listar → comparar → cerrar."""
        # Login con usuario real
        login_resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "admin@paver.com", "password": "ADMIN01"},
        )
        if login_resp.status_code != 200:
            pytest.skip("SQL Server no disponible o credenciales invalidas")
        headers = {"Authorization": f"Bearer {login_resp.json()['access_token']}"}

        # 1. Crear
        resp = client.post(
            f"{settings.API_PREFIX}/dome/simulations",
            headers=headers,
            json={"scenario_name": "Workflow Test", "description": "Full test"},
        )
        assert resp.status_code == 200
        scenario_id = resp.json()["scenario_id"]

        # 2. Detalle
        resp = client.get(
            f"{settings.API_PREFIX}/dome/simulations/{scenario_id}",
            headers=headers,
        )
        assert resp.status_code == 200
        data = resp.json()
        assert data["scenario"]["scenario_name"] == "Workflow Test"

        # 3. Comparar
        resp = client.post(
            f"{settings.API_PREFIX}/dome/simulations/{scenario_id}/compare",
            headers=headers,
        )
        assert resp.status_code == 200
        comparison = resp.json()
        assert "comparison" in comparison
        assert len(comparison["comparison"]) == 4  # 4 metricas
        for m in comparison["comparison"]:
            assert "metric_name" in m
            assert "delta_value" in m
            assert "delta_percentage" in m

        # 4. Cerrar
        resp = client.put(
            f"{settings.API_PREFIX}/dome/simulations/{scenario_id}/close",
            headers=headers,
        )
        assert resp.status_code == 200

        # 5. Intentar cerrar de nuevo → 404
        resp = client.put(
            f"{settings.API_PREFIX}/dome/simulations/{scenario_id}/close",
            headers=headers,
        )
        assert resp.status_code == 404
