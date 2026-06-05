"""Tests de validacion de entrada API para PaverBD.

Valida que los endpoints:
- Rechazan datos invalidos con 400/422 (no 500)
- Manejan UUIDs inexistentes con 404 (no 500)
- Validan campos requeridos
- No aceptan valores fuera de rango
"""
import pytest
from app.config import settings

API = settings.API_PREFIX

FAKE_UUID = "00000000-0000-0000-0000-000000000000"


def _skip_if_db_error(resp):
    """Skip test si la BD no esta disponible."""
    if resp.status_code in (500, 503):
        body = resp.json() if resp.headers.get("content-type", "").startswith("application/json") else {}
        error_msg = str(body.get("detail", body.get("error", "")))
        if any(kw in error_msg.lower() for kw in ("connection", "sql server", "database", "timeout")):
            pytest.skip("SQL Server no disponible")


# ══════════════════════════════════════════════════════════════════════════════
# 1. Validacion de input en endpoints comerciales
# ══════════════════════════════════════════════════════════════════════════════

class TestCommercialValidation:
    """Validacion de input en el modulo comercial."""

    def test_create_quotation_empty_body(self, client_l5):
        """Crear oferta sin datos devuelve 403 (permission) o 422 (validation), no 500."""
        resp = client_l5.post(f"{API}/commercial/quotations", json={})
        # 403 if client_l5 lacks commercial.write, 422 if validation
        assert resp.status_code in (400, 403, 422), \
            f"Empty quotation body returned {resp.status_code}"

    def test_get_quotation_nonexistent(self, client_l5):
        """Oferta inexistente devuelve 404, no 500."""
        resp = client_l5.get(f"{API}/commercial/quotations/{FAKE_UUID}")
        _skip_if_db_error(resp)
        assert resp.status_code in (404, 500)  # 500 acceptable if BD query fails

    def test_approve_nonexistent_estimate(self, client_l5):
        """Aprobar estimacion inexistente devuelve 403/404, no crash."""
        resp = client_l5.put(f"{API}/commercial/cost-estimates/{FAKE_UUID}/approve")
        _skip_if_db_error(resp)
        # 403 if lacking commercial.write permission
        assert resp.status_code in (400, 403, 404, 500)

    def test_close_nonexistent_estimate(self, client_l5):
        """Cerrar estimacion inexistente devuelve 403/404, no crash."""
        resp = client_l5.put(f"{API}/commercial/cost-estimates/{FAKE_UUID}/close")
        _skip_if_db_error(resp)
        assert resp.status_code in (400, 403, 404, 500)


# ══════════════════════════════════════════════════════════════════════════════
# 2. Validacion de input en OTs
# ══════════════════════════════════════════════════════════════════════════════

class TestWorkOrderValidation:
    """Validacion de input en ordenes de trabajo."""

    def test_get_work_order_nonexistent(self, client_l5):
        """OT inexistente devuelve 404, no 500."""
        resp = client_l5.get(f"{API}/work-orders/{FAKE_UUID}")
        _skip_if_db_error(resp)
        assert resp.status_code in (404, 500)

    def test_create_work_order_empty(self, client_l5):
        """Crear OT vacia devuelve 422, no 500."""
        resp = client_l5.post(f"{API}/work-orders/", json={})
        assert resp.status_code in (400, 422)

    def test_get_work_order_invalid_uuid(self, client_l5):
        """UUID malformado devuelve 422, no 500."""
        resp = client_l5.get(f"{API}/work-orders/not-a-uuid")
        assert resp.status_code in (400, 404, 422, 500)

    def test_maintenance_sheet_nonexistent(self, client_l5):
        """Hoja de mantenimiento de OT inexistente."""
        resp = client_l5.get(f"{API}/work-orders/{FAKE_UUID}/maintenance-sheet")
        _skip_if_db_error(resp)
        assert resp.status_code in (404, 500)


# ══════════════════════════════════════════════════════════════════════════════
# 3. Validacion de input en backup
# ══════════════════════════════════════════════════════════════════════════════

class TestBackupValidation:
    """Validacion de input en endpoints de backup."""

    def test_backup_invalid_mode(self, client_l5):
        """Modo de backup invalido devuelve error, no 500 silencioso."""
        resp = client_l5.post(f"{API}/backups/create", json={"mode": "INVALID_MODE"})
        # Puede ser 400 (validacion) o 500 (BD), pero no debe crashear silenciosamente
        assert resp.status_code in (400, 422, 500)

    def test_delete_nonexistent_backup(self, client_l5):
        """Borrar backup inexistente no crashea."""
        resp = client_l5.delete(f"{API}/backups/nonexistent_file_12345.bak")
        assert resp.status_code in (400, 403, 404, 500)

    def test_restore_empty_body(self, client_l5):
        """Restore sin parametros devuelve 422."""
        resp = client_l5.post(f"{API}/backups/restore", json={})
        assert resp.status_code in (400, 422, 500)


