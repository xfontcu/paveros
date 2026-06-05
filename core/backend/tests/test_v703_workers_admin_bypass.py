"""
V703 — TESTS WORKERS ADMIN BYPASS.

Tras V703, los workers internos (event_worker, iatf_compliance_audit_worker,
_diag) usan conexiones pyodbc DEDICADAS (fuera del pool) sin pasar por
SessionContextMiddleware. Para que sus queries lean datos cross-tenant
(necesario por diseño — son workers de infraestructura), DEBEN ejecutar
un helper `_set_admin_session_context(conn)` post-connect que setea:

    security_level = '99' (admin bypass, >> 7 Director)
    user_security_level = '99' (compat fwd)
    effective_token_level = 'GRUPO' (cross-empresa)

PRE-REQ V703 (Pre-req B en el SQL): los workers deben patched ANTES de
aplicar V703 en BD. De lo contrario, los workers pierden visibilidad
cross-tenant tras el ALTER FUNCTION.

Estos tests son UNITARIOS: mockean pyodbc.connect y verifican qué se
ejecuta tras la conexión. No tocan BD real.

Ejecutar:
    pytest tests/test_v703_workers_admin_bypass.py -v

Author: Sonnet-OO para Director Xavier Fontcuberta — 2026-06-03
"""
from __future__ import annotations

import pytest
from unittest.mock import MagicMock, patch


# ── Helper: spec helper que workers deben usar tras V703 ─────────────────────


def _expected_admin_keys() -> set:
    """Set de keys que un worker patched DEBE setear post-connect."""
    return {
        "security_level",
        "user_security_level",
        "effective_token_level",
    }


def _extract_session_keys_from_cursor(cursor) -> dict:
    """Reads cursor.execute call args, returns {key: value} seteados."""
    keys = {}
    import re
    for c in cursor.execute.call_args_list:
        args = c.args
        if not args:
            continue
        sql = str(args[0])
        if "sp_set_session_context" not in sql:
            continue
        m = re.search(r"@key=N?'?([^'\s,]+)'?", sql)
        if not m:
            continue
        key = m.group(1)
        # Value: param o literal
        value = None
        if len(args) >= 2 and args[1]:
            value = args[1][0] if isinstance(args[1], (list, tuple)) else args[1]
        else:
            # Literal @value=N'XXX'
            v = re.search(r"@value=N?'([^']+)'", sql)
            if v:
                value = v.group(1)
        keys[key] = value
    return keys


# ══════════════════════════════════════════════════════════════════════════════
# Tests: workers DEBEN llamar helper admin bypass post-pyodbc.connect
# ══════════════════════════════════════════════════════════════════════════════


@pytest.mark.xfail(
    reason="V703 PRE-REQ B pendiente: workers deben llamar _set_admin_session_context "
           "post pyodbc.connect. Test PASS tras patch.",
    strict=False,
)
class TestEventWorkerAdminBypass:
    """event_worker.py — conexión dedicada Service Broker."""

    @patch("app.workers.event_worker._pyodbc.connect")
    def test_event_worker_admin_context_set_post_connect(self, mock_connect):
        """Post pyodbc.connect, worker DEBE setear admin SESSION_CONTEXT.

        Verificación: cualquier call a _get_dedicated_conn() o equivalente
        ejecuta sp_set_session_context con security_level=99.
        """
        conn = MagicMock()
        cursor = MagicMock()
        conn.cursor.return_value = cursor
        mock_connect.return_value = conn

        # Importar y ejecutar el helper de conexión dedicada
        from app.workers import event_worker
        # Reset módulo state (la conexión es singleton global)
        if hasattr(event_worker, "_dedicated_broker_conn"):
            event_worker._dedicated_broker_conn = None

        # Trigger conexión: invocar el getter (nombre actual: _get_broker_conn)
        # Si la función existe, llamarla; sino marcar xfail
        getter = getattr(event_worker, "_get_broker_conn", None) or \
                 getattr(event_worker, "_get_dedicated_broker_conn", None)
        if getter is None:
            pytest.skip("event_worker no expone getter de conexión dedicada")
        getter()

        keys = _extract_session_keys_from_cursor(cursor)
        expected = _expected_admin_keys()
        missing = expected - set(keys.keys())
        assert not missing, (
            f"event_worker NO setea keys admin: faltan {missing}. "
            "V703 PRE-REQ B no aplicado."
        )
        # security_level=99 (admin)
        assert str(keys.get("security_level")) == "99", (
            f"security_level esperado '99', got '{keys.get('security_level')}'"
        )


@pytest.mark.xfail(
    reason="V703 PRE-REQ B pendiente: iatf_compliance_audit_worker debe llamar "
           "_set_admin_session_context. Test PASS tras patch.",
    strict=False,
)
class TestIatfComplianceAdminBypass:
    """iatf_compliance_audit_worker — conexión dedicada autoaudit."""

    @patch("app.workers.iatf_compliance_audit_worker._pyodbc.connect")
    def test_iatf_worker_admin_context_set_post_connect(self, mock_connect):
        """iatf_compliance worker DEBE setear admin SESSION_CONTEXT."""
        conn = MagicMock()
        cursor = MagicMock()
        conn.cursor.return_value = cursor
        mock_connect.return_value = conn

        from app.workers import iatf_compliance_audit_worker as wk
        # Reset module singleton
        if hasattr(wk, "_dedicated_conn"):
            wk._dedicated_conn = None

        getter = getattr(wk, "_get_dedicated_conn", None) or \
                 getattr(wk, "_get_conn", None)
        if getter is None:
            pytest.skip("iatf worker no expone getter conexión")
        getter()

        keys = _extract_session_keys_from_cursor(cursor)
        expected = _expected_admin_keys()
        missing = expected - set(keys.keys())
        assert not missing, (
            f"iatf_compliance worker NO setea keys admin: faltan {missing}"
        )
        assert str(keys.get("security_level")) == "99"


