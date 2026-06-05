"""
Tests unitarios para iatf_compliance_audit_worker (sin BD real).

Cobertura mínima exigida por el brief:
  1. test_worker_runs_all_compliance_invariants
     — Verifica que _check_all_inv ejecuta todas las INV compliance y
       captura violaciones cuando la verification_query devuelve >0.
  2. test_worker_skips_duplicate_action_items
     — Ejecuta dos ciclos consecutivos con misma violación; el segundo NO
       crea action_item duplicado (intra-día deduplicación).
  3. test_worker_escalates_after_3_consecutive_critical
     — Streak crítico 3 días → INSERT en dome_core.director_escalations.

Cobertura adicional:
  4. test_compute_risk_score_severity_weighting
  5. test_table_exists_fallback_when_missing
  6. test_worker_disabled_returns_immediately
  7. test_seconds_until_next_run_in_future
  8. test_run_one_cycle_with_no_violations
  9. test_generate_audit_report_fallback_to_dome_audit
 10. test_log_violations_inserts_per_violation
 11. test_coverage_degraded_escalation

Diseño:
  - unittest.mock para pyodbc.Connection / settings.
  - No requiere SQL Server.
  - IsolatedAsyncioTestCase para tests async (mismo patrón que
    test_audit_anomaly_worker.py).

Ejecutar:
  cd F:/PaverOS/GrupoPaver/core/backend
  python -m pytest tests/test_iatf_compliance_audit_worker.py -v
"""

from __future__ import annotations

import asyncio
import unittest
from datetime import date, timedelta
from unittest.mock import AsyncMock, MagicMock, patch

import pytest

from app.workers.iatf_compliance_audit_worker import (
    CRITICAL_STREAK_THRESHOLD_DAYS,
    EVENT_TYPE_REPORT,
    EVENT_TYPE_VIOLATION,
    IATF_INV_CODES_REQUIRED,
    PRIORITY_BY_SEVERITY,
    WORKER_NAME,
    _check_all_inv,
    _check_streak_failure,
    _compute_risk_score,
    _consecutive_critical_streak_days,
    _create_action_items,
    _fetch_compliance_invariants,
    _generate_audit_report,
    _log_violations,
    _maybe_escalate,
    _run_invariant,
    _run_one_cycle,
    _seconds_until_next_run,
    _table_exists,
    iatf_compliance_audit_worker_loop,
)


# ── Helpers ──────────────────────────────────────────────────────────────────


def _make_inv(
    code: str = "INV-IATF-R3-LOT-TRACE",
    severity: str = "high",
    query: str = "SELECT COUNT_BIG(*) FROM dummy",
    name: str | None = None,
) -> dict:
    return {
        "code": code,
        "name": name or f"INV {code}",
        "severity": severity,
        "verification_query": query,
    }


class _FakeCursor:
    """Cursor mock que devuelve rows preconfigurados por sql substring match."""

    def __init__(self, plan: dict[str, list]):
        """plan: dict de {substring_sql: list_of_row_tuples}.
        El primer substring que matchea define el resultado."""
        self._plan = plan
        self._rows: list = []
        self._row_idx = 0
        self.executed: list[tuple[str, tuple]] = []
        self.closed = False

    def execute(self, sql: str, params: tuple | None = None):
        self.executed.append((sql, params or ()))
        matched = None
        for key in self._plan:
            if key in sql:
                matched = key
                break
        self._rows = list(self._plan.get(matched, [])) if matched else []
        self._row_idx = 0
        return self

    def fetchone(self):
        if self._row_idx < len(self._rows):
            r = self._rows[self._row_idx]
            self._row_idx += 1
            return r
        return None

    def fetchall(self):
        out = self._rows[self._row_idx:]
        self._row_idx = len(self._rows)
        return out

    def close(self):
        self.closed = True


class _FakeConn:
    """Conexión mock que crea cursores con el mismo plan compartido."""

    def __init__(self, plan: dict[str, list]):
        self._plan = plan
        self.cursors: list[_FakeCursor] = []
        self.rolled_back = 0

    def cursor(self) -> _FakeCursor:
        c = _FakeCursor(self._plan)
        self.cursors.append(c)
        return c

    def rollback(self):
        self.rolled_back += 1

    def close(self):
        pass

    def all_executes(self) -> list[tuple[str, tuple]]:
        out: list[tuple[str, tuple]] = []
        for c in self.cursors:
            out.extend(c.executed)
        return out


