"""
Tests endpoints Maintenance — V712 ops.maintenance_history (T73)
Sonnet WW 2026-06-03.

Cubre:
  - GET    /maintenance/history          (limit, frequency filter)
  - GET    /maintenance/upcoming         (calculo dinamico 5 frequencies)
  - POST   /maintenance/run/{frequency}  (admin-only sec_level>=4, valida freq)
  - GET    /maintenance/status           (ultimo + ultimo success por freq)

Sin conexión BD real — todo con MagicMock (mismo patron que
test_stt_routes.py / test_components_mdct_endpoints.py).
"""
import os
import sys
import unittest
from datetime import datetime, timedelta, timezone
from unittest.mock import MagicMock

from fastapi import HTTPException


# Stub pyodbc por si no esta disponible
if "pyodbc" not in sys.modules:
    fake_pyodbc = type(sys)("pyodbc")

    class _FakeError(Exception):
        pass

    fake_pyodbc.Error = _FakeError
    fake_pyodbc.Connection = type("Connection", (), {})
    fake_pyodbc.connect = lambda *a, **kw: MagicMock(name="FakeConnection")
    sys.modules["pyodbc"] = fake_pyodbc


# ─────────────────────────────────────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────────────────────────────────────


def _make_db(query_side_effect=None, non_query_return=None):
    """Database mock con execute_query / execute_non_query."""
    db = MagicMock()
    if isinstance(query_side_effect, list) and query_side_effect and isinstance(query_side_effect[0], list):
        db.execute_query.side_effect = query_side_effect
    elif query_side_effect is not None:
        db.execute_query.return_value = query_side_effect
    db.execute_non_query.return_value = non_query_return
    return db


def _make_user(
    staff_id="11111111-1111-1111-1111-111111111111",
    email="director@paver.es",
    security_level=5,
):
    return {
        "staff_id": staff_id,
        "user_id": staff_id,
        "email": email,
        "security_level": security_level,
    }


def _import_route_module():
    from app.api.routes import maintenance as mod
    return mod


# ─────────────────────────────────────────────────────────────────────────────
# 1. GET /maintenance/history
# ─────────────────────────────────────────────────────────────────────────────


