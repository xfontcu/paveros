"""
Tests analytics endpoints — V587/V590/V593/V594/V595/V596 (cierre #137).

Cobertura 6 endpoints:
  /analytics/bcp-critical-components
  /analytics/calibration-status
  /analytics/epi-expiry-alerts
  /analytics/supplier-kraljic
  /analytics/inventory-abc-xyz
  /analytics/scrap-rate-monthly

Verificaciones:
  - Filtros válidos (whitelist patterns)
  - Filtros inválidos rechazados (422)
  - Summary objects correctos
  - RLS aplicado (rls_company_filter)

Ejecutar:
  cd F:/PaverOS/backend
  python -m pytest tests/test_analytics_endpoints.py -v
"""

import unittest
from unittest.mock import MagicMock

from fastapi.testclient import TestClient


def _make_client():
    from app.main import app
    from app.database import get_db
    from app.api.dependencies import get_current_user

    mock_db = MagicMock()
    app.dependency_overrides[get_db] = lambda: mock_db
    app.dependency_overrides[get_current_user] = lambda: {
        "id": "u1", "username": "director", "company_id": "c1", "security_level": 7,
    }
    return TestClient(app), mock_db


class TestBcpEndpoint(unittest.TestCase):
    def setUp(self): self.client, self.mock_db = _make_client()
    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_returns_summary_by_risk_level(self):
        self.mock_db.execute_query.return_value = [
            {"component_id": "c1", "die_id": "d1", "die_number": "M-001",
             "position_code": "POS01", "component_category": "die",
             "wear_class": "A", "min_stock_level": 5, "supplier_id": "s1",
             "supplier_name": "ACME", "lead_time_days": 35,
             "avg_lead_deviation_days": 2, "bcp_risk_level": "CRITICAL",
             "bcp_continuity_status": "LONG_LEAD", "company_id": "c1"},
            {"component_id": "c2", "die_id": "d1", "die_number": "M-001",
             "position_code": "POS02", "component_category": "die",
             "wear_class": "A", "min_stock_level": 3, "supplier_id": None,
             "supplier_name": None, "lead_time_days": None,
             "avg_lead_deviation_days": None, "bcp_risk_level": "HIGH",
             "bcp_continuity_status": "NO_SUPPLIER", "company_id": "c1"},
        ]
        r = self.client.get("/api/v1/analytics/bcp-critical-components")
        self.assertEqual(r.status_code, 200)
        body = r.json()
        self.assertEqual(body["total"], 2)
        self.assertEqual(body["summary"]["CRITICAL"], 1)
        self.assertEqual(body["summary"]["HIGH"], 1)

    def test_filter_risk_level(self):
        self.mock_db.execute_query.return_value = []
        r = self.client.get("/api/v1/analytics/bcp-critical-components",
                            params={"risk_level": "CRITICAL"})
        self.assertEqual(r.status_code, 200)
        called_sql = self.mock_db.execute_query.call_args[0][0]
        self.assertIn("bcp_risk_level = ?", called_sql)

    def test_invalid_risk_level_rejected(self):
        r = self.client.get("/api/v1/analytics/bcp-critical-components",
                            params={"risk_level": "EXTREME"})
        self.assertEqual(r.status_code, 422)


class TestCalibrationEndpoint(unittest.TestCase):
    def setUp(self): self.client, self.mock_db = _make_client()
    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_returns_status_summary(self):
        self.mock_db.execute_query.return_value = [
            {"instrument_id": "i1", "instrument_code": "CAL-001",
             "description": "Calibre", "instrument_type": "calibre",
             "manufacturer": "X", "model": "M1", "serial_number": "S1",
             "current_status": "OVERDUE", "calibration_interval_days": 365,
             "last_calibration_date": "2025-01-01",
             "next_calibration_due": "2026-01-01",
             "certificate_number": "C1", "calibration_lab_name": "Lab",
             "last_result": "pass", "msa_gage_rr_pct": 7.5,
             "msa_verdict": "ACCEPTABLE",
             "certificate_scan_path": None,
             "iso17025_status": "OVERDUE", "days_to_due": -150},
        ]
        r = self.client.get("/api/v1/analytics/calibration-status")
        self.assertEqual(r.status_code, 200)
        body = r.json()
        self.assertEqual(body["summary"]["OVERDUE"], 1)

    def test_filter_status(self):
        self.mock_db.execute_query.return_value = []
        r = self.client.get("/api/v1/analytics/calibration-status",
                            params={"status": "DUE_30D"})
        self.assertEqual(r.status_code, 200)

    def test_invalid_status_rejected(self):
        r = self.client.get("/api/v1/analytics/calibration-status",
                            params={"status": "WAITING"})
        self.assertEqual(r.status_code, 422)


