"""
Tests Workers 23-24 cosign_rotation + drill_scheduler.
"""
import unittest
from unittest.mock import patch


class TestCosignRotationMonitor(unittest.TestCase):
    def setUp(self):
        from app.workers import cosign_rotation_monitor
        self.mod = cosign_rotation_monitor

    def test_classify_severity_expired(self):
        result = self.mod._classify_severity(-5)
        self.assertEqual(result, ("EXPIRED", "P0"))

    def test_classify_severity_critical(self):
        result = self.mod._classify_severity(5)
        self.assertEqual(result, ("CRITICAL", "P0"))

    def test_classify_severity_high(self):
        result = self.mod._classify_severity(25)
        self.assertEqual(result, ("HIGH", "P1"))

    def test_classify_severity_medium(self):
        result = self.mod._classify_severity(60)
        self.assertEqual(result, ("MEDIUM", "P2"))

    def test_classify_severity_safe(self):
        result = self.mod._classify_severity(200)
        self.assertIsNone(result)

    @patch("app.workers.cosign_rotation_monitor.db")
    def test_no_certs_returns_zero(self, mock_db):
        mock_db.execute_query.return_value = []
        n = self.mod._process_rotation_cycle()
        self.assertEqual(n, 0)


class TestDrillScheduler(unittest.TestCase):
    def setUp(self):
        from app.workers import drill_scheduler
        self.mod = drill_scheduler

    @patch("app.workers.drill_scheduler.db")
    def test_no_drills_ever_creates_alerts_per_type(self, mock_db):
        # Tabla compliance.dr_drills vacía → todos NEVER → 6 alertas P0
        mock_db.execute_query.return_value = []
        n = self.mod._process_drill_cycle()
        self.assertEqual(n, 6)  # 6 DRILL_TYPES

    @patch("app.workers.drill_scheduler.db")
    def test_recent_drills_no_alerts(self, mock_db):
        # Todos drills ejecutados <30d → 0 alertas
        mock_db.execute_query.side_effect = [
            [{"drill_type": dt, "last_executed_at": "2026-05-29", "days_since": 1}
             for dt in self.mod.DRILL_TYPES],
        ]
        n = self.mod._process_drill_cycle()
        self.assertEqual(n, 0)

    @patch("app.workers.drill_scheduler.db")
    def test_critical_when_more_than_60d(self, mock_db):
        # Solo 1 drill > 60d → 1 alerta CRITICAL P0
        mock_db.execute_query.side_effect = [
            [{"drill_type": "DB_BACKUP_RESTORE", "last_executed_at": "2026-03-01", "days_since": 90}]
            + [{"drill_type": dt, "last_executed_at": "2026-05-29", "days_since": 1}
               for dt in self.mod.DRILL_TYPES if dt != "DB_BACKUP_RESTORE"],
            # Subsequent queries for already_open + director lookup
            [],  # already_open returns no rows
            [{"id": "director-1"}],  # director lookup
        ]
        n = self.mod._process_drill_cycle()
        self.assertEqual(n, 1)


if __name__ == "__main__":
    unittest.main()