class TestHistoryEndpoint(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.mod = _import_route_module()
        self.user = _make_user()

    async def test_history_endpoint_returns_list(self):
        """GET /history → lista de items con campos requeridos."""
        now = datetime.now(timezone.utc)
        db = _make_db(query_side_effect=[
            {
                "maint_id": 1, "frequency": "daily", "task_code": None,
                "started_at": now, "finished_at": now,
                "duration_ms": 1234, "success": True,
                "rows_affected": None, "output_summary": "STUB OK",
                "error_message": None, "executed_by": "system",
            },
            {
                "maint_id": 2, "frequency": "weekly", "task_code": None,
                "started_at": now - timedelta(hours=1), "finished_at": now,
                "duration_ms": 5678, "success": False,
                "rows_affected": None, "output_summary": None,
                "error_message": "Timeout", "executed_by": "system",
            },
        ])

        result = await self.mod.list_history(
            limit=50, frequency=None, db=db, current_user=self.user,
        )

        self.assertEqual(len(result), 2)
        self.assertEqual(result[0].maint_id, 1)
        self.assertEqual(result[0].frequency, "daily")
        self.assertTrue(result[0].success)
        self.assertFalse(result[1].success)

        # Verifica SQL contiene ORDER BY started_at DESC
        sql = db.execute_query.call_args[0][0]
        self.assertIn("ORDER BY started_at DESC", sql)
        self.assertIn("ops.maintenance_history", sql)

    async def test_history_endpoint_rejects_invalid_frequency(self):
        """frequency='hourly' → 400 sin tocar BD."""
        db = MagicMock()

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.list_history(
                limit=50, frequency="hourly", db=db, current_user=self.user,
            )

        self.assertEqual(ctx.exception.status_code, 400)
        db.execute_query.assert_not_called()

    async def test_history_endpoint_applies_frequency_filter(self):
        """frequency='daily' → SQL incluye WHERE frequency = ?."""
        db = _make_db(query_side_effect=[])

        result = await self.mod.list_history(
            limit=10, frequency="daily", db=db, current_user=self.user,
        )

        self.assertEqual(result, [])
        sql = db.execute_query.call_args[0][0]
        self.assertIn("WHERE frequency = ?", sql)
        params = db.execute_query.call_args[0][1]
        self.assertIn("daily", params)
        self.assertIn(10, params)


# ─────────────────────────────────────────────────────────────────────────────
# 2. GET /maintenance/upcoming
# ─────────────────────────────────────────────────────────────────────────────


class TestUpcomingEndpoint(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.mod = _import_route_module()
        self.user = _make_user()

    async def test_upcoming_calculates_next_5_frequencies(self):
        """GET /upcoming → devuelve 5 items, uno por frequency."""
        db = _make_db(query_side_effect=[])  # no last_success_at

        result = await self.mod.list_upcoming(db=db, current_user=self.user)

        self.assertEqual(len(result), 5)
        frequencies = {item.frequency for item in result}
        self.assertEqual(frequencies, {"daily", "weekly", "monthly", "quarterly", "annual"})

        # Todos future
        now_local = datetime.now()
        for item in result:
            self.assertGreater(item.next_run_at, now_local,
                               f"{item.frequency}.next_run_at debe ser futuro")

    async def test_upcoming_marks_overdue_when_last_success_old(self):
        """Si last_success_at hace 50h, daily debe estar overdue."""
        old_utc = datetime.now(timezone.utc) - timedelta(hours=50)
        db = _make_db(query_side_effect=[
            {"frequency": "daily", "last_success_at": old_utc},
            {"frequency": "weekly", "last_success_at": datetime.now(timezone.utc) - timedelta(days=1)},
        ])

        result = await self.mod.list_upcoming(db=db, current_user=self.user)

        daily = next(i for i in result if i.frequency == "daily")
        weekly = next(i for i in result if i.frequency == "weekly")
        monthly = next(i for i in result if i.frequency == "monthly")

        self.assertTrue(daily.overdue, "daily debe estar overdue (50h > 26h)")
        self.assertFalse(weekly.overdue, "weekly NO overdue (1d < 8d)")
        self.assertTrue(monthly.overdue, "monthly overdue (sin last_success en mock)")


# ─────────────────────────────────────────────────────────────────────────────
# 3. POST /maintenance/run/{frequency}
# ─────────────────────────────────────────────────────────────────────────────


class TestRunEndpoint(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.mod = _import_route_module()

    async def test_run_executes_sp_for_valid_frequency(self):
        """POST /run/daily con admin → ejecuta EXEC dbo.sp_maint_daily."""
        admin = _make_user(security_level=5)
        db = _make_db(non_query_return=None)

        result = await self.mod.run_maintenance(
            frequency="daily", db=db, current_user=admin,
        )

        self.assertEqual(result.frequency, "daily")
        self.assertEqual(result.sp_name, "dbo.sp_maint_daily")
        self.assertEqual(result.triggered_by, admin["email"])

        # Verifica que execute_non_query fue invocado con EXEC dbo.sp_maint_daily
        db.execute_non_query.assert_called_once()
        sql = db.execute_non_query.call_args[0][0]
        self.assertIn("dbo.sp_maint_daily", sql)
        self.assertIn("EXEC", sql)

    async def test_run_rejects_invalid_frequency(self):
        """frequency='monthly_v2' → 400."""
        admin = _make_user(security_level=5)
        db = MagicMock()

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.run_maintenance(
                frequency="monthly_v2", db=db, current_user=admin,
            )

        self.assertEqual(ctx.exception.status_code, 400)
        db.execute_non_query.assert_not_called()

    async def test_run_propagates_500_on_sp_failure(self):
        """Si EXEC falla, devuelve 500 con detalle."""
        admin = _make_user(security_level=5)
        db = MagicMock()
        db.execute_non_query.side_effect = Exception("Timeout from SP")

        with self.assertRaises(HTTPException) as ctx:
            await self.mod.run_maintenance(
                frequency="weekly", db=db, current_user=admin,
            )

        self.assertEqual(ctx.exception.status_code, 500)
        self.assertIn("dbo.sp_maint_weekly", ctx.exception.detail)


# ─────────────────────────────────────────────────────────────────────────────
# 4. GET /maintenance/status
# ─────────────────────────────────────────────────────────────────────────────


class TestStatusEndpoint(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        self.mod = _import_route_module()
        self.user = _make_user()

    async def test_status_returns_latest_per_frequency(self):
        """GET /status → 5 items, uno por frequency."""
        now = datetime.now(timezone.utc)
        # Primera execute_query: ultimo intento por freq
        attempts = [
            {"frequency": "daily", "started_at": now, "success": True,
             "duration_ms": 1234, "error_message": None},
            {"frequency": "weekly", "started_at": now - timedelta(days=1), "success": False,
             "duration_ms": 5678, "error_message": "Timeout"},
        ]
        # Segunda execute_query: ultimo success por freq
        successes = [
            {"frequency": "daily", "last_success_at": now},
        ]
        db = _make_db(query_side_effect=[attempts, successes])

        result = await self.mod.get_status(db=db, current_user=self.user)

        self.assertEqual(len(result), 5)
        by_freq = {item.frequency: item for item in result}

        # daily: ultimo intento OK
        self.assertEqual(by_freq["daily"].last_run_at, now)
        self.assertTrue(by_freq["daily"].last_success)
        self.assertEqual(by_freq["daily"].last_duration_ms, 1234)

        # weekly: ultimo intento FAIL
        self.assertFalse(by_freq["weekly"].last_success)
        self.assertEqual(by_freq["weekly"].last_error_message, "Timeout")
        self.assertIsNone(by_freq["weekly"].last_success_at)

        # monthly/quarterly/annual: ningun intento → todo None
        self.assertIsNone(by_freq["monthly"].last_run_at)
        self.assertIsNone(by_freq["monthly"].last_success)

    async def test_status_uses_window_aggregation_query(self):
        """SQL ROW_NUMBER() para ultimo intento + MAX para ultimo success."""
        db = _make_db(query_side_effect=[[], []])

        result = await self.mod.get_status(db=db, current_user=self.user)

        self.assertEqual(len(result), 5)
        # Verifica que llamo 2 veces a execute_query
        self.assertEqual(db.execute_query.call_count, 2)
        attempt_sql = db.execute_query.call_args_list[0][0][0]
        success_sql = db.execute_query.call_args_list[1][0][0]
        self.assertIn("ROW_NUMBER", attempt_sql)
        self.assertIn("MAX(started_at)", success_sql)


# ─────────────────────────────────────────────────────────────────────────────
# 5. Constantes & router
# ─────────────────────────────────────────────────────────────────────────────


class TestMaintenanceConstants(unittest.TestCase):
    def setUp(self):
        self.mod = _import_route_module()

    def test_router_prefix_is_maintenance(self):
        self.assertEqual(self.mod.router.prefix, "/maintenance")

    def test_router_tags_include_maintenance(self):
        self.assertIn("Maintenance", self.mod.router.tags)


if __name__ == "__main__":
    unittest.main()
