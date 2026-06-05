"""
Tests Workers 25 (mesh_peer_discovery) + 26 (telemetry_inverse).
"""
import unittest
from pathlib import Path
from unittest.mock import patch, MagicMock


class TestMeshPeerDiscovery(unittest.TestCase):
    def setUp(self):
        from app.workers import mesh_peer_discovery
        self.mod = mesh_peer_discovery

    def test_scan_returns_list(self):
        # ENJAMBRE_BASE puede existir o no — debe retornar lista (vacía si no)
        result = self.mod._scan_all_manifests()
        self.assertIsInstance(result, list)

    def test_orphan_detection_empty_input(self):
        peers = []
        orphans = self.mod._detect_orphan_peers(peers)
        self.assertEqual(orphans, [])

    def test_orphan_detection_with_orphans(self):
        peers = [
            {
                "peer_id": "paver/caja-16-recambios",
                "vpn_mesh_peers": ["hub", "paver/caja-15-ingenieria", "paver/caja-99-nonexistent"],
            },
            {"peer_id": "paver/caja-15-ingenieria", "vpn_mesh_peers": []},
        ]
        orphans = self.mod._detect_orphan_peers(peers)
        # 'paver/caja-99-nonexistent' is orphan (no peer with that id)
        self.assertTrue(any("caja-99-nonexistent" in o for o in orphans))

    def test_unreciprocal_peering_detection(self):
        peers = [
            {"peer_id": "paver/A", "vpn_mesh_peers": ["paver/B"]},
            {"peer_id": "paver/B", "vpn_mesh_peers": []},  # B no declara A → unreciprocal
        ]
        unrecip = self.mod._detect_unreciprocal_peering(peers)
        self.assertEqual(len(unrecip), 1)
        self.assertIn("paver/A", unrecip[0])

    @patch("app.workers.mesh_peer_discovery.db")
    def test_process_mesh_cycle_returns_metadata(self, mock_db):
        # mock db.execute_non_query no-op (returns None)
        mock_db.execute_non_query.return_value = None
        result = self.mod._process_mesh_cycle()
        self.assertIn("peers_discovered", result)
        self.assertIn("orphan_peers", result)
        self.assertIn("unreciprocal", result)


class TestTelemetryInverse(unittest.TestCase):
    def setUp(self):
        from app.workers import telemetry_inverse
        self.mod = telemetry_inverse

    @patch("app.workers.telemetry_inverse.db")
    def test_collect_tonnage_gate_empty(self, mock_db):
        mock_db.execute_query.return_value = []
        result = self.mod._collect_tonnage_gate()
        self.assertEqual(result, {})

    @patch("app.workers.telemetry_inverse.db")
    def test_collect_tonnage_gate_with_data(self, mock_db):
        mock_db.execute_query.return_value = [
            {"verdict": "GREEN", "n": 30},
            {"verdict": "YELLOW", "n": 5},
            {"verdict": "CRITICAL_OVERLOAD", "n": 1},
        ]
        result = self.mod._collect_tonnage_gate()
        self.assertEqual(result["GREEN"], 30)
        self.assertEqual(result["CRITICAL_OVERLOAD"], 1)

    @patch("app.workers.telemetry_inverse.db")
    def test_collect_audit_chain(self, mock_db):
        mock_db.execute_query.return_value = [
            {"total": 100, "null_hashes": 0}
        ]
        result = self.mod._collect_audit_chain()
        self.assertEqual(result["rows_1h"], 100)
        self.assertEqual(result["null_hashes_1h"], 0)

    @patch("app.workers.telemetry_inverse.db")
    def test_process_cycle_assembles_5_categories(self, mock_db):
        # mock todas execute_query devuelven []
        mock_db.execute_query.return_value = []
        mock_db.execute_non_query.return_value = None
        result = self.mod._process_telemetry_cycle()
        self.assertTrue(result["batch_assembled"])
        self.assertEqual(result["metrics_categories"], 5)

    @patch("app.workers.telemetry_inverse.db")
    def test_persist_batch_gracefully_fails(self, mock_db):
        # Tabla no existe — debe gracefully retornar False
        mock_db.execute_non_query.side_effect = Exception("table doesn't exist")
        result = self.mod._persist_telemetry_batch({"caja_id": "test", "data": "x"})
        self.assertFalse(result)


if __name__ == "__main__":
    unittest.main()