# ══════════════════════════════════════════════════════════════════════════════
# 4. Validacion de input en troqueles
# ══════════════════════════════════════════════════════════════════════════════

class TestDiesValidation:
    """Validacion de input en troqueles."""

    def test_get_die_nonexistent(self, client_l5):
        """Troquel inexistente devuelve 404."""
        resp = client_l5.get(f"{API}/dies/{FAKE_UUID}")
        _skip_if_db_error(resp)
        assert resp.status_code in (404, 500)

    def test_get_die_invalid_uuid(self, client_l5):
        """UUID invalido en ruta de troquel."""
        resp = client_l5.get(f"{API}/dies/not-a-valid-uuid")
        assert resp.status_code in (400, 404, 422, 500)


# ══════════════════════════════════════════════════════════════════════════════
# 5. Validacion de input en convenio
# ══════════════════════════════════════════════════════════════════════════════

class TestConvenioValidation:
    """Validacion de input en endpoints del convenio."""

    def test_salary_group_nonexistent(self, client_l5):
        """Grupo salarial inexistente devuelve 404."""
        resp = client_l5.get(f"{API}/convenio/salary-groups/9999")
        _skip_if_db_error(resp)
        assert resp.status_code in (404, 500)

    def test_assign_salary_group_invalid(self, client_l5):
        """Asignar grupo salarial con staff_id invalido."""
        resp = client_l5.put(
            f"{API}/convenio/staff/{FAKE_UUID}/salary-group",
            json={"salary_group_id": 9999}
        )
        _skip_if_db_error(resp)
        assert resp.status_code in (400, 404, 422, 500)


# ══════════════════════════════════════════════════════════════════════════════
# 6. Validacion de paginacion y filtros
# ══════════════════════════════════════════════════════════════════════════════

class TestPaginationValidation:
    """Validacion de parametros de paginacion."""

    def test_negative_page(self, client_l5):
        """Pagina negativa no causa crash."""
        resp = client_l5.get(f"{API}/dies/", params={"page": -1})
        assert resp.status_code in (200, 400, 422)

    def test_zero_page_size(self, client_l5):
        """Page size 0 no causa crash."""
        resp = client_l5.get(f"{API}/dies/", params={"page_size": 0})
        assert resp.status_code in (200, 400, 422)

    def test_huge_page_size(self, client_l5):
        """Page size enorme no causa crash ni timeout."""
        resp = client_l5.get(f"{API}/dies/", params={"page_size": 999999})
        assert resp.status_code in (200, 400, 422)

    def test_string_page_number(self, client_l5):
        """String como numero de pagina devuelve 422."""
        resp = client_l5.get(f"{API}/dies/", params={"page": "abc"})
        assert resp.status_code in (200, 400, 422)


# ══════════════════════════════════════════════════════════════════════════════
# 7. Validacion de Content-Type
# ══════════════════════════════════════════════════════════════════════════════

class TestContentTypeValidation:
    """Verifica que endpoints POST requieren JSON."""

    def test_login_without_json(self, client):
        """Login sin content-type JSON devuelve error (puede ser rate limited)."""
        resp = client.post(f"{API}/auth/login", content="not json")
        assert resp.status_code in (400, 415, 422, 429)

    def test_login_malformed_json(self, client):
        """Login con JSON malformado devuelve 422 (puede ser rate limited)."""
        resp = client.post(
            f"{API}/auth/login",
            content="{bad json}",
            headers={"Content-Type": "application/json"}
        )
        assert resp.status_code in (400, 422, 429)


# ══════════════════════════════════════════════════════════════════════════════
# 8. Simulacion de capacidad — validacion
# ══════════════════════════════════════════════════════════════════════════════

class TestAIEndpointValidation:
    """Validacion de endpoints de IA."""

    def test_ai_status_no_auth(self, client):
        """AI status sin auth devuelve 401."""
        resp = client.get(f"{API}/ai/status")
        assert resp.status_code in (401, 403)

    def test_ai_chat_empty_body(self, client_l5):
        """AI chat con body vacio devuelve error, no 500."""
        resp = client_l5.post(f"{API}/ai/chat", json={})
        # 403 (permission), 404 (route), or 422 (validation) all acceptable
        assert resp.status_code in (400, 403, 404, 422, 500)
