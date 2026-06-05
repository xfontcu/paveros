"""
Tests unitarios para los 3 workers analíticos creados 2026-05-30:
  - epi_expiry_notifier  (V594 ISO 45001)
  - calibration_scheduler (V593 ISO 17025)
  - bcp_health_monitor   (V590 ISO 22301)

Cobertura:
  - Deduplicación: no crea action_item si ya hay abierto para mismo recurso
  - Priority mapping: alert_level → priority correcta
  - Supervisor lookup: usa supervisor_staff_id si existe
  - BCP threshold: max(min_stock, lead_time × consumo_diario × 1.5)
  - BCP alerta solo si stock < threshold
  - Calibration OVERDUE marca available_for_production = 0

Diseño:
  - unittest.mock para db.execute_query y db.execute_non_query
  - Sin BD real, sin asyncio loop
  - Funciones síncronas internas testeadas directamente

Ejecutar:
  cd F:/PaverOS/backend
  python -m pytest tests/test_analytics_workers.py -v
"""

import unittest
from unittest.mock import patch, MagicMock


# ════════════════════════════════════════════════════════════════════════════
# epi_expiry_notifier
# ════════════════════════════════════════════════════════════════════════════

class TestEpiExpiryNotifier(unittest.TestCase):

    def setUp(self):
        from app.workers import epi_expiry_notifier
        self.mod = epi_expiry_notifier

    @patch("app.workers.epi_expiry_notifier.db")
    def test_priority_mapping(self, mock_db):
        self.assertEqual(self.mod.PRIORITY_BY_ALERT["EXPIRED"], "P0")
        self.assertEqual(self.mod.PRIORITY_BY_ALERT["EXPIRES_7D"], "P1")
        self.assertEqual(self.mod.PRIORITY_BY_ALERT["EXPIRES_30D"], "P2")
        self.assertEqual(self.mod.PRIORITY_BY_ALERT["NO_EXPIRY_SET"], "P3")

    @patch("app.workers.epi_expiry_notifier.db")
    def test_deduplication_skips_when_already_open(self, mock_db):
        # Vista devuelve 1 alerta
        mock_db.execute_query.side_effect = [
            [{"delivery_id": "d1", "staff_id": "s1", "epi_id": "e1",
              "epi_code": "E001", "epi_name": "Casco", "category": "head",
              "batch_number": "B1", "en_norm": "EN 397", "delivered_at": "2026-01-01",
              "expiry_date": "2026-06-01", "days_to_expiry": 5,
              "alert_level": "EXPIRES_7D"}],
            [{"x": 1}],  # action_item ya existe
        ]
        created = self.mod._process_epi_alerts()
        self.assertEqual(created, 0)
        mock_db.execute_non_query.assert_not_called()

    @patch("app.workers.epi_expiry_notifier.db")
    def test_creates_action_item_when_new(self, mock_db):
        mock_db.execute_query.side_effect = [
            # _fetch_alerts
            [{"delivery_id": "d1", "staff_id": "s1", "epi_id": "e1",
              "epi_code": "E001", "epi_name": "Casco", "category": "head",
              "batch_number": "B1", "en_norm": "EN 397", "delivered_at": "2026-01-01",
              "expiry_date": "2026-06-01", "days_to_expiry": 5,
              "alert_level": "EXPIRES_7D"}],
            [],  # _action_item_already_open returns no rows
            # _resolve_supervisor_staff_id
            [{"supervisor_staff_id": "sup1"}],
        ]
        created = self.mod._process_epi_alerts()
        self.assertEqual(created, 1)
        mock_db.execute_non_query.assert_called_once()

    @patch("app.workers.epi_expiry_notifier.db")
    def test_fallback_to_staff_when_no_supervisor(self, mock_db):
        mock_db.execute_query.side_effect = [
            [{"delivery_id": "d2", "staff_id": "s2", "epi_id": "e2",
              "epi_code": "E2", "epi_name": "Guantes", "category": "hand",
              "batch_number": None, "en_norm": None,
              "delivered_at": None, "expiry_date": "2026-05-25",
              "days_to_expiry": -5, "alert_level": "EXPIRED"}],
            [],
            [],  # supervisor lookup returns nothing
        ]
        created = self.mod._process_epi_alerts()
        self.assertEqual(created, 1)
        # action_item insert con assigned_to_staff_id = staff_id (fallback)
        call_args = mock_db.execute_non_query.call_args
        assigned_to = call_args[0][1][3]  # 4th positional param
        self.assertEqual(assigned_to, "s2")


# ════════════════════════════════════════════════════════════════════════════
# calibration_scheduler
# ════════════════════════════════════════════════════════════════════════════

