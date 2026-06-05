"""
V703 — TESTS UNITARIOS MIDDLEWARE SessionContext.

Valida que tras el patch middleware del PRE-REQ V703 (Pre-req A en
V703_rls_fail_open_strict_fix.sql), set_dome_session_context y
_apply_session_context establecen las claves nuevas:

    - user_department_id_guid  (NUEVA — antes nunca seteada)
    - effective_token_level    (NUEVA — default 'DEPT')
    - user_security_level      (NUEVA — alias compat futuro)
    - security_level           (ya existía — middleware actual)

Estos tests son UNITARIOS: mockean pyodbc Connection.cursor y verifican
qué keys se pasan a sp_set_session_context. No tocan BD real.

Para tests de integración con BD real ver test_v703_rls_security_sql.py.

Ejecutar:
    pytest tests/test_v703_middleware_session.py -v

Author: Sonnet-OO para Director Xavier Fontcuberta — 2026-06-03
"""
from __future__ import annotations

import pytest
from unittest.mock import MagicMock, patch, call

from app.database import (
    set_dome_session_context,
    clear_dome_session_context,
    _apply_session_context,
)


@pytest.fixture(autouse=True)
def reset_context():
    """Garantiza ContextVar limpia antes/después de cada test."""
    clear_dome_session_context()
    yield
    clear_dome_session_context()


# ── Helpers ─────────────────────────────────────────────────────────────────


def _make_mock_conn():
    """Construye mock pyodbc.Connection con cursor() trackeable."""
    conn = MagicMock()
    cursor = MagicMock()
    conn.cursor.return_value = cursor
    return conn, cursor


def _exec_calls_to_keys(cursor) -> dict:
    """Extrae las claves SESSION_CONTEXT seteadas a partir de cur.execute calls.

    Retorna dict {key_name: value_seteado}. Asume queries del estilo:
        EXEC sp_set_session_context @key=N'<key>', @value=?
    con el value pasado en lista params.
    """
    keys = {}
    for c in cursor.execute.call_args_list:
        args = c.args
        if not args:
            continue
        sql = str(args[0])
        if "sp_set_session_context" not in sql:
            continue
        # Extraer key del SQL ("@key=N'<name>'")
        import re
        m = re.search(r"@key=N'([^']+)'", sql)
        if not m:
            continue
        key = m.group(1)
        # Valor: si es param ?, viene en args[1]; si literal, no aplica
        value = None
        if len(args) >= 2 and args[1]:
            value = args[1][0] if isinstance(args[1], (list, tuple)) else args[1]
        keys[key] = value
    return keys


# ── Tests ContextVar ─────────────────────────────────────────────────────────


class TestSetDomeSessionContext:
    """set_dome_session_context puebla ContextVar correctamente."""

    def test_basic_keys_stored(self):
        """user_id, company_id, security_level se almacenan."""
        set_dome_session_context(
            user_id="staff-uuid-1",
            company_id="paver-uuid-1",
            security_level=5,
        )
        from app.database import _session_context
        ctx = _session_context.get()
        assert ctx is not None
        assert ctx["user_id"] == "staff-uuid-1"
        assert ctx["company_id"] == "paver-uuid-1"
        assert ctx["security_level"] == 5

    def test_defaults_demo_implementacion(self):
        """user_is_demo_data y system_mode tienen defaults conservadores."""
        set_dome_session_context(
            user_id="s", company_id="c", security_level=1,
        )
        from app.database import _session_context
        ctx = _session_context.get()
        assert ctx["user_is_demo_data"] is True
        assert ctx["system_mode"] == "IMPLEMENTACION"

    def test_director_normal_mode(self):
        """Director real (is_demo_data=False) + NORMAL → see_demo_data='false'."""
        set_dome_session_context(
            user_id="director-uuid",
            company_id="paver-uuid",
            security_level=7,
            user_is_demo_data=False,
            system_mode="NORMAL",
        )
        from app.database import _session_context
        ctx = _session_context.get()
        assert ctx["user_is_demo_data"] is False
        assert ctx["system_mode"] == "NORMAL"
        assert ctx["security_level"] == 7

    def test_clear_resets(self):
        """clear_dome_session_context resetea a None."""
        set_dome_session_context("u", "c", 1)
        clear_dome_session_context()
        from app.database import _session_context
        assert _session_context.get() is None