# ════════════════════════════════════════════════════════════════════════════
# 1. test_worker_runs_all_compliance_invariants
# ════════════════════════════════════════════════════════════════════════════


class TestRunsAllComplianceInvariants(unittest.TestCase):
    """El worker debe ejecutar todas las INV compliance y capturar violaciones."""

    def test_check_all_inv_captures_violation_when_query_returns_positive(self):
        plan = {
            "FROM dbo.business_invariants": [
                (
                    "INV-IATF-R3-LOT-TRACE",
                    "IATF R3 - lot trace",
                    "high",
                    "SELECT COUNT_BIG(*) FROM maintenance.spare_part_lot_traceability "
                    "WHERE production_lot IS NULL",
                ),
                (
                    "INV-IATF-R9-ENG-SIGNOFF",
                    "IATF R9 - engineering signoff",
                    "critical",
                    "SELECT COUNT_BIG(*) FROM engineering.signoffs WHERE signed_at IS NULL",
                ),
            ],
            # cada verification_query devuelve N violaciones
            "production_lot IS NULL": [(5,)],
            "signed_at IS NULL": [(2,)],
        }
        conn = _FakeConn(plan)

        violations, total_checked, errored = _check_all_inv(conn)

        self.assertEqual(total_checked, 2)
        self.assertEqual(errored, 0)
        self.assertEqual(len(violations), 2)
        codes = {v["code"] for v in violations}
        self.assertIn("INV-IATF-R3-LOT-TRACE", codes)
        self.assertIn("INV-IATF-R9-ENG-SIGNOFF", codes)

        v_r3 = next(v for v in violations if v["code"] == "INV-IATF-R3-LOT-TRACE")
        self.assertEqual(v_r3["violations_count"], 5)
        self.assertEqual(v_r3["severity"], "high")

        v_r9 = next(v for v in violations if v["code"] == "INV-IATF-R9-ENG-SIGNOFF")
        self.assertEqual(v_r9["violations_count"], 2)
        self.assertEqual(v_r9["severity"], "critical")

    def test_check_all_inv_returns_no_violations_when_query_returns_zero(self):
        plan = {
            "FROM dbo.business_invariants": [
                (
                    "INV-IATF-R3-LOT-TRACE", "IATF R3", "high",
                    "SELECT COUNT_BIG(*) FROM dummy",
                ),
            ],
            "FROM dummy": [(0,)],
        }
        conn = _FakeConn(plan)
        violations, total, errored = _check_all_inv(conn)
        self.assertEqual(violations, [])
        self.assertEqual(total, 1)
        self.assertEqual(errored, 0)

    def test_check_all_inv_counts_errored_separately(self):
        """Si la verification_query falla, no se cuenta como violación
        pero sí como errored (degrada coverage)."""
        class _CursorThatFailsOnDummy(_FakeCursor):
            def execute(self, sql: str, params=None):
                self.executed.append((sql, params or ()))
                if "FROM broken_table" in sql:
                    raise Exception("Invalid object name 'broken_table'")
                # business_invariants devuelve catálogo OK
                if "FROM dbo.business_invariants" in sql:
                    self._rows = [(
                        "INV-IATF-R3-LOT-TRACE", "IATF R3", "high",
                        "SELECT COUNT_BIG(*) FROM broken_table",
                    )]
                    self._row_idx = 0
                return self

        class _ConnErr(_FakeConn):
            def cursor(self) -> _FakeCursor:
                c = _CursorThatFailsOnDummy({})
                self.cursors.append(c)
                return c

        conn = _ConnErr({})
        violations, total, errored = _check_all_inv(conn)

        self.assertEqual(violations, [])
        self.assertEqual(total, 0)
        self.assertEqual(errored, 1)

    def test_run_invariant_returns_none_on_query_error(self):
        class _CursorBoom(_FakeCursor):
            def execute(self, sql: str, params=None):
                raise Exception("syntax error")

        class _ConnBoom(_FakeConn):
            def cursor(self):
                c = _CursorBoom({})
                self.cursors.append(c)
                return c

        conn = _ConnBoom({})
        result = _run_invariant(conn, _make_inv(query="bad sql"))
        self.assertIsNone(result)
        self.assertGreater(conn.rolled_back, 0)

    def test_run_invariant_returns_zero_on_null(self):
        plan = {"SELECT": [(None,)]}
        conn = _FakeConn(plan)
        result = _run_invariant(conn, _make_inv())
        self.assertEqual(result, 0)

    def test_iatf_required_codes_constant_present(self):
        """Verifica que las 5 INV IATF del brief están en el constant."""
        required = {
            "INV-IATF-R3-LOT-TRACE",
            "INV-IATF-R9-ENG-SIGNOFF",
            "INV-IATF-R13-PPAP-RETENTION",
            "INV-IATF-R14-RUN-AT-RATE",
            "INV-IATF-R18-8D-SPARE-LINK",
        }
        self.assertEqual(set(IATF_INV_CODES_REQUIRED), required)


