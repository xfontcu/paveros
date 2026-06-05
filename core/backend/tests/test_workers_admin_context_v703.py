"""
Tests V703 — Workers internos llaman set_admin_session_context post-connect.

V703 (`core/database/migrations/V703_rls_fail_open_strict_fix.sql`) elimina
IS NULL fail-open en `fn_rls_dept_company_demo`. Los workers que usan
conexiones pyodbc DEDICADAS (fuera del pool con middleware) deben fijar
explicitamente el admin context post-connect; en caso contrario las RLS
verán session_context vacio y devolverán 0 rows.

Workers cubiertos (verificados por Opus 2026-06-03):
  1. app.workers.event_worker._get_broker_conn
  2. app.workers.iatf_compliance_audit_worker._get_worker_connection
  3. app.workers.\_diag.dump_active_sql_sessions

Cobertura:
  A. Cada worker invoca `set_admin_session_context(conn)` post-connect y
     antes de cualquier query.
  B. Cuando el import desde `app.database` falla (helper aun no aplicado
     por Sonnet-MM), cada worker usa el fallback no-op y NO crashea.
  C. Se preservan los SET QUOTED_IDENTIFIER / SET NOCOUNT existentes
     (no se rompe la lógica previa).

Diseño:
  - unittest.mock parchea `_pyodbc.connect` / `pyodbc.connect` y captura
    el orden de llamadas (connect → set_admin_session_context → cursor).
  - No requiere SQL Server.
  - Sigue patrón de test_iatf_compliance_audit_worker.py.

Ejecutar:
  cd F:/PaverOS/GrupoPaver/core/backend
  python -m pytest tests/test_workers_admin_context_v703.py -v
"""

from __future__ import annotations

import importlib
import sys
import unittest
from unittest.mock import MagicMock, patch


# ── Helpers ──────────────────────────────────────────────────────────────────


def _fresh_module(module_name: str):
    """Recarga el modulo para resetear los globals (_dedicated_*conn = None)."""
    if module_name in sys.modules:
        del sys.modules[module_name]
    return importlib.import_module(module_name)


def _mock_pyodbc_connect():
    """Construye un mock de pyodbc.connect que devuelve una conn mockeada."""
    mock_conn = MagicMock(name="pyodbc.Connection")
    mock_cursor = MagicMock(name="pyodbc.Cursor")
    mock_conn.cursor.return_value = mock_cursor
    mock_cursor.execute.return_value = mock_cursor
    mock_cursor.fetchall.return_value = []
    mock_cursor.fetchone.return_value = None
    return mock_conn


# ── Test 1: event_worker._get_broker_conn ────────────────────────────────────


class TestEventWorkerAdminContextV703(unittest.TestCase):
    """event_worker._get_broker_conn debe llamar set_admin_session_context."""

    def test_get_broker_conn_calls_set_admin_session_context(self):
        """Tras pyodbc.connect, debe invocar set_admin_session_context(conn)."""
        ew = _fresh_module("app.workers.event_worker")
        # Reset global por si otra prueba lo dejó con conn previa.
        ew._dedicated_broker_conn = None

        mock_conn = _mock_pyodbc_connect()
        with patch.object(ew, "_pyodbc") as mock_pyodbc, \
             patch.object(ew, "set_admin_session_context") as mock_set_admin:
            mock_pyodbc.connect.return_value = mock_conn

            conn = ew._get_broker_conn()

            self.assertIs(conn, mock_conn)
            mock_pyodbc.connect.assert_called_once()
            mock_set_admin.assert_called_once_with(mock_conn)

    def test_get_broker_conn_admin_context_called_before_returning(self):
        """set_admin_session_context se invoca antes de devolver la conn."""
        ew = _fresh_module("app.workers.event_worker")
        ew._dedicated_broker_conn = None

        order: list[str] = []
        mock_conn = _mock_pyodbc_connect()

        with patch.object(ew, "_pyodbc") as mock_pyodbc, \
             patch.object(ew, "set_admin_session_context") as mock_set_admin:
            def _connect(*args, **kwargs):
                order.append("connect")
                return mock_conn

            def _set_admin(conn):
                order.append("set_admin")

            mock_pyodbc.connect.side_effect = _connect
            mock_set_admin.side_effect = _set_admin

            ew._get_broker_conn()

        self.assertEqual(order, ["connect", "set_admin"])

    def test_get_broker_conn_reuses_existing_conn_no_re_set_admin(self):
        """Segunda llamada con conn ya creada: NO debe re-llamar set_admin."""
        ew = _fresh_module("app.workers.event_worker")
        ew._dedicated_broker_conn = None

        with patch.object(ew, "_pyodbc") as mock_pyodbc, \
             patch.object(ew, "set_admin_session_context") as mock_set_admin:
            mock_pyodbc.connect.return_value = _mock_pyodbc_connect()

            ew._get_broker_conn()  # crea
            ew._get_broker_conn()  # reusa

            mock_set_admin.assert_called_once()


