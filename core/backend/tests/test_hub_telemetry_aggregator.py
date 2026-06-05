"""
Tests Worker 27 hub_telemetry_aggregator (ADR-025 cierre loop).
"""
import json
import os
import unittest
from unittest.mock import patch


class TestHubTelemetryAggregator(unittest.TestCase):
    def setUp(self):
        # Force CAJA_ROLE=hub para que worker NO skip
        os.environ["CAJA_ROLE"] = "hub"
        # Reload module (env var leído al import time)
        import importlib
        from app.workers import hub_telemetry_aggregator
        importlib.reload(hub_telemetry_aggregator)
        self.mod = hub_telemetry_aggregator

    def tearDown(self):
        os.environ.pop("CAJA_ROLE", None)

    @patch("app.workers.hub_telemetry_aggregator.db")
    def test_no_pending_batches(self, mock_db):
        mock_db.execute_query.return_value = []
        result = self.mod._process_aggregation_cycle()
        self.assertEqual(result["action"], "no_pending")

    @patch("app.workers.hub_telemetry_aggregator.db")
    def test_aggregate_single_batch(self, mock_db):
        payload = {
            "tonnage_gate": {"GREEN": 25, "YELLOW": 3},
            "bcp_critical": {"HIGH": 2},
            "calibration": {},
            "epi_alerts": {},
            "audit_chain_1h": {"rows_1h": 50, "null_hashes_1h": 0},
        }
        mock_db.execute_query.return_value = [
            {"id": "b1", "caja_id": "paver/caja-16-recambios",
             "batch_timestamp": "2026-05-31", "payload_json": json.dumps(payload)},
        ]
        mock_db.execute_non_query.return_value = None
        result = self.mod._process_aggregation_cycle()
        self.assertEqual(result["action"], "aggregated")
        self.assertEqual(result["batches_processed"], 1)
        self.assertEqual(result["cajas_count"], 1)

    @patch("app.workers.hub_telemetry_aggregator.db")
    def test_aggregate_cross_cajas(self, mock_db):
        # 3 cajas distintas reportan tonnage GREEN
        payloads = []
        for caja in ["paver/caja-16", "relem/caja-16", "fontime/caja-16"]:
            payloads.append({
                "id": f"b-{caja}",
                "caja_id": caja,
                "batch_timestamp": "2026-05-31",
                "payload_json": json.dumps({
                    "tonnage_gate": {"GREEN": 10},
                    "bcp_critical": {},
                    "calibration": {},
                    "epi_alerts": {},
                    "audit_chain_1h": {"rows_1h": 20, "null_hashes_1h": 0},
                }),
            })
        mock_db.execute_query.return_value = payloads
        mock_db.execute_non_query.return_value = None
        result = self.mod._process_aggregation_cycle()
        self.assertEqual(result["cajas_count"], 3)
        self.assertEqual(result["batches_processed"], 3)

    @patch("app.workers.hub_telemetry_aggregator.db")
    def test_critical_overload_creates_alert(self, mock_db):
        payload = {
            "tonnage_gate": {"GREEN": 10, "CRITICAL_OVERLOAD": 2},
            "bcp_critical": {},
            "calibration": {},
            "epi_alerts": {},
            "audit_chain_1h": {"rows_1h": 50, "null_hashes_1h": 0},
        }
        mock_db.execute_query.return_value = [
            {"id": "b1", "caja_id": "paver/caja-10",
             "batch_timestamp": "2026-05-31", "payload_json": json.dumps(payload)},
        ]
        result = self.mod._process_aggregation_cycle()
        self.assertEqual(result["action"], "aggregated")
        # Verify action_item P0 insertado
        calls = mock_db.execute_non_query.call_args_list
        any_p0 = any("'P0'" in str(c) for c in calls)
        self.assertTrue(any_p0, "Critical overload debería crear action_item P0")

    @patch("app.workers.hub_telemetry_aggregator.db")
    def test_audit_chain_null_creates_alert(self, mock_db):
        payload = {
            "tonnage_gate": {"GREEN": 10},
            "bcp_critical": {},
            "calibration": {},
            "epi_alerts": {},
            "audit_chain_1h": {"rows_1h": 100, "null_hashes_1h": 5},  # null hashes detected
        }
        mock_db.execute_query.return_value = [
            {"id": "b1", "caja_id": "paver/caja-10",
             "batch_timestamp": "2026-05-31", "payload_json": json.dumps(payload)},
        ]
        result = self.mod._process_aggregation_cycle()
        self.assertEqual(result["action"], "aggregated")
        # P0 audit chain alert
        calls = mock_db.execute_non_query.call_args_list
        any_audit_alert = any("audit_chain_break_cross_caja" in str(c) for c in calls)
        self.assertTrue(any_audit_alert)


class TestHubAggregatorRoleSkip(unittest.TestCase):
    """Worker NO debe ejecutar si CAJA_ROLE != 'hub'."""

    def setUp(self):
        os.environ["CAJA_ROLE"] = "caja"  # Es caja, no Hub
        import importlib
        from app.workers import hub_telemetry_aggregator
        importlib.reload(hub_telemetry_aggregator)
        self.mod = hub_telemetry_aggregator

    def tearDown(self):
        os.environ.pop("CAJA_ROLE", None)

    @patch("app.workers.hub_telemetry_aggregator.db")
    def test_skipped_when_not_hub(self, mock_db):
        result = self.mod._process_aggregation_cycle()
        self.assertEqual(result["role"], "caja")
        self.assertEqual(result["action"], "skipped")
        mock_db.execute_query.assert_not_called()


if __name__ == "__main__":
    unittest.main()