# ════════════════════════════════════════════════════════════════════════════
# 2. test_worker_skips_duplicate_action_items
# ════════════════════════════════════════════════════════════════════════════


class TestSkipsDuplicateActionItems(unittest.TestCase):
    """Run worker 2 veces consecutivas — no se crean duplicados intra-día."""

    def test_create_action_items_skips_when_already_open_today(self):
        """Segunda ejecución consecutiva no inserta nuevo action_item."""
        first_open = [False]  # primera vez no existe, segunda vez sí

        class _C(_FakeCursor):
            def execute(self, sql, params=None):
                self.executed.append((sql, params or ()))
                # _action_item_already_open_today
                if "FROM knowledge.action_items" in sql and "status IN ('open'" in sql:
                    self._rows = [(1,)] if first_open[0] else []
                    self._row_idx = 0
                # _table_exists
                elif "FROM sys.tables" in sql:
                    self._rows = [(1,)]
                    self._row_idx = 0
                # INSERT
                elif "INSERT INTO knowledge.action_items" in sql:
                    first_open[0] = True  # ya existe a partir de ahora
                    self._rows = []
                    self._row_idx = 0
                else:
                    self._rows = []
                    self._row_idx = 0
                return self

        class _Conn(_FakeConn):
            def cursor(self):
                c = _C({})
                self.cursors.append(c)
                return c

        violations = [{
            "code": "INV-IATF-R3-LOT-TRACE",
            "name": "IATF R3",
            "severity": "high",
            "violations_count": 5,
        }]
        company_id = "11111111-1111-1111-1111-111111111111"
        director_id = "22222222-2222-2222-2222-222222222222"

        conn1 = _Conn({})
        created1 = _create_action_items(
            conn1, violations, company_id, director_id,
        )
        self.assertEqual(created1, 1, "Primera ejecución debe insertar 1")

        # Segunda ejecución con el mismo conn (estado first_open=True)
        created2 = _create_action_items(
            conn1, violations, company_id, director_id,
        )
        self.assertEqual(created2, 0, "Segunda ejecución no debe duplicar")

    def test_create_action_items_returns_zero_when_no_violations(self):
        conn = _FakeConn({})
        n = _create_action_items(
            conn, [], "cid", "did",
        )
        self.assertEqual(n, 0)

    def test_create_action_items_skips_when_table_missing(self):
        plan = {"FROM sys.tables": []}  # action_items NO existe
        conn = _FakeConn(plan)
        violations = [{
            "code": "X", "name": "X", "severity": "low",
            "violations_count": 1,
        }]
        n = _create_action_items(conn, violations, "cid", "did")
        self.assertEqual(n, 0)

    def test_create_action_items_skips_when_no_company_id(self):
        plan = {"FROM sys.tables": [(1,)]}
        conn = _FakeConn(plan)
        violations = [{"code": "X", "name": "X", "severity": "low",
                        "violations_count": 1}]
        n = _create_action_items(conn, violations, None, "did")
        self.assertEqual(n, 0)