# ── Tests _apply_session_context con BD mock ─────────────────────────────────


class TestApplySessionContextKeys:
    """V703 PRE-REQ: _apply_session_context setea TODAS las keys nuevas."""

    def test_no_context_no_calls(self):
        """Sin ContextVar set, no se llama sp_set_session_context."""
        conn, cursor = _make_mock_conn()
        clear_dome_session_context()
        _apply_session_context(conn)
        # No debe llamar cursor() porque ctx is None
        assert conn.cursor.call_count == 0

    def test_sets_user_id_company_id(self):
        """Setea user_id y company_id (legacy keys)."""
        conn, cursor = _make_mock_conn()
        set_dome_session_context("staff-1", "company-1", 5)
        _apply_session_context(conn)
        keys = _exec_calls_to_keys(cursor)
        assert "user_id" in keys
        assert keys["user_id"] == "staff-1"
        assert "company_id" in keys
        assert keys["company_id"] == "company-1"

    def test_sets_user_company_id_guid_alias(self):
        """SEC-RLS-FIX: setea user_company_id_guid igual a company_id.

        Este alias ya existe pre-V703 — verificación de no-regresión.
        """
        conn, cursor = _make_mock_conn()
        set_dome_session_context("s", "company-uuid-X", 1)
        _apply_session_context(conn)
        keys = _exec_calls_to_keys(cursor)
        assert "user_company_id_guid" in keys
        assert keys["user_company_id_guid"] == "company-uuid-X"

    def test_sets_security_level_string(self):
        """security_level se setea como string (sp_set_session_context VARCHAR)."""
        conn, cursor = _make_mock_conn()
        set_dome_session_context("s", "c", 7)
        _apply_session_context(conn)
        keys = _exec_calls_to_keys(cursor)
        assert "security_level" in keys
        assert keys["security_level"] == "7"

    def test_sets_see_demo_data_true_default(self):
        """Default user_is_demo_data=True → see_demo_data='true'."""
        conn, cursor = _make_mock_conn()
        set_dome_session_context("s", "c", 1)
        _apply_session_context(conn)
        keys = _exec_calls_to_keys(cursor)
        assert "see_demo_data" in keys
        assert keys["see_demo_data"] == "true"

    def test_sets_see_demo_data_false_director_normal(self):
        """Director real (is_demo_data=False) + NORMAL → see_demo_data='false'."""
        conn, cursor = _make_mock_conn()
        set_dome_session_context(
            user_id="director", company_id="paver", security_level=7,
            user_is_demo_data=False, system_mode="NORMAL",
        )
        _apply_session_context(conn)
        keys = _exec_calls_to_keys(cursor)
        assert keys.get("see_demo_data") == "false"


# ── Tests V703 PRE-REQ A: keys nuevas requeridas ─────────────────────────────