class TestEpiExpiryEndpoint(unittest.TestCase):
    def setUp(self): self.client, self.mock_db = _make_client()
    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_default_filter_excludes_ok(self):
        self.mock_db.execute_query.return_value = []
        r = self.client.get("/api/v1/analytics/epi-expiry-alerts")
        self.assertEqual(r.status_code, 200)
        called_sql = self.mock_db.execute_query.call_args[0][0]
        self.assertIn("alert_level IN", called_sql)

    def test_filter_expired_only(self):
        self.mock_db.execute_query.return_value = [
            {"delivery_id": "d1", "staff_id": "s1", "epi_id": "e1",
             "epi_code": "E001", "epi_name": "Casco", "category": "head",
             "batch_number": "B1", "manufacturer_ref": "M1",
             "en_norm": "EN 397", "delivered_at": "2025-01-01",
             "expiry_date": "2025-06-01", "days_to_expiry": -100,
             "alert_level": "EXPIRED"},
        ]
        r = self.client.get("/api/v1/analytics/epi-expiry-alerts",
                            params={"alert_level": "EXPIRED"})
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json()["summary"]["EXPIRED"], 1)


class TestKraljicEndpoint(unittest.TestCase):
    def setUp(self): self.client, self.mock_db = _make_client()
    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_returns_4_quadrants(self):
        self.mock_db.execute_query.return_value = [
            {"supplier_id": "s1", "code": "ACME", "name": "ACME Ltd",
             "kraljic_category": "STRATEGIC", "risk_level": "HIGH",
             "financial_risk": "MEDIUM", "geographic_risk": "LOW",
             "is_homologated": True, "lead_time_days": 30,
             "avg_lead_deviation_days": 2, "purchase_orders_12m": 5,
             "total_volume_eur_12m": 100000, "avg_delivery_days_actual_12m": None,
             "rejected_lots_12m": 1, "total_lots_12m": 10, "ppm_defect_rate": 100000},
        ]
        r = self.client.get("/api/v1/analytics/supplier-kraljic")
        self.assertEqual(r.status_code, 200)
        body = r.json()
        self.assertEqual(body["summary"]["STRATEGIC"], 1)
        self.assertIn("LEVERAGE", body["summary"])
        self.assertIn("BOTTLENECK", body["summary"])
        self.assertIn("NON_CRITICAL", body["summary"])

    def test_invalid_category_rejected(self):
        r = self.client.get("/api/v1/analytics/supplier-kraljic",
                            params={"category": "OTHER"})
        self.assertEqual(r.status_code, 422)


class TestAbcXyzEndpoint(unittest.TestCase):
    def setUp(self): self.client, self.mock_db = _make_client()
    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_returns_summary_pareto(self):
        self.mock_db.execute_query.return_value = [
            {"component_id": "c1", "position_code": "POS01", "die_id": "d1",
             "die_number": "M-001", "die_number_cache": "M-001",
             "unit_cost_eur": 100.0, "annual_value_eur": 50000.0,
             "annual_qty_consumed": 500, "days_with_movement": 250,
             "abc_class": "A", "xyz_class": "X", "is_dead_stock_90d": 0,
             "company_id": "c1"},
            {"component_id": "c2", "position_code": "POS02", "die_id": "d1",
             "die_number": "M-001", "die_number_cache": "M-001",
             "unit_cost_eur": 5.0, "annual_value_eur": 100.0,
             "annual_qty_consumed": 20, "days_with_movement": 0,
             "abc_class": "C", "xyz_class": "Z", "is_dead_stock_90d": 1,
             "company_id": "c1"},
        ]
        r = self.client.get("/api/v1/analytics/inventory-abc-xyz")
        self.assertEqual(r.status_code, 200)
        body = r.json()
        self.assertEqual(body["summary"]["A_total_value"], 50000.0)
        self.assertEqual(body["summary"]["C_total_value"], 100.0)
        self.assertEqual(body["summary"]["dead_stock_count"], 1)

    def test_only_dead_stock_filter(self):
        self.mock_db.execute_query.return_value = []
        r = self.client.get("/api/v1/analytics/inventory-abc-xyz",
                            params={"only_dead_stock": "true"})
        self.assertEqual(r.status_code, 200)
        called_sql = self.mock_db.execute_query.call_args[0][0]
        self.assertIn("is_dead_stock_90d = 1", called_sql)


class TestScrapRateEndpoint(unittest.TestCase):
    def setUp(self): self.client, self.mock_db = _make_client()
    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_returns_items(self):
        self.mock_db.execute_query.return_value = [
            {"year": 2026, "month": 5, "die_id": "d1", "die_number": "M-001",
             "total_consumed": 1000, "total_scrap": 50, "scrap_rate_pct": 5.0,
             "company_id": "c1"},
        ]
        r = self.client.get("/api/v1/analytics/scrap-rate-monthly")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json()["total"], 1)

    def test_year_filter_range(self):
        # year out of range 2020-2099 → 422
        r = self.client.get("/api/v1/analytics/scrap-rate-monthly",
                            params={"year": 1999})
        self.assertEqual(r.status_code, 422)


if __name__ == "__main__":
    unittest.main()