# ════════════════════════════════════════════════════════════════════════════
# 3. test_worker_escalates_after_3_consecutive_critical
# ════════════════════════════════════════════════════════════════════════════


class TestEscalatesAfterThreeConsecutiveCritical(unittest.TestCase):
    """Si severity=critical y streak >= 3 días → INSERT en director_escalations."""

    def test_maybe_escalate_inserts_when_streak_meets_threshold(self):
        # streak fake = 3 días, no hay escalation abierta previa
        today = date.today()
        days_log = [
            (today,),
            (today - timedelta(days=1),),
            (today - timedelta(days=2),),
        ]

        class _C(_FakeCursor):
            def execute(self, sql, params=None):
                self.executed.append((sql, params or ()))
                # _table_exists (dome_audit.audit_log)
                if "FROM sys.tables" in sql:
                    self._rows = [(1,)]
                # _consecutive_critical_streak_days — query DISTINCT CAST
                elif "DISTINCT CAST(operation_timestamp AS DATE)" in sql:
                    self._rows = days_log
                # _escalation_already_open
                elif "FROM dome_core.director_escalations" in sql and "resolved_at_utc IS NULL" in sql:
                    self._rows = []  # no abierta
                # INSERT director_escalations
                elif "INSERT INTO dome_core.director_escalations" in sql:
                    self._rows = []
                # INSERT dome_audit.audit_log
                elif "INSERT INTO dome_audit.audit_log" in sql:
                    self._rows = []
                else:
                    self._rows = []
                self._row_idx = 0
                return self

        class _Conn(_FakeConn):
            def cursor(self):
                c = _C({})
                self.cursors.append(c)
                return c

        conn = _Conn({})
        violations = [{
            "code": "INV-IATF-R9-ENG-SIGNOFF",
            "name": "IATF R9",
            "severity": "critical",
            "violations_count": 2,
        }]
        n = _maybe_escalate(
            conn, violations, "11111111-1111-1111-1111-111111111111",
        )
        self.assertEqual(n, 1, "Debe insertar 1 escalation")
        # Verificar que se hizo el INSERT en director_escalations
        inserts = [e for e in conn.all_executes()
                    if "INSERT INTO dome_core.director_escalations" in e[0]]
        self.assertGreaterEqual(len(inserts), 1)

    def test_maybe_escalate_skips_when_streak_below_threshold(self):
        # streak = 1 día solo (hoy)
        today = date.today()

        class _C(_FakeCursor):
            def execute(self, sql, params=None):
                self.executed.append((sql, params or ()))
                if "FROM sys.tables" in sql:
                    self._rows = [(1,)]
                elif "DISTINCT CAST(operation_timestamp AS DATE)" in sql:
                    self._rows = [(today,)]
                elif "FROM dome_core.director_escalations" in sql:
                    self._rows = []
                else:
                    self._rows = []
                self._row_idx = 0
                return self

        class _Conn(_FakeConn):
            def cursor(self):
                c = _C({})
                self.cursors.append(c)
                return c

        conn = _Conn({})
        violations = [{
            "code": "INV-IATF-R9-ENG-SIGNOFF",
            "name": "IATF R9",
            "severity": "critical",
            "violations_count": 2,
        }]
        n = _maybe_escalate(conn, violations, "cid")
        self.assertEqual(n, 0)
        # No debe haber INSERT en director_escalations
        inserts = [e for e in conn.all_executes()
                    if "INSERT INTO dome_core.director_escalations" in e[0]]
        self.assertEqual(len(inserts), 0)

    def test_maybe_escalate_skips_when_severity_not_critical(self):
        conn = _FakeConn({"FROM sys.tables": [(1,)]})
        violations = [{
            "code": "INV-IATF-R3-LOT-TRACE",
            "name": "IATF R3",
            "severity": "high",  # NO critical
            "violations_count": 5,
        }]
        n = _maybe_escalate(conn, violations, "cid")
        self.assertEqual(n, 0)

    def test_maybe_escalate_skips_when_already_escalated(self):
        today = date.today()

        class _C(_FakeCursor):
            def execute(self, sql, params=None):
                self.executed.append((sql, params or ()))
                if "FROM sys.tables" in sql:
                    self._rows = [(1,)]
                elif "DISTINCT CAST(operation_timestamp AS DATE)" in sql:
                    self._rows = [
                        (today,), (today - timedelta(days=1),),
                        (today - timedelta(days=2),),
                    ]
                elif "FROM dome_core.director_escalations" in sql:
                    self._rows = [(1,)]  # YA escalada
                else:
                    self._rows = []
                self._row_idx = 0
                return self

        class _Conn(_FakeConn):
            def cursor(self):
                c = _C({})
                self.cursors.append(c)
                return c

        conn = _Conn({})
        violations = [{
            "code": "INV-IATF-R9-ENG-SIGNOFF",
            "name": "IATF R9",
            "severity": "critical",
            "violations_count": 2,
        }]
        n = _maybe_escalate(conn, violations, "cid")
        self.assertEqual(n, 0, "No debe escalar si ya hay open")

    def test_consecutive_critical_streak_threshold_is_three(self):
        """Verifica que el threshold del brief (3 días) es el default."""
        self.assertEqual(CRITICAL_STREAK_THRESHOLD_DAYS, 3)


