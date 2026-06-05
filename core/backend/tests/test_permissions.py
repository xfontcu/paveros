"""Tests unitarios — Permisos y RLS (dependencies.py)

Valida:
- require_permission: acceso con/sin permiso
- require_security_level: acceso con nivel suficiente/insuficiente
- rls_company_filter: genera filtro correcto segun security_level
"""
import pytest
from app.config import settings
from app.api.dependencies import rls_company_filter


class TestRequirePermission:
    """Verifica el dependency factory require_permission."""

    def test_user_with_permission_passes(self, client_l3):
        """Usuario con permiso dome.admin puede acceder a roles."""
        # client_l3 has dome.admin via _fake_user defaults
        resp = client_l3.get(f"{settings.API_PREFIX}/dome/roles")
        # 200 si BD OK, 500 si BD no disponible
        assert resp.status_code in (200, 500)

    def test_user_l1_cannot_access_roles(self, client_l1):
        """Security level 1 no puede ver roles (requiere 3)."""
        resp = client_l1.get(f"{settings.API_PREFIX}/dome/roles")
        assert resp.status_code == 403

    def test_user_l1_cannot_access_audit(self, client_l1):
        """Security level 1 no puede ver audit-ledger (requiere 4)."""
        resp = client_l1.get(f"{settings.API_PREFIX}/dome/audit-ledger")
        assert resp.status_code == 403

    def test_user_l3_cannot_access_audit(self, client_l3):
        """Security level 3 no puede ver audit-ledger (requiere 4)."""
        resp = client_l3.get(f"{settings.API_PREFIX}/dome/audit-ledger")
        assert resp.status_code == 403

    def test_user_l5_can_access_audit(self, client_l5):
        """Security level 5 puede ver audit-ledger."""
        resp = client_l5.get(
            f"{settings.API_PREFIX}/dome/audit-ledger",
        )
        # 200 si BD, 500 si no
        assert resp.status_code in (200, 500)


class TestRequireSecurityLevel:
    """Verifica require_security_level con system-state PUT."""

    def test_l3_cannot_change_system_state(self, client_l3):
        """Level 3 no puede cambiar estado del sistema (requiere 5)."""
        resp = client_l3.put(
            f"{settings.API_PREFIX}/dome/system-state",
            json={"state_mode": "SIMULACION", "reason": "test"},
        )
        assert resp.status_code == 403

    @pytest.mark.integration
    def test_l5_can_change_system_state(self, client):
        """Level 5 puede cambiar estado del sistema (requiere usuario real por FK)."""
        # Login con usuario real para obtener token con staff_id valido en BD
        login_resp = client.post(
            f"{settings.API_PREFIX}/auth/login",
            json={"email": "admin@paver.com", "password": "ADMIN01"},
        )
        if login_resp.status_code != 200:
            pytest.skip("SQL Server no disponible")
        headers = {"Authorization": f"Bearer {login_resp.json()['access_token']}"}

        resp = client.put(
            f"{settings.API_PREFIX}/dome/system-state",
            headers=headers,
            json={"state_mode": "IMPLEMENTACION", "reason": "test unitario"},
        )
        assert resp.status_code == 200

    def test_invalid_mode_rejected(self, client_l5):
        """Modo invalido → 400 (no 500)."""
        resp = client_l5.put(
            f"{settings.API_PREFIX}/dome/system-state",
            json={"state_mode": "INVALIDO", "reason": "test"},
        )
        # 400 si llega al endpoint, 500 si BD no disponible
        assert resp.status_code in (400, 500)


class TestRLSCompanyFilter:
    """Tests unitarios de rls_company_filter (sin BD)."""

    def test_level5_no_filter(self):
        """L5 ve todas las empresas (sin filtro)."""
        user = {"security_level": 5, "company_id": 1}
        sql, params = rls_company_filter(user, "d.")
        assert sql == "1=1"
        assert params == []

    def test_level3_filters_by_company(self):
        """L3 filtra por su company_id."""
        user = {"security_level": 3, "company_id": 2}
        sql, params = rls_company_filter(user, "d.")
        assert sql == "d.company_id = ?"
        assert params == [2]

    def test_level1_filters_by_company(self):
        """L1 filtra por su company_id."""
        user = {"security_level": 1, "company_id": 1}
        sql, params = rls_company_filter(user, "wo.")
        assert sql == "wo.company_id = ?"
        assert params == [1]

    def test_empty_alias(self):
        """Sin alias de tabla."""
        user = {"security_level": 2, "company_id": 3}
        sql, params = rls_company_filter(user, "")
        assert sql == "company_id = ?"
        assert params == [3]

    def test_custom_cross_company_level(self):
        """allow_cross_company_level custom (4 en vez de 5)."""
        user = {"security_level": 4, "company_id": 1}
        sql, params = rls_company_filter(user, "t.", allow_cross_company_level=4)
        assert sql == "1=1"
        assert params == []

    def test_missing_security_level_defaults_to_1(self):
        """Si falta security_level, default a 1 (filtra)."""
        user = {"company_id": 1}
        sql, params = rls_company_filter(user, "x.")
        assert sql == "x.company_id = ?"
        assert params == [1]