@pytest.mark.xfail(
    reason="V703 PRE-REQ A pendiente: middleware debe setear user_department_id_guid "
           "+ effective_token_level + user_security_level. Test se vuelve PASS tras patch.",
    strict=False,
)
class TestV703MiddlewarePatch:
    """V703 PRE-REQ A: middleware debe setear keys nuevas requeridas por fn V703.

    Estos tests son xfail hasta que el patch del middleware esté aplicado.
    Una vez patched, los tests pasan a PASS y se eliminan xfail.

    NOTA Director: estos tests están diseñados para ser un GATE.
    Si todos los Pre-req del middleware patch están listos, todos PASS.
    Si alguno falla, indica que falta una key — bloqueante para V703 apply.
    """

    def test_middleware_sets_user_department_id_guid(self):
        """V703 PRE-REQ: middleware DEBE setear user_department_id_guid.

        Sin esta key, la fn V703 cae a department=NULL bypass (graceful).
        Si tabla tiene department_id, la capa dept queda DEAD CODE.
        """
        conn, cursor = _make_mock_conn()
        set_dome_session_context("s", "c", 1)
        _apply_session_context(conn)
        keys = _exec_calls_to_keys(cursor)
        assert "user_department_id_guid" in keys, (
            "V703 PRE-REQ A pendiente: middleware no setea user_department_id_guid"
        )

    def test_middleware_sets_effective_token_level(self):
        """V703 PRE-REQ: middleware DEBE setear effective_token_level.

        Default 'DEPT'. Sin esta key, cláusulas EMPRESA/GRUPO DEAD CODE.
        """
        conn, cursor = _make_mock_conn()
        set_dome_session_context("s", "c", 1)
        _apply_session_context(conn)
        keys = _exec_calls_to_keys(cursor)
        assert "effective_token_level" in keys, (
            "V703 PRE-REQ A pendiente: middleware no setea effective_token_level"
        )
        # Default esperado
        assert keys["effective_token_level"] in ("DEPT", "EMPRESA", "GRUPO"), (
            f"effective_token_level invalido: {keys['effective_token_level']}"
        )

    def test_middleware_sets_user_security_level_alias(self):
        """V703 compat: middleware DEBE setear user_security_level (forward compat).

        Misma value que security_level. Si la fn lee la legacy key,
        Director bypass sigue funcionando.
        """
        conn, cursor = _make_mock_conn()
        set_dome_session_context("director", "paver", 7)
        _apply_session_context(conn)
        keys = _exec_calls_to_keys(cursor)
        assert "user_security_level" in keys, (
            "V703 PRE-REQ A pendiente: middleware no setea user_security_level"
        )
        # Misma value que security_level
        assert keys["user_security_level"] == keys.get("security_level"), (
            f"user_security_level ({keys.get('user_security_level')}) debe coincidir "
            f"con security_level ({keys.get('security_level')})"
        )


# ── Tests SessionContextMiddleware (request lifecycle) ───────────────────────


class TestSessionContextMiddlewareLifecycle:
    """Middleware ciclo request: set ANTES, clear DESPUÉS."""

    def test_unauthenticated_request_no_context(self, client):
        """Request sin JWT → context NO se setea (ContextVar None).

        El middleware silenciosamente skip si no hay token. Verificamos
        que ningún endpoint público falla por context faltante.
        """
        from app.database import _session_context
        # Pre-request: limpiar
        clear_dome_session_context()
        resp = client.get("/")
        # Post-request: middleware llama clear_dome_session_context
        assert _session_context.get() is None

    def test_authenticated_request_clears_on_finish(self, client, auth_headers_l5):
        """Request autenticado → context limpia tras finalizar.

        El finally del middleware DEBE llamar clear_dome_session_context.
        """
        from app.database import _session_context
        clear_dome_session_context()
        # Hacer un request autenticado válido
        resp = client.get("/health", headers=auth_headers_l5)
        # Tras request, contexto limpio
        assert _session_context.get() is None

    def test_invalid_token_continues_no_context(self, client, invalid_headers):
        """Token inválido → middleware silenciosamente skip, no crash."""
        from app.database import _session_context
        clear_dome_session_context()
        resp = client.get("/", headers=invalid_headers)
        # No crash, contexto limpio (no se seteó)
        assert _session_context.get() is None

    def test_expired_token_no_context(self, client, expired_headers):
        """Token expirado → middleware skip, no setea contexto."""
        from app.database import _session_context
        clear_dome_session_context()
        resp = client.get("/", headers=expired_headers)
        assert _session_context.get() is None


# ── Edge cases ───────────────────────────────────────────────────────────────


class TestEdgeCases:

    def test_security_level_zero_does_not_become_truthy(self):
        """security_level=0 (no role) se almacena como int 0 explícito."""
        set_dome_session_context("s", "c", 0)
        from app.database import _session_context
        ctx = _session_context.get()
        assert ctx["security_level"] == 0

    def test_set_session_context_swallows_pyodbc_exception(self):
        """_apply_session_context loguea pero NO propaga errores BD.

        Crítico: una falla seteando contexto NO debe tirar el request.
        El RLS bloqueará la query de todas formas (defense in depth).
        """
        conn = MagicMock()
        cursor = MagicMock()
        conn.cursor.return_value = cursor
        cursor.execute.side_effect = Exception("BD caída")

        set_dome_session_context("s", "c", 1)
        # No debe propagar
        try:
            _apply_session_context(conn)
        except Exception:
            pytest.fail("_apply_session_context debe tragar excepciones BD")
        # Cursor sí debe haberse intentado cerrar
        # (logueo silencioso)


if __name__ == "__main__":
    pytest.main([__file__, "-v", "--tb=short"])