class TestCalibrationScheduler(unittest.TestCase):

    def setUp(self):
        from app.workers import calibration_scheduler
        self.mod = calibration_scheduler

    @patch("app.workers.calibration_scheduler.db")
    def test_priority_mapping(self, mock_db):
        self.assertEqual(self.mod.PRIORITY_BY_STATUS["OVERDUE"], "P0")
        self.assertEqual(self.mod.PRIORITY_BY_STATUS["DUE_7D"], "P1")
        self.assertEqual(self.mod.PRIORITY_BY_STATUS["DUE_30D"], "P2")
        self.assertEqual(self.mod.PRIORITY_BY_STATUS["NEVER_CALIBRATED"], "P2")
        self.assertEqual(self.mod.PRIORITY_BY_STATUS["INTERVAL_UNDEFINED"], "P3")

    @patch("app.workers.calibration_scheduler.db")
    def test_overdue_marks_not_available_for_production(self, mock_db):
        mock_db.execute_query.side_effect = [
            # _fetch_calibration_alerts
            [{"instrument_id": "i1", "instrument_code": "CAL-001",
              "description": "Calibre digital", "instrument_type": "calibre",
              "manufacturer": "Mitutoyo", "model": "M1", "serial_number": "S1",
              "last_calibration_date": "2025-01-01",
              "next_calibration_due": "2026-01-01",
              "certificate_number": "C1", "msa_gage_rr_pct": 7.5,
              "msa_verdict": "ACCEPTABLE",
              "iso17025_status": "OVERDUE", "days_to_due": -150,
              "company_id": "c1"}],
            # _resolve_metrology_team_lead (called BEFORE loop)
            [{"staff_id": "metrology_lead"}],
            # _action_item_already_open
            [],
        ]
        created = self.mod._process_calibration_alerts()
        self.assertEqual(created, 1)
        # Debe haber 2 execute_non_query: INSERT action_item + UPDATE instrument
        self.assertEqual(mock_db.execute_non_query.call_count, 2)

    @patch("app.workers.calibration_scheduler.db")
    def test_due_30d_does_not_mark_not_available(self, mock_db):
        mock_db.execute_query.side_effect = [
            # _fetch_calibration_alerts
            [{"instrument_id": "i2", "instrument_code": "CAL-002",
              "description": "Micrómetro", "instrument_type": "micrometro",
              "manufacturer": "X", "model": "M2", "serial_number": "S2",
              "last_calibration_date": None, "next_calibration_due": "2026-06-15",
              "certificate_number": None, "msa_gage_rr_pct": None,
              "msa_verdict": None,
              "iso17025_status": "DUE_30D", "days_to_due": 16,
              "company_id": "c1"}],
            # _resolve_metrology_team_lead (BEFORE loop)
            [{"staff_id": "ml"}],
            # _action_item_already_open
            [],
        ]
        created = self.mod._process_calibration_alerts()
        self.assertEqual(created, 1)
        # Solo 1 execute_non_query (INSERT action_item, sin UPDATE)
        self.assertEqual(mock_db.execute_non_query.call_count, 1)


# ════════════════════════════════════════════════════════════════════════════
# bcp_health_monitor
# ════════════════════════════════════════════════════════════════════════════

class TestBcpHealthMonitor(unittest.TestCase):

    def setUp(self):
        from app.workers import bcp_health_monitor
        self.mod = bcp_health_monitor

    @patch("app.workers.bcp_health_monitor.db")
    def test_threshold_calculation_max_of_min_stock_and_safety(self, mock_db):
        # min_stock_level = 100, lead_time = 30, daily = 5 → safety = 30*5*1.5 = 225
        # threshold = max(100, 225) = 225
        # stock actual = 200 → debe alertar (200 < 225)
        mock_db.execute_query.side_effect = [
            # _fetch_critical_components
            [{"component_id": "c1", "die_id": "d1", "die_number": "D-001",
              "position_code": "POS01", "component_category": "die",
              "wear_class": "A", "min_stock_level": 100,
              "supplier_id": "sup1", "supplier_name": "ACME", "lead_time_days": 30,
              "avg_lead_deviation_days": 2,
              "bcp_risk_level": "HIGH", "bcp_continuity_status": "MEDIUM_LEAD",
              "company_id": "comp1"}],
            # _resolve_purchasing_lead
            [{"staff_id": "purch_lead"}],
            # _action_item_already_open
            [],
            # _current_stock
            [{"current_stock": 200}],
            # _daily_consumption_12m
            [{"daily_avg": 5.0}],
        ]
        created = self.mod._process_bcp_alerts()
        self.assertEqual(created, 1)

    @patch("app.workers.bcp_health_monitor.db")
    def test_no_alert_when_stock_above_threshold(self, mock_db):
        # min_stock = 100, lead = 30, daily = 5 → threshold = 225
        # stock actual = 500 (>225) → NO alerta
        mock_db.execute_query.side_effect = [
            [{"component_id": "c2", "die_id": "d2", "die_number": "D-002",
              "position_code": "POS02", "component_category": "die",
              "wear_class": "A", "min_stock_level": 100,
              "supplier_id": "sup1", "supplier_name": "ACME", "lead_time_days": 30,
              "avg_lead_deviation_days": 2,
              "bcp_risk_level": "HIGH", "bcp_continuity_status": "MEDIUM_LEAD",
              "company_id": "comp1"}],
            [{"staff_id": "purch_lead"}],
            [],
            [{"current_stock": 500}],
            [{"daily_avg": 5.0}],
        ]
        created = self.mod._process_bcp_alerts()
        self.assertEqual(created, 0)
        mock_db.execute_non_query.assert_not_called()

    @patch("app.workers.bcp_health_monitor.db")
    def test_priority_critical_when_supplier_lead_long(self, mock_db):
        # bcp_risk_level CRITICAL → priority P0
        self.assertEqual(self.mod.PRIORITY_BY_RISK["CRITICAL"], "P0")
        self.assertEqual(self.mod.PRIORITY_BY_RISK["HIGH"], "P1")
        self.assertEqual(self.mod.PRIORITY_BY_RISK["MEDIUM"], "P2")

    @patch("app.workers.bcp_health_monitor.db")
    def test_view_unavailable_returns_zero(self, mock_db):
        # Vista no existe — execute_query lanza excepción
        mock_db.execute_query.side_effect = Exception("view does not exist")
        created = self.mod._process_bcp_alerts()
        self.assertEqual(created, 0)


if __name__ == "__main__":
    unittest.main()