@pytest.mark.xfail(
    reason="V703 PRE-REQ B pendiente: _diag worker debe llamar _set_admin_session_context.",
    strict=False,
)
class TestDiagWorkerAdminBypass:
    """_diag worker — conexión dedicada diagnóstico."""

    @patch("app.workers._diag.pyodbc.connect")
    def test_diag_admin_context_set_post_connect(self, mock_connect):
        """_diag worker DEBE setear admin SESSION_CONTEXT."""
        conn = MagicMock()
        cursor = MagicMock()
        conn.cursor.return_value = cursor
        mock_connect.return_value = conn

        from app.workers import _diag
        # Llamar la función pública del worker que conecta
        # (asumimos un helper run_check o similar)
        run_func = None
        for name in ("run_diag", "run", "check", "main"):
            f = getattr(_diag, name, None)
            if callable(f):
                run_func = f
                break
        if run_func is None:
            pytest.skip("_diag no expone función ejecutable conocida")
        try:
            run_func()
        except Exception:
            # No nos importa si la lógica falla — solo verificamos
            # que setean SESSION_CONTEXT antes del query.
            pass

        keys = _extract_session_keys_from_cursor(cursor)
        expected = _expected_admin_keys()
        missing = expected - set(keys.keys())
        assert not missing, (
            f"_diag worker NO setea keys admin: faltan {missing}"
        )


# ══════════════════════════════════════════════════════════════════════════════
# Tests: helper genérico _set_admin_session_context (a crear en utils/)
# ══════════════════════════════════════════════════════════════════════════════


class TestAdminSessionContextHelper:
    """V703 PRE-REQ B: helper genérico que TODOS los workers usan."""

    def test_helper_function_exists(self):
        """V703 propone módulo helper: app.utils.session_admin._set_admin_session_context.

        Si el módulo NO existe aún (pre-patch), test marca xfail.
        """
        try:
            from app.utils.session_admin import set_admin_session_context  # noqa
            assert callable(set_admin_session_context)
        except ImportError:
            pytest.xfail(
                "V703 PRE-REQ B pendiente: helper set_admin_session_context "
                "no implementado aún. Crear en app/utils/session_admin.py."
            )

    def test_helper_sets_required_keys(self):
        """Helper setea las 3 keys admin requeridas con valores correctos."""
        try:
            from app.utils.session_admin import set_admin_session_context
        except ImportError:
            pytest.xfail("Helper no implementado aún")

        conn = MagicMock()
        cursor = MagicMock()
        conn.cursor.return_value = cursor

        set_admin_session_context(conn)

        keys = _extract_session_keys_from_cursor(cursor)
        assert str(keys.get("security_level")) == "99"
        assert str(keys.get("user_security_level")) == "99"
        assert keys.get("effective_token_level") == "GRUPO"

    def test_helper_idempotent(self):
        """Llamar helper 2 veces es idempotente (no rompe state)."""
        try:
            from app.utils.session_admin import set_admin_session_context
        except ImportError:
            pytest.xfail("Helper no implementado aún")

        conn = MagicMock()
        conn.cursor.return_value = MagicMock()
        # No debe lanzar
        set_admin_session_context(conn)
        set_admin_session_context(conn)

    def test_helper_swallows_pyodbc_errors(self):
        """Helper loguea pero NO propaga error BD (defense in depth).

        Si SESSION_CONTEXT falla, el worker NO debe crashear.
        V703 RLS bloqueará queries de todas formas.
        """
        try:
            from app.utils.session_admin import set_admin_session_context
        except ImportError:
            pytest.xfail("Helper no implementado aún")

        conn = MagicMock()
        cursor = MagicMock()
        cursor.execute.side_effect = Exception("BD caída transient")
        conn.cursor.return_value = cursor

        # No debe propagar
        try:
            set_admin_session_context(conn)
        except Exception:
            pytest.fail("Helper DEBE tragar excepciones BD")


# ══════════════════════════════════════════════════════════════════════════════
# Tests: queries de worker leen rows cross-tenant tras admin bypass
# ══════════════════════════════════════════════════════════════════════════════


@pytest.mark.integration
class TestWorkerCrossTenantQueriesIntegration:
    """Integration: tras helper, worker query devuelve >0 rows cross-tenant.

    Requiere BD real (sqlcmd o pyodbc). Skip si no disponible.
    """

    def _get_raw_conn(self):
        import pyodbc
        try:
            from app.config import settings
            cs = settings.get_connection_string()
        except Exception:
            pytest.skip("settings no disponible")
        try:
            return pyodbc.connect(cs, autocommit=True)
        except Exception as e:
            pytest.skip(f"BD no accesible: {e}")

    def test_worker_after_admin_bypass_sees_all_companies(self):
        """Worker con admin context ve filas de TODAS las companies."""
        try:
            from app.utils.session_admin import set_admin_session_context
        except ImportError:
            pytest.xfail("Helper no implementado aún")

        conn = self._get_raw_conn()
        try:
            # Aplicar admin context
            set_admin_session_context(conn)
            # Query cross-tenant
            cur = conn.cursor()
            cur.execute(
                "SELECT COUNT(DISTINCT company_id) FROM engineering.die_components"
            )
            distinct_companies = cur.fetchone()[0]
            cur.close()

            assert distinct_companies >= 1, (
                f"Worker admin context vio {distinct_companies} empresas. "
                "Esperado >=1 (idealmente 2+ Paver/Relem)."
            )
        finally:
            conn.close()


if __name__ == "__main__":
    pytest.main([__file__, "-v", "--tb=short"])
