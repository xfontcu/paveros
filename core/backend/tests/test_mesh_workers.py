"""
Tests Workers 20 (federated_learning) + 21 (ioc_propagator) — ADR-036 stubs.
"""
import unittest
from unittest.mock import patch


class TestFederatedLearningAggregator(unittest.TestCase):
    def setUp(self):
        from app.workers import federated_learning_aggregator
        self.mod = federated_learning_aggregator

    @patch("app.workers.federated_learning_aggregator.db")
    def test_no_uploads_returns_status(self, mock_db):
        mock_db.execute_query.return_value = []
        result = self.mod._process_federated_cycle()
        self.assertEqual(result["status"], "no_uploads")

    @patch("app.workers.federated_learning_aggregator.db")
    def test_quorum_not_met_with_2_uploads(self, mock_db):
        # MIN_BOXES_QUORUM default = 3, así 2 uploads → quorum_not_met
        mock_db.execute_query.return_value = [
            {"upload_id": "u1", "box_id": "b1", "model_type": "experts",
             "weights_blob_path": "/x", "cosign_signature": "sig1",
             "sample_count": 100, "uploaded_at": "2026-05-30"},
            {"upload_id": "u2", "box_id": "b2", "model_type": "experts",
             "weights_blob_path": "/y", "cosign_signature": "sig2",
             "sample_count": 100, "uploaded_at": "2026-05-30"},
        ]
        result = self.mod._process_federated_cycle()
        self.assertEqual(result["status"], "quorum_not_met")
        self.assertEqual(result["valid_uploads"], 2)
        self.assertEqual(result["quorum_needed"], 3)

    @patch("app.workers.federated_learning_aggregator.db")
    def test_signatures_required(self, mock_db):
        # 3 uploads pero solo 1 con signature → quorum_not_met (2 rechazados)
        mock_db.execute_query.return_value = [
            {"upload_id": "u1", "cosign_signature": "sig1", "model_type": "x"},
            {"upload_id": "u2", "cosign_signature": None, "model_type": "x"},
            {"upload_id": "u3", "cosign_signature": "", "model_type": "x"},
        ]
        result = self.mod._process_federated_cycle()
        self.assertEqual(result["status"], "quorum_not_met")


class TestIocPropagator(unittest.TestCase):
    def setUp(self):
        from app.workers import ioc_propagator
        self.mod = ioc_propagator

    @patch("app.workers.ioc_propagator.db")
    def test_no_iocs_returns_zero(self, mock_db):
        mock_db.execute_query.return_value = []
        n = self.mod._process_ioc_cycle()
        self.assertEqual(n, 0)

    @patch("app.workers.ioc_propagator.db")
    def test_propagates_iocs(self, mock_db):
        # 1 IoC nuevo · 1 caja corroborating (no threshold) · no quarantine
        mock_db.execute_query.side_effect = [
            # _fetch_new_iocs
            [{"ioc_id": "ioc1", "ioc_type": "HASH_MALICIOUS",
              "ioc_value": "abc123", "source_box_id": "b1",
              "severity": "MEDIUM", "confidence_score": 0.8,
              "detected_at": "2026-05-30"}],
            # _count_corroborating_boxes
            [{"n_boxes": 1}],
        ]
        n = self.mod._process_ioc_cycle()
        self.assertEqual(n, 1)

    @patch("app.workers.ioc_propagator.db")
    def test_critical_creates_director_alert(self, mock_db):
        mock_db.execute_query.side_effect = [
            # _fetch_new_iocs
            [{"ioc_id": "ioc-crit", "ioc_type": "PATTERN_ATTACK",
              "ioc_value": "yara_rule_match_xyz", "source_box_id": "b1",
              "severity": "CRITICAL", "confidence_score": 0.95,
              "detected_at": "2026-05-30"}],
            # _count_corroborating_boxes
            [{"n_boxes": 5}],
            # _create_director_alert_if_critical → director lookup
            [{"id": "director-1"}],
        ]
        n = self.mod._process_ioc_cycle()
        self.assertEqual(n, 1)
        # Verificar que se llamó execute_non_query para INSERT action_item
        calls = mock_db.execute_non_query.call_args_list
        action_item_inserted = any("knowledge.action_items" in str(c) for c in calls)
        self.assertTrue(action_item_inserted)


if __name__ == "__main__":
    unittest.main()