# ════════════════════════════════════════════════════════════════════════════
# 4. Risk score severity weighting
# ════════════════════════════════════════════════════════════════════════════


class TestRiskScore(unittest.TestCase):

    def test_zero_violations_returns_zero(self):
        self.assertEqual(_compute_risk_score([], 10), 0.0)

    def test_zero_total_checked_returns_zero(self):
        violations = [{"severity": "critical", "violations_count": 1}]
        self.assertEqual(_compute_risk_score(violations, 0), 0.0)

    def test_critical_weighted_more_than_low(self):
        critical = _compute_risk_score(
            [{"severity": "critical", "violations_count": 1}], 1,
        )
        low = _compute_risk_score(
            [{"severity": "low", "violations_count": 1}], 1,
        )
        self.assertGreater(critical, low)

    def test_score_capped_at_100(self):
        violations = [{"severity": "critical", "violations_count": 1}] * 100
        score = _compute_risk_score(violations, 1)
        self.assertLessEqual(score, 100.0)
        self.assertEqual(score, 100.0)


# ════════════════════════════════════════════════════════════════════════════
# 5. table_exists fallback
# ════════════════════════════════════════════════════════════════════════════


class TestTableExists(unittest.TestCase):

    def test_returns_true_when_table_present(self):
        conn = _FakeConn({"FROM sys.tables": [(1,)]})
        self.assertTrue(_table_exists(conn, "compliance", "audit_reports"))

    def test_returns_false_when_table_missing(self):
        conn = _FakeConn({"FROM sys.tables": []})
        self.assertFalse(_table_exists(conn, "compliance", "audit_reports"))

    def test_returns_false_when_query_errors(self):
        class _CB(_FakeCursor):
            def execute(self, sql, params=None):
                raise Exception("schema not found")

        class _ConnB(_FakeConn):
            def cursor(self):
                c = _CB({})
                self.cursors.append(c)
                return c

        self.assertFalse(_table_exists(_ConnB({}), "x", "y"))


# ════════════════════════════════════════════════════════════════════════════
# 6. Worker disabled returns immediately
# ════════════════════════════════════════════════════════════════════════════


class TestWorkerDisabled(unittest.IsolatedAsyncioTestCase):

    async def test_disabled_returns_immediately(self):
        with patch(
            "app.workers.iatf_compliance_audit_worker.IATF_COMPLIANCE_WORKER_ENABLED",
            False,
        ):
            with patch(
                "app.workers.iatf_compliance_audit_worker._run_one_cycle"
            ) as mock_cycle:
                await iatf_compliance_audit_worker_loop()
                mock_cycle.assert_not_called()


# ════════════════════════════════════════════════════════════════════════════
# 7. seconds_until_next_run in the future
# ════════════════════════════════════════════════════════════════════════════


class TestSecondsUntilNextRun(unittest.TestCase):

    def test_returns_positive_value(self):
        s = _seconds_until_next_run()
        self.assertGreater(s, 0)
        # Como mucho 24h
        self.assertLessEqual(s, 86400.0)