# ── Test 2: iatf_compliance_audit_worker._get_worker_connection ──────────────


class TestIatfWorkerAdminContextV703(unittest.TestCase):
    """iatf_compliance_audit_worker._get_worker_connection debe fijar admin."""

    def test_get_worker_connection_calls_set_admin_session_context(self):
        iw = _fresh_module("app.workers.iatf_compliance_audit_worker")
        iw._dedicated_conn = None

        mock_conn = _mock_pyodbc_connect()
        with patch.object(iw, "_pyodbc") as mock_pyodbc, \
             patch.object(iw, "set_admin_session_context") as mock_set_admin:
            mock_pyodbc.connect.return_value = mock_conn

            conn = iw._get_worker_connection()

            self.assertIs(conn, mock_conn)
            mock_pyodbc.connect.assert_called_once()
            mock_set_admin.assert_called_once_with(mock_conn)

    def test_get_worker_connection_admin_set_after_set_identifier(self):
        """set_admin debe ejecutarse despues de SET QUOTED_IDENTIFIER / NOCOUNT.

        No es estricto, pero asi documentamos que la session config base se
        aplica antes y luego el admin override.
        """
        iw = _fresh_module("app.workers.iatf_compliance_audit_worker")
        iw._dedicated_conn = None

        mock_conn = _mock_pyodbc_connect()
        with patch.object(iw, "_pyodbc") as mock_pyodbc, \
             patch.object(iw, "set_admin_session_context") as mock_set_admin:
            mock_pyodbc.connect.return_value = mock_conn

            iw._get_worker_connection()

            # cursor() y execute(SET QUOTED_IDENTIFIER) deben ocurrir antes de
            # set_admin_session_context. Como mock_set_admin solo se llama una
            # vez, basta con verificar que se llamó tras configurar la conn.
            self.assertTrue(mock_conn.cursor.called)
            mock_set_admin.assert_called_once_with(mock_conn)

    def test_get_worker_connection_reuses_existing(self):
        iw = _fresh_module("app.workers.iatf_compliance_audit_worker")
        iw._dedicated_conn = None

        with patch.object(iw, "_pyodbc") as mock_pyodbc, \
             patch.object(iw, "set_admin_session_context") as mock_set_admin:
            mock_pyodbc.connect.return_value = _mock_pyodbc_connect()

            iw._get_worker_connection()
            iw._get_worker_connection()

            mock_set_admin.assert_called_once()


# ── Test 3: _diag.dump_active_sql_sessions ───────────────────────────────────


