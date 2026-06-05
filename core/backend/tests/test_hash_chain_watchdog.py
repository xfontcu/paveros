"""
Tests Hash Chain Watchdog Worker (Worker 19).
"""

import hashlib
import unittest
from unittest.mock import patch


class TestHashChainWatchdog(unittest.TestCase):

    def setUp(self):
        from app.workers import hash_chain_watchdog
        self.mod = hash_chain_watchdog

    def test_recompute_hash_deterministic(self):
        row = {
            "audit_id": "abc-123",
            "event_type": "INSERT",
            "actor_id": "staff-1",
            "timestamp": "2026-05-30 10:00:00",
            "previous_hash": "0" * 64,
            "payload_signature": "sig-xyz",
        }
        expected = hashlib.sha256(
            ("abc-123|INSERT|staff-1|2026-05-30 10:00:00|" + "0" * 64 + "|sig-xyz").encode("utf-8")
        ).hexdigest()
        self.assertEqual(self.mod._recompute_hash(row), expected)

    @patch("app.workers.hash_chain_watchdog.db")
    def test_no_breaches_when_chain_clean(self, mock_db):
        mock_db.execute_query.side_effect = [
            [{"n": 0}],  # null count
            [],          # chain breaks
            [],          # mismatch sample
        ]
        breaches = self.mod._process_hash_chain_checks()
        self.assertEqual(breaches, 0)
        mock_db.execute_non_query.assert_not_called()

    @patch("app.workers.hash_chain_watchdog.db")
    def test_null_hash_creates_breach(self, mock_db):
        mock_db.execute_query.side_effect = [
            [{"n": 5}],   # null count > 0
            [],           # action_item_already_open returns no rows
            [{"id": "dir-1"}],  # director lookup
            [],           # chain breaks
            [],           # mismatch sample
        ]
        breaches = self.mod._process_hash_chain_checks()
        self.assertEqual(breaches, 1)
        self.assertEqual(mock_db.execute_non_query.call_count, 1)
        # Verify breach is P0 priority + dbo.audit_ledger source
        call_args = mock_db.execute_non_query.call_args
        sql_str = call_args[0][0]
        self.assertIn("'P0'", sql_str)
        self.assertIn("dbo.audit_ledger", sql_str)

    @patch("app.workers.hash_chain_watchdog.db")
    def test_deduplication_skips_when_already_open(self, mock_db):
        mock_db.execute_query.side_effect = [
            [{"n": 5}],            # null count
            [{"already": "yes"}],  # action_item already open
            [],                    # chain breaks
            [],                    # mismatch
        ]
        breaches = self.mod._process_hash_chain_checks()
        self.assertEqual(breaches, 0)
        mock_db.execute_non_query.assert_not_called()


if __name__ == "__main__":
    unittest.main()