# ════════════════════════════════════════════════════════════════════════════
# 8. _run_one_cycle with no violations
# ════════════════════════════════════════════════════════════════════════════


class TestRunOneCycleNoViolations(unittest.TestCase):

    def test_run_one_cycle_returns_zero_violations(self):
        # Mock conexión y todos los helpers
        with patch(
            "app.workers.iatf_compliance_audit_worker._get_worker_connection",
        ) as mock_conn:
            mock_conn.return_value = MagicMock()
            with patch(
                "app.workers.iatf_compliance_audit_worker._resolve_company_id",
                return_value="cid",
            ):
                with patch(
                    "app.workers.iatf_compliance_audit_worker._resolve_director_staff_id",
                    return_value="did",
                ):
                    with patch(
                        "app.workers.iatf_compliance_audit_worker._check_all_inv",
                        return_value=([], 10, 0),
                    ):
                        with patch(
                            "app.workers.iatf_compliance_audit_worker._generate_audit_report",
                            return_value=True,
                        ):
                            with patch(
                                "app.workers.iatf_compliance_audit_worker._check_streak_failure",
                                return_value=False,
                            ):
                                summary = _run_one_cycle()

        self.assertEqual(summary["violations"], 0)
        self.assertEqual(summary["checked"], 10)
        self.assertEqual(summary["errored"], 0)
        self.assertEqual(summary["action_items_created"], 0)
        self.assertEqual(summary["escalations"], 0)
        self.assertTrue(summary["report_persisted"])

    def test_run_one_cycle_with_violations_invokes_helpers(self):
        violations = [{
            "code": "INV-IATF-R3-LOT-TRACE",
            "name": "x", "severity": "high", "violations_count": 5,
        }]
        with patch(
            "app.workers.iatf_compliance_audit_worker._get_worker_connection",
        ) as mock_conn:
            mock_conn.return_value = MagicMock()
            with patch(
                "app.workers.iatf_compliance_audit_worker._resolve_company_id",
                return_value="cid",
            ):
                with patch(
                    "app.workers.iatf_compliance_audit_worker._resolve_director_staff_id",
                    return_value="did",
                ):
                    with patch(
                        "app.workers.iatf_compliance_audit_worker._check_all_inv",
                        return_value=(violations, 5, 0),
                    ):
                        with patch(
                            "app.workers.iatf_compliance_audit_worker._log_violations",
                        ) as mlog:
                            with patch(
                                "app.workers.iatf_compliance_audit_worker._create_action_items",
                                return_value=1,
                            ):
                                with patch(
                                    "app.workers.iatf_compliance_audit_worker._maybe_escalate",
                                    return_value=0,
                                ):
                                    with patch(
                                        "app.workers.iatf_compliance_audit_worker._generate_audit_report",
                                        return_value=False,
                                    ):
                                        with patch(
                                            "app.workers.iatf_compliance_audit_worker._check_streak_failure",
                                            return_value=False,
                                        ):
                                            summary = _run_one_cycle()

        self.assertEqual(summary["violations"], 1)
        self.assertEqual(summary["action_items_created"], 1)
        mlog.assert_called_once()


# ════════════════════════════════════════════════════════════════════════════
# 9. generate_audit_report fallback
# ════════════════════════════════════════════════════════════════════════════