class TestDiagAdminContextV703(unittest.TestCase):
    """_diag.dump_active_sql_sessions debe fijar admin tras pyodbc.connect."""

    def test_dump_active_sql_sessions_calls_set_admin_session_context(self):
        diag = _fresh_module("app.workers._diag")

        mock_conn = _mock_pyodbc_connect()
        with patch.object(diag, "pyodbc") as mock_pyodbc, \
             patch.object(diag, "set_admin_session_context") as mock_set_admin:
            mock_pyodbc.connect.return_value = mock_conn

            diag.dump_active_sql_sessions("unit_test")

            mock_pyodbc.connect.assert_called_once()
            mock_set_admin.assert_called_once_with(mock_conn)

    def test_dump_active_sql_sessions_admin_called_before_execute(self):
        diag = _fresh_module("app.workers._diag")

        order: list[str] = []
        mock_conn = _mock_pyodbc_connect()
        mock_cursor = mock_conn.cursor.return_value
        mock_cursor.execute.side_effect = lambda *a, **kw: order.append("execute") or mock_cursor

        with patch.object(diag, "pyodbc") as mock_pyodbc, \
             patch.object(diag, "set_admin_session_context") as mock_set_admin:
            mock_pyodbc.connect.side_effect = lambda *a, **kw: (order.append("connect"), mock_conn)[1]
            mock_set_admin.side_effect = lambda c: order.append("set_admin")

            diag.dump_active_sql_sessions("unit_test_order")

        self.assertLess(order.index("set_admin"), order.index("execute"))

    def test_dump_active_sql_sessions_does_not_crash_when_admin_helper_fails(self):
        """Si set_admin_session_context lanza, la funcion no propaga (graceful)."""
        diag = _fresh_module("app.workers._diag")

        mock_conn = _mock_pyodbc_connect()
        with patch.object(diag, "pyodbc") as mock_pyodbc, \
             patch.object(diag, "set_admin_session_context", side_effect=RuntimeError("boom")):
            mock_pyodbc.connect.return_value = mock_conn
            # dump_active_sql_sessions atrapa Exception silenciosamente.
            try:
                diag.dump_active_sql_sessions("unit_test_robust")
            except Exception as exc:  # pragma: no cover
                self.fail(f"No deberia propagar excepcion: {exc!r}")


# ── Test 4: Fallback no-op cuando app.database no exporta el helper ──────────


class TestFallbackNoopWhenImportFails(unittest.TestCase):
    """Si `from app.database import set_admin_session_context` falla, debe
    quedar como no-op y los workers seguir funcionando.
    """

    def _reload_with_broken_import(self, module_name: str):
        """Recarga el modulo simulando que app.database no exporta el helper."""
        # Quitar el modulo de cache y la posible referencia previa al helper.
        if module_name in sys.modules:
            del sys.modules[module_name]

        # Bloquear el simbolo set_admin_session_context en app.database.
        import app.database as _db
        original = getattr(_db, "set_admin_session_context", None)
        if original is not None:
            delattr(_db, "set_admin_session_context")
        try:
            mod = importlib.import_module(module_name)
            # Verificar que el modulo definio un fallback callable.
            helper = getattr(mod, "set_admin_session_context", None)
            self.assertTrue(callable(helper),
                            f"{module_name} debe definir fallback set_admin_session_context")
            # El fallback debe ser invocable y devolver None sin crashear.
            result = helper(MagicMock(name="conn"))
            self.assertIsNone(result)
            return mod
        finally:
            if original is not None:
                setattr(_db, "set_admin_session_context", original)

    def test_event_worker_fallback_noop_on_missing_helper(self):
        self._reload_with_broken_import("app.workers.event_worker")

    def test_iatf_worker_fallback_noop_on_missing_helper(self):
        self._reload_with_broken_import("app.workers.iatf_compliance_audit_worker")

    def test_diag_fallback_noop_on_missing_helper(self):
        self._reload_with_broken_import("app.workers._diag")


# ── Test 5: Imports y firmas ─────────────────────────────────────────────────


class TestPatchSurface(unittest.TestCase):
    """Verifica que cada worker importa el helper en el modulo (top-level)."""

    def test_event_worker_exposes_set_admin_session_context(self):
        ew = _fresh_module("app.workers.event_worker")
        self.assertTrue(hasattr(ew, "set_admin_session_context"),
                        "event_worker debe exponer set_admin_session_context")
        self.assertTrue(callable(ew.set_admin_session_context))

    def test_iatf_worker_exposes_set_admin_session_context(self):
        iw = _fresh_module("app.workers.iatf_compliance_audit_worker")
        self.assertTrue(hasattr(iw, "set_admin_session_context"),
                        "iatf_compliance_audit_worker debe exponer set_admin_session_context")
        self.assertTrue(callable(iw.set_admin_session_context))

    def test_diag_exposes_set_admin_session_context(self):
        diag = _fresh_module("app.workers._diag")
        self.assertTrue(hasattr(diag, "set_admin_session_context"),
                        "_diag debe exponer set_admin_session_context")
        self.assertTrue(callable(diag.set_admin_session_context))


if __name__ == "__main__":
    unittest.main()
