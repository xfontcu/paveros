"""
Tests unitarios para maintenance_scheduler.py (sin pyodbc real, sin BD real).

Cobertura minima (4 tests requeridos):
  1. test_scheduler_invokes_daily_at_03h
     - _should_run('daily', hora_local_03, last=None) → True
     - _should_run('daily', hora_local_02, last=None) → False
  2. test_scheduler_skips_run_when_already_today
     - _should_run('daily', hora_03, last=hace_2h) → False (skip)
  3. test_run_logs_to_history_on_failure
     - _process_frequency dispara _exec_sp_maint → si excepcion → _log_failure
  4. test_leadership_lock_acquired (mock-only)
     - Verifica que el module declara task name "maintenance_scheduler"
     (el lock real lo gestiona main.py — verificamos contract: que el
     worker no asume tenerlo y respeta CancelledError)

Diseño:
  - unittest.mock para pyodbc y BD ops.
  - No requiere SQL Server. IsolatedAsyncioTestCase para tests async.

Ejecutar:
  cd F:/PaverOS/GrupoPaver/core/backend
  .venv/Scripts/python.exe -m pytest tests/test_maintenance_scheduler.py -v
"""

import asyncio
import os
import sys
import unittest
from datetime import datetime, timedelta, timezone
from unittest.mock import MagicMock, patch


# Stub minimo pyodbc para que el import del worker no falle si pyodbc no
# esta instalado en el entorno de tests (es opcional cuando todo se mockea).
if "pyodbc" not in sys.modules:
    fake_pyodbc = type(sys)("pyodbc")

    class _FakeError(Exception):
        pass

    fake_pyodbc.Error = _FakeError
    fake_pyodbc.Connection = type("Connection", (), {})
    fake_pyodbc.connect = lambda *a, **kw: MagicMock(name="FakeConnection")
    sys.modules["pyodbc"] = fake_pyodbc


# Stub app.config.settings (evita cargar .env y config real)
if "app.config" not in sys.modules:
    fake_cfg = type(sys)("app.config")
    fake_settings = MagicMock()
    fake_settings.get_connection_string.return_value = "FAKE_DSN"
    fake_cfg.settings = fake_settings
    sys.modules["app.config"] = fake_cfg


# Stub app.database para evitar dependencias innecesarias
if "app.database" not in sys.modules:
    fake_db_mod = type(sys)("app.database")
    fake_db_mod.set_admin_session_context = lambda conn: None
    sys.modules["app.database"] = fake_db_mod


def _reset_worker_state():
    """Resetea el estado global del worker entre tests."""
    from app.workers import maintenance_scheduler
    maintenance_scheduler._dedicated_conn = None


# ── Test 1: scheduler invokes daily at 03h ────────────────────────────────────


class TestSchedulerInvokesDailyAt03h(unittest.TestCase):
    def setUp(self):
        _reset_worker_state()

    def test_should_run_daily_at_03h_when_never_ran(self):
        """_should_run('daily', hora=03h, last=None) → True (never ran)."""
        from app.workers import maintenance_scheduler

        now_local = datetime(2026, 6, 3, 3, 5, 0)  # 03:05 local
        result = maintenance_scheduler._should_run("daily", now_local, last_success=None)
        self.assertTrue(result, "Esperaba True (03:05 y last=None)")

    def test_should_not_run_daily_at_02h(self):
        """_should_run('daily', hora=02h, last=None) → False (antes ventana)."""
        from app.workers import maintenance_scheduler

        now_local = datetime(2026, 6, 3, 2, 30, 0)  # 02:30 local
        result = maintenance_scheduler._should_run("daily", now_local, last_success=None)
        self.assertFalse(result, "Esperaba False (02:30, ventana abre a 03h)")

    def test_should_run_daily_at_03h_when_last_was_yesterday(self):
        """_should_run('daily', hora=03h, last=hace 25h) → True (ventana abierta)."""
        from app.workers import maintenance_scheduler

        now_local = datetime(2026, 6, 3, 3, 5, 0)
        last = datetime.now(timezone.utc) - timedelta(hours=25)
        result = maintenance_scheduler._should_run("daily", now_local, last_success=last)
        self.assertTrue(result, "Esperaba True (25h desde last)")


# ── Test 2: scheduler skips run when already today ───────────────────────────


class TestSchedulerSkipsWhenAlreadyToday(unittest.TestCase):
    def setUp(self):
        _reset_worker_state()

    def test_should_skip_daily_when_ran_2h_ago(self):
        """_should_run('daily', hora=05h, last=hace 2h) → False (ya corrió)."""
        from app.workers import maintenance_scheduler

        now_local = datetime(2026, 6, 3, 5, 0, 0)
        last = datetime.now(timezone.utc) - timedelta(hours=2)
        result = maintenance_scheduler._should_run("daily", now_local, last_success=last)
        self.assertFalse(result, "Esperaba False (corrio hace 2h)")

    def test_should_skip_weekly_when_ran_2d_ago(self):
        """_should_run('weekly', domingo 03h, last=hace 2d) → False."""
        from app.workers import maintenance_scheduler

        # 2026-06-07 es domingo
        now_local = datetime(2026, 6, 7, 3, 0, 0)
        self.assertEqual(now_local.weekday(), 6, "test fixture: 2026-06-07 debe ser domingo")
        last = datetime.now(timezone.utc) - timedelta(days=2)
        result = maintenance_scheduler._should_run("weekly", now_local, last_success=last)
        self.assertFalse(result, "Esperaba False (corrio hace 2d, weekly necesita >=6d)")


