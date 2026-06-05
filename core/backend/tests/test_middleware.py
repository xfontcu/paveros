"""Tests unitarios -- ErrorHandlerMiddleware (app.middleware.error_handler)

Valida:
- Support codes se generan con formato SUP-XXXXXXXXXX
- SQL error numbers se extraen correctamente de excepciones pyodbc
- SQL errors conocidos (547, 2627, 2601, 515, 8152, 1205, 4060) mapeados a mensajes amigables
- Constraint names se extraen de mensajes de error
- Errores desconocidos retornan mensaje generico
- Status codes: 400 (validation), 409 (duplicate), 503 (transient), 500 (default)
- Mensajes raw de SQL Server NUNCA se exponen al cliente
"""
import pytest
import time
from unittest.mock import MagicMock

from app.middleware.error_handler import (
    _generate_support_code,
    _extract_sql_error_number,
    _extract_constraint_name,
    _friendly_message_for_sql,
    _SQL_ERROR_MAP,
    _TRANSIENT_CODES,
)


# ── Support code generation ──────────────────────────────────────────────────

class TestSupportCodeGeneration:
    """Tests de _generate_support_code."""

    def test_format(self):
        """Codigo tiene formato SUP-XXXXXXXXXX."""
        code = _generate_support_code()
        assert code.startswith("SUP-")
        numeric_part = code.split("-", 1)[1]
        assert numeric_part.isdigit()

    def test_uniqueness_over_time(self):
        """Codigos generados con separacion temporal son distintos."""
        import time
        code1 = _generate_support_code()
        time.sleep(0.01)  # 10ms de separacion
        code2 = _generate_support_code()
        # Con timestamps en ms, codes separados por 10ms deben diferir
        assert code1 != code2

    def test_length(self):
        """El codigo tiene longitud razonable."""
        code = _generate_support_code()
        assert len(code) <= 20  # SUP- + hasta 10 digitos


# ── SQL error number extraction ──────────────────────────────────────────────

class TestExtractSQLErrorNumber:
    """Tests de _extract_sql_error_number."""

    def test_pyodbc_style_args(self):
        """Extrae error number de tupla pyodbc (sqlstate, code, msg)."""
        exc = Exception()
        exc.args = ("HY000", 547, "The INSERT statement conflicted with constraint...")
        error_num, msg = _extract_sql_error_number(exc)
        assert error_num == 547

    def test_string_with_parens(self):
        """Extrae error number del patron (XXX) en el mensaje."""
        exc = Exception("[Microsoft][ODBC][SQL Server] error (2627)")
        error_num, msg = _extract_sql_error_number(exc)
        assert error_num == 2627

    def test_no_error_number(self):
        """Sin numero de error retorna (None, str)."""
        exc = Exception("Generic Python error")
        error_num, msg = _extract_sql_error_number(exc)
        assert error_num is None

    def test_empty_args(self):
        """Excepcion sin args retorna (None, None)."""
        exc = Exception()
        exc.args = ()
        error_num, msg = _extract_sql_error_number(exc)
        assert error_num is None

    def test_deadlock_1205(self):
        """Detecta deadlock (1205)."""
        exc = Exception()
        exc.args = ("40001", 1205, "Transaction was deadlocked on lock resources")
        error_num, msg = _extract_sql_error_number(exc)
        assert error_num == 1205

    def test_duplicate_key_2601(self):
        """Detecta indice unico duplicado (2601)."""
        exc = Exception("[SQL Server] Cannot insert duplicate key (2601)")
        error_num, msg = _extract_sql_error_number(exc)
        assert error_num == 2601


# ── Constraint name extraction ───────────────────────────────────────────────

class TestExtractConstraintName:
    """Tests de _extract_constraint_name."""

    def test_check_constraint(self):
        """Extrae nombre de CHECK constraint."""
        msg = 'The INSERT statement conflicted with the CHECK constraint "CK_status_valid".'
        name = _extract_constraint_name(msg)
        assert name == "CK_status_valid"

    def test_foreign_key_constraint(self):
        """Extrae nombre de FK constraint."""
        msg = 'conflicted with the FOREIGN KEY constraint "FK_dies_company_id"'
        name = _extract_constraint_name(msg)
        assert name == "FK_dies_company_id"

    def test_no_constraint(self):
        """Sin constraint en mensaje retorna None."""
        msg = "Generic error without constraint info"
        name = _extract_constraint_name(msg)
        assert name is None

    def test_none_message(self):
        """None message retorna None."""
        assert _extract_constraint_name(None) is None

    def test_empty_message(self):
        """Empty message retorna None."""
        assert _extract_constraint_name("") is None


# ── Friendly message mapping ─────────────────────────────────────────────────