class TestGenerateAuditReportFallback(unittest.TestCase):

    def test_falls_back_to_dome_audit_log_when_table_missing(self):
        """compliance.audit_reports NO existe pero dome_audit.audit_log sí.
        Debe registrar reporte en log y retornar False (no canonical persist)."""
        inserts: list[str] = []

        class _C(_FakeCursor):
            def execute(self, sql, params=None):
                self.executed.append((sql, params or ()))
                if "FROM sys.tables" in sql:
                    # compliance.audit_reports NO existe, dome_audit.audit_log SÍ
                    if params and params[0] == "compliance":
                        self._rows = []
                    else:
                        self._rows = [(1,)]
                elif "INSERT INTO dome_audit.audit_log" in sql:
                    inserts.append(sql)
                    self._rows = []
                else:
                    self._rows = []
                self._row_idx = 0
                return self

        class _Conn(_FakeConn):
            def cursor(self):
                c = _C({})
                self.cursors.append(c)
                return c

        conn = _Conn({})
        violations = [{
            "code": "INV-IATF-R3-LOT-TRACE",
            "name": "x", "severity": "high", "violations_count": 3,
        }]
        persisted = _generate_audit_report(conn, violations, 10, 0, "cid")
        self.assertFalse(persisted, "audit_reports no existe — fallback")
        self.assertGreater(len(inserts), 0, "Debe haber INSERT en dome_audit.audit_log")

    def test_persists_to_compliance_audit_reports_when_table_exists(self):
        """compliance.audit_reports existe → persiste estructurado."""
        events: list[str] = []

        class _C(_FakeCursor):
            def execute(self, sql, params=None):
                self.executed.append((sql, params or ()))
                if "FROM sys.tables" in sql:
                    # ambas tablas existen
                    self._rows = [(1,)]
                elif "FROM compliance.audit_reports" in sql and "report_date" in sql:
                    self._rows = []  # NO report hoy aún
                elif "INSERT INTO compliance.audit_reports" in sql:
                    events.append(sql)
                    self._rows = []
                else:
                    self._rows = []
                self._row_idx = 0
                return self

        class _Conn(_FakeConn):
            def cursor(self):
                c = _C({})
                self.cursors.append(c)
                return c

        conn = _Conn({})
        persisted = _generate_audit_report(conn, [], 5, 0, "cid")
        self.assertTrue(persisted)
        self.assertEqual(len(events), 1)


# ════════════════════════════════════════════════════════════════════════════
# 10. log_violations inserts per violation
# ════════════════════════════════════════════════════════════════════════════


class TestLogViolations(unittest.TestCase):

    def test_logs_one_row_per_violation(self):
        inserts: list[tuple] = []

        class _C(_FakeCursor):
            def execute(self, sql, params=None):
                self.executed.append((sql, params or ()))
                if "FROM sys.tables" in sql:
                    self._rows = [(1,)]
                elif "INSERT INTO dome_audit.audit_log" in sql:
                    inserts.append(params or ())
                    self._rows = []
                else:
                    self._rows = []
                self._row_idx = 0
                return self

        class _Conn(_FakeConn):
            def cursor(self):
                c = _C({})
                self.cursors.append(c)
                return c

        conn = _Conn({})
        violations = [
            {"code": "A", "name": "a", "severity": "high", "violations_count": 1},
            {"code": "B", "name": "b", "severity": "low", "violations_count": 2},
            {"code": "C", "name": "c", "severity": "critical", "violations_count": 7},
        ]
        _log_violations(conn, violations)
        self.assertEqual(len(inserts), 3)
        # Cada INSERT debe llevar el event_type correcto
        for params in inserts:
            self.assertEqual(params[1], EVENT_TYPE_VIOLATION)

    def test_skips_when_audit_log_table_missing(self):
        conn = _FakeConn({"FROM sys.tables": []})
        violations = [
            {"code": "A", "name": "a", "severity": "high", "violations_count": 1},
        ]
        _log_violations(conn, violations)
        # Solo el SELECT FROM sys.tables debió ejecutarse
        inserts = [e for e in conn.all_executes()
                    if "INSERT INTO dome_audit.audit_log" in e[0]]
        self.assertEqual(len(inserts), 0)

    def test_does_nothing_when_no_violations(self):
        conn = _FakeConn({})
        _log_violations(conn, [])
        self.assertEqual(len(conn.cursors), 0)


# ════════════════════════════════════════════════════════════════════════════
# 11. Coverage degraded escalation (7 días <100%)
# ════════════════════════════════════════════════════════════════════════════