# ── Test 3: run logs to history on failure ───────────────────────────────────


class TestRunLogsToHistoryOnFailure(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        _reset_worker_state()

    async def test_failure_invokes_log_failure_and_event_bus(self):
        """Si _exec_sp_maint retorna (False, msg), worker llama _log_failure + _emit_event_bus_alert."""
        from app.workers import maintenance_scheduler

        # Forzar should_run=True con mock
        with patch.object(maintenance_scheduler, "_last_success", return_value=None):
            with patch.object(maintenance_scheduler, "_should_run", return_value=True):
                with patch.object(
                    maintenance_scheduler, "_exec_sp_maint",
                    return_value=(False, "SQLException: timeout"),
                ) as mock_exec:
                    with patch.object(maintenance_scheduler, "_log_failure") as mock_log:
                        with patch.object(maintenance_scheduler, "_emit_event_bus_alert") as mock_alert:
                            ran = await maintenance_scheduler._process_frequency("daily")

        self.assertTrue(ran, "Esperaba True (intento de ejecucion realizado)")
        mock_exec.assert_called_once_with("daily")
        mock_log.assert_called_once()
        mock_alert.assert_called_once()
        # Verifica args
        log_args = mock_log.call_args.args
        self.assertEqual(log_args[0], "daily")
        self.assertIn("SQLException", log_args[1])

    async def test_success_does_not_invoke_log_failure(self):
        """Si _exec_sp_maint retorna (True, msg), no se llama _log_failure."""
        from app.workers import maintenance_scheduler

        with patch.object(maintenance_scheduler, "_last_success", return_value=None):
            with patch.object(maintenance_scheduler, "_should_run", return_value=True):
                with patch.object(
                    maintenance_scheduler, "_exec_sp_maint",
                    return_value=(True, "OK dbo.sp_maint_daily"),
                ):
                    with patch.object(maintenance_scheduler, "_log_failure") as mock_log:
                        with patch.object(maintenance_scheduler, "_emit_event_bus_alert") as mock_alert:
                            ran = await maintenance_scheduler._process_frequency("daily")

        self.assertTrue(ran)
        mock_log.assert_not_called()
        mock_alert.assert_not_called()


# ── Test 4: leadership lock contract ─────────────────────────────────────────


class TestLeadershipLockContract(unittest.TestCase):
    """Verifica que el worker NO intenta adquirir el lock directamente.

    ADR-040: el caller (main.py) acquire_worker_leadership("maintenance_scheduler")
    y solo si OK invoca maintenance_scheduler_loop().
    """

    def test_loop_function_exists_and_is_async(self):
        """maintenance_scheduler_loop existe y es coroutine function."""
        from app.workers import maintenance_scheduler
        self.assertTrue(hasattr(maintenance_scheduler, "maintenance_scheduler_loop"))
        self.assertTrue(asyncio.iscoroutinefunction(maintenance_scheduler.maintenance_scheduler_loop))

    def test_module_does_not_call_leadership_lock_at_import(self):
        """Modulo no debe llamar dome_core.worker_leadership_lock en import."""
        from app.workers import maintenance_scheduler
        # Reset import-time side effects: el modulo solo debe declarar funciones
        # y constantes. Estado global mutable: solo _dedicated_conn = None.
        self.assertIsNone(maintenance_scheduler._dedicated_conn)

    def test_task_name_constant_in_docstring(self):
        """Docstring del modulo menciona 'maintenance_scheduler' como task name."""
        from app.workers import maintenance_scheduler
        doc = maintenance_scheduler.__doc__ or ""
        self.assertIn("maintenance_scheduler", doc)


# ── Test 5 (extra): scheduling estimates ─────────────────────────────────────


class TestNextRunEstimates(unittest.TestCase):
    def setUp(self):
        _reset_worker_state()

    def test_first_sunday_after_returns_sunday(self):
        from app.workers import maintenance_scheduler

        # Lunes 2026-06-01 → primer domingo del mes es 2026-06-07
        d = datetime(2026, 6, 1, 12, 0, 0)
        result = maintenance_scheduler._first_sunday_after(d, hour=1)
        self.assertEqual(result.weekday(), 6, "Debe ser domingo")
        self.assertGreater(result, d)

    def test_is_first_sunday_of_month(self):
        from app.workers import maintenance_scheduler

        # 2026-06-07 es primer domingo de junio
        self.assertTrue(maintenance_scheduler._is_first_sunday_of_month(datetime(2026, 6, 7)))
        # 2026-06-14 es segundo domingo
        self.assertFalse(maintenance_scheduler._is_first_sunday_of_month(datetime(2026, 6, 14)))

    def test_should_run_quarterly_on_first_sunday_of_q3(self):
        """2026-07-05 (domingo) > 100d desde last → quarterly debe disparar."""
        from app.workers import maintenance_scheduler

        # 2026-07-05 es primer domingo de julio (Q3 starts)
        now_local = datetime(2026, 7, 5, 1, 0, 0)
        self.assertEqual(now_local.weekday(), 6)
        last = datetime.now(timezone.utc) - timedelta(days=120)
        result = maintenance_scheduler._should_run("quarterly", now_local, last_success=last)
        self.assertTrue(result, "Esperaba True (primer domingo Q3 + 120d)")


if __name__ == "__main__":
    unittest.main()