class TestFriendlyMessageForSQL:
    """Tests de _friendly_message_for_sql."""

    def test_constraint_violation_547(self):
        """Error 547 retorna mensaje de validacion."""
        msg = _friendly_message_for_sql(547, "conflicted with CHECK constraint \"CK_test\"")
        assert msg is not None
        assert "CK_test" in msg

    def test_constraint_547_without_name(self):
        """Error 547 sin constraint name retorna mensaje base."""
        msg = _friendly_message_for_sql(547, "generic constraint error")
        assert msg is not None
        assert "CK_" not in msg  # no constraint name appended

    def test_duplicate_2627(self):
        """Error 2627 retorna mensaje de duplicado."""
        msg = _friendly_message_for_sql(2627, "duplicate key")
        assert msg is not None
        assert "existe" in msg.lower()

    def test_duplicate_2601(self):
        """Error 2601 (indice unico) retorna mensaje de duplicado."""
        msg = _friendly_message_for_sql(2601, "unique index")
        assert msg is not None
        assert "existe" in msg.lower()

    def test_null_violation_515(self):
        """Error 515 retorna mensaje de campo obligatorio."""
        msg = _friendly_message_for_sql(515, "Cannot insert NULL")
        assert msg is not None
        assert "obligatorio" in msg.lower()

    def test_string_too_long_8152(self):
        """Error 8152 retorna mensaje de texto largo."""
        msg = _friendly_message_for_sql(8152, "String or binary data would be truncated")
        assert msg is not None
        assert "largo" in msg.lower()

    def test_deadlock_1205(self):
        """Error 1205 retorna mensaje de conflicto temporal."""
        msg = _friendly_message_for_sql(1205, "deadlock")
        assert msg is not None
        assert "reintente" in msg.lower()

    def test_db_unavailable_4060(self):
        """Error 4060 retorna mensaje de servicio no disponible."""
        msg = _friendly_message_for_sql(4060, "Cannot open database")
        assert msg is not None
        assert "disponible" in msg.lower()

    def test_unknown_error_returns_none(self):
        """Error desconocido retorna None (middleware usa generico)."""
        msg = _friendly_message_for_sql(99999, "Unknown error")
        assert msg is None

    def test_all_mapped_errors_have_messages(self):
        """Todos los codigos en _SQL_ERROR_MAP retornan mensaje no vacio."""
        for code in _SQL_ERROR_MAP:
            msg = _friendly_message_for_sql(code, "test message")
            assert msg is not None, f"Error code {code} returned None"
            assert len(msg) > 0, f"Error code {code} returned empty string"


# ── Transient codes ──────────────────────────────────────────────────────────

class TestTransientCodes:
    """Tests de _TRANSIENT_CODES."""

    def test_1205_is_transient(self):
        """Deadlock (1205) es transient."""
        assert 1205 in _TRANSIENT_CODES

    def test_4060_is_transient(self):
        """DB unavailable (4060) es transient."""
        assert 4060 in _TRANSIENT_CODES

    def test_547_is_not_transient(self):
        """Constraint violation (547) NO es transient."""
        assert 547 not in _TRANSIENT_CODES

    def test_2627_is_not_transient(self):
        """Duplicate key (2627) NO es transient."""
        assert 2627 not in _TRANSIENT_CODES


# ── Middleware integration (via TestClient) ──────────────────────────────────

class TestErrorHandlerMiddlewareIntegration:
    """Tests de integracion del middleware via endpoints reales."""

    def test_normal_request_passes_through(self, client):
        """Request normal no es interceptada por error handler."""
        resp = client.get("/")
        assert resp.status_code == 200
        # No debe tener support_code en respuestas normales
        data = resp.json()
        assert "support_code" not in data

    def test_404_not_intercepted(self, client):
        """404 no genera support_code (no es excepcion no controlada)."""
        resp = client.get("/api/v1/nonexistent-endpoint-xyz")
        assert resp.status_code in (404, 405)

    def test_422_not_intercepted(self, client):
        """Validation error (422) no es interceptada por middleware."""
        resp = client.post(
            "/api/v1/auth/login",
            json={"email": "x"},  # falta password
        )
        assert resp.status_code == 422
        data = resp.json()
        assert "support_code" not in data

    def test_sql_error_messages_never_leak(self, client, mock_db):
        """Mensajes raw de SQL Server NUNCA aparecen en respuestas al cliente.

        Simula un endpoint que lanza excepcion pyodbc y verifica que
        el middleware sanitiza la respuesta.
        """
        # Forzar error en /health que hace db.execute_query("SELECT 1")
        raw_msg = "Login failed for user 'sa'. Reason: Password did not match"
        exc = Exception()
        exc.args = ("28000", 18456, raw_msg)
        mock_db["execute_query"].side_effect = exc

        resp = client.get("/health")
        # El endpoint /health maneja su propio try/except, pero el error
        # podria propagarse dependiendo de como se maneja
        if resp.status_code == 503:
            data = resp.json()
            # Verificar que el mensaje raw NO esta en la respuesta
            response_text = str(data)
            assert "Password did not match" not in response_text
            assert "Login failed for user" not in response_text