class TestCoverageDegradedEscalation(unittest.TestCase):

    def test_escalates_when_seven_days_below_100(self):
        rows_7 = [(date.today() - timedelta(days=i), 80.0) for i in range(7)]

        class _C(_FakeCursor):
            def execute(self, sql, params=None):
                self.executed.append((sql, params or ()))
                if "FROM sys.tables" in sql:
                    self._rows = [(1,)]
                elif "FROM compliance.audit_reports" in sql and "ORDER BY report_date DESC" in sql:
                    self._rows = rows_7
                elif "FROM dome_core.director_escalations" in sql and "IATF_COVERAGE_DEGRADED" in sql:
                    self._rows = []
                elif "INSERT INTO dome_core.director_escalations" in sql:
                    self._rows = []
                else:
                    self._rows = []
                self._row_idx = 0
                return self

        class _Conn(_FakeConn):
            def cursor(self):
                c = _C({})
                self.cursors.append(c)
                return c

        conn = _Conn({})
        result = _check_streak_failure(conn, "cid")
        self.assertTrue(result)
        inserts = [e for e in conn.all_executes()
                    if "INSERT INTO dome_core.director_escalations" in e[0]]
        self.assertGreaterEqual(len(inserts), 1)

    def test_does_not_escalate_when_one_day_at_100(self):
        rows_7 = [(date.today() - timedelta(days=i), 80.0) for i in range(6)]
        rows_7.append((date.today() - timedelta(days=6), 100.0))  # un día 100%

        class _C(_FakeCursor):
            def execute(self, sql, params=None):
                self.executed.append((sql, params or ()))
                if "FROM sys.tables" in sql:
                    self._rows = [(1,)]
                elif "FROM compliance.audit_reports" in sql and "ORDER BY report_date DESC" in sql:
                    self._rows = rows_7
                elif "FROM dome_core.director_escalations" in sql:
                    self._rows = []
                else:
                    self._rows = []
                self._row_idx = 0
                return self

        class _Conn(_FakeConn):
            def cursor(self):
                c = _C({})
                self.cursors.append(c)
                return c

        conn = _Conn({})
        result = _check_streak_failure(conn, "cid")
        self.assertFalse(result)


# ════════════════════════════════════════════════════════════════════════════
# Smoke: priority mapping
# ════════════════════════════════════════════════════════════════════════════


class TestPriorityMapping(unittest.TestCase):

    def test_priority_by_severity_complete(self):
        self.assertEqual(PRIORITY_BY_SEVERITY["critical"], "P0")
        self.assertEqual(PRIORITY_BY_SEVERITY["high"], "P1")
        self.assertEqual(PRIORITY_BY_SEVERITY["medium"], "P2")
        self.assertEqual(PRIORITY_BY_SEVERITY["low"], "P3")


# ════════════════════════════════════════════════════════════════════════════
# Smoke: verificación manual (no automatizada)
# ════════════════════════════════════════════════════════════════════════════
#
# Para verificar contra BD real (Director ejecuta):
#
#   1. Pre-condición:
#      SELECT COUNT(*) FROM dbo.business_invariants
#       WHERE category = 'compliance' AND is_active = 1;
#      -- Esperado: ≥5 (las 5 INV IATF V681-V685 + cualquier compliance previa)
#
#   2. Activar en .env (default true):
#      IATF_COMPLIANCE_WORKER_ENABLED=true
#      IATF_COMPLIANCE_HOUR_UTC=2
#
#   3. Reiniciar backend; log esperado:
#      "Worker [iatf_compliance_audit] iniciado (lider pid=NNN)."
#      "iatf_compliance_audit_worker iniciado — schedule diario 02:00 UTC."
#
#   4. Forzar ciclo inmediato (debugging):
#      Ajustar IATF_COMPLIANCE_HOUR_UTC al próximo minuto, esperar.
#      Verificar:
#        SELECT COUNT(*) FROM dome_audit.audit_log
#         WHERE operation = 'iatf.compliance.violation'
#           AND operation_timestamp > DATEADD(MINUTE, -10, SYSUTCDATETIME());
#        SELECT TOP 10 * FROM knowledge.action_items
#         WHERE created_by = 'iatf_compliance_audit_worker'
#         ORDER BY created_at DESC;
#
#   5. Si compliance.audit_reports existe (V686+):
#        SELECT * FROM compliance.audit_reports
#         WHERE report_date = CAST(SYSUTCDATETIME() AS DATE);
#
# ════════════════════════════════════════════════════════════════════════════


if __name__ == "__main__":
    unittest.main(verbosity=2)
