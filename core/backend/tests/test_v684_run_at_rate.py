"""Tests V684 IATF Recambios R14 — Run-at-Rate Cards.

Cobertura:
  - POST: rar_code duplicado 409; OK 201 con status='RUNNING'
  - POST /approve: yield<target → FAILED; cpk<target → FAILED; ftr<target → FAILED;
                   todos OK → PASSED
  - good+scrap=0 422 (model_validator)
  - rework > good 422

Ejecutar:
  cd F:/PaverOS/GrupoPaver/core/backend
  python -m pytest tests/test_v684_run_at_rate.py -v
"""
import unittest
from unittest.mock import MagicMock

from fastapi.testclient import TestClient


def _make_client(security_level: int = 4):
    from app.main import app
    from app.database import get_db
    from app.api.dependencies import get_current_user

    mock_db = MagicMock()
    app.dependency_overrides[get_db] = lambda: mock_db
    app.dependency_overrides[get_current_user] = lambda: {
        "staff_id": "11111111-1111-1111-1111-111111111111",
        "email": "quality@paver.es",
        "company_id": "22222222-2222-2222-2222-222222222222",
        "security_level": security_level,
        "permissions": [],
        "role_code": "ROL01",
    }
    return TestClient(app), mock_db


_CREATE_PAYLOAD = {
    "rar_code": "RAR-2026-001",
    "spare_part_id": "33333333-3333-3333-3333-333333333333",
    "die_id": "44444444-4444-4444-4444-444444444444",
    "machine_id": "55555555-5555-5555-5555-555555555555",
    "cavities": 4,
    "cycle_time_seconds": "2.5",
    "parts_per_run": 1000,
}


_FULL_ROW = {
    "rar_id": "66666666-6666-6666-6666-666666666666",
    "rar_code": "RAR-2026-001",
    "spare_part_id": "33333333-3333-3333-3333-333333333333",
    "die_id": "44444444-4444-4444-4444-444444444444",
    "machine_id": "55555555-5555-5555-5555-555555555555",
    "status": "RUNNING",
    "cavities": 4,
    "cycle_time_seconds": 2.5,
    "parts_per_run": 1000,
    "target_yield_pct": 95.0,
    "target_cpk": 1.33,
    "target_ftr_pct": 90.0,
    "yield_pct": None,
    "cpk": None,
    "ftr_pct": None,
    "good_parts": None,
    "scrap_parts": None,
    "rework_parts": None,
    "run_started_at": "2026-06-03T10:00:00",
    "run_ended_at": None,
    "approved_by": None,
    "approved_at": None,
    "rejected_reason": None,
    "ppap_submission_id": None,
    "company_id": "22222222-2222-2222-2222-222222222222",
    "created_at": "2026-06-03T10:00:00",
}


class TestV684CreateRar(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_create_succeeds_with_running_status(self):
        # 1) check duplicate (empty) 2) insert 3) select full
        self.mock_db.execute_query.side_effect = [
            [],
            [{"rar_id": "66666666-6666-6666-6666-666666666666"}],
            [dict(_FULL_ROW)],
        ]
        r = self.client.post("/api/v1/run-at-rate-cards", json=_CREATE_PAYLOAD)
        self.assertEqual(r.status_code, 201, r.text)
        body = r.json()
        self.assertEqual(body["status"], "RUNNING")
        self.assertEqual(body["rar_code"], "RAR-2026-001")
        self.assertEqual(body["target_cpk"], 1.33)  # default IATF

    def test_create_duplicate_rar_code_rejected(self):
        self.mock_db.execute_query.side_effect = [
            [{"id": "existing-uuid"}],
        ]
        r = self.client.post("/api/v1/run-at-rate-cards", json=_CREATE_PAYLOAD)
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.json()["detail"]["code"], "V684_RAR_CODE_DUPLICATE")

    def test_create_uses_default_targets_when_omitted(self):
        self.mock_db.execute_query.side_effect = [
            [],
            [{"rar_id": "66666666-6666-6666-6666-666666666666"}],
            [dict(_FULL_ROW)],
        ]
        r = self.client.post("/api/v1/run-at-rate-cards", json=_CREATE_PAYLOAD)
        self.assertEqual(r.status_code, 201, r.text)
        # Verificar que el INSERT pasó los defaults
        insert_params = self.mock_db.execute_query.call_args_list[1][0][1]
        # cavities=4, cycle_time=2.5, parts_per_run=1000, target_yield=95.0, target_cpk=1.33, target_ftr=90.0
        # parámetros INSERT en orden: rar_code, spare_id, die_id, machine_id,
        # cavities, cycle_time, parts_per_run, target_yield, target_cpk, target_ftr,
        # ppap_id, company_id, staff_id
        self.assertEqual(insert_params[7], 95.0)  # target_yield_pct
        self.assertEqual(insert_params[8], 1.33)  # target_cpk
        self.assertEqual(insert_params[9], 90.0)  # target_ftr_pct

    def test_create_zero_cycle_time_rejected(self):
        payload = dict(_CREATE_PAYLOAD)
        payload["cycle_time_seconds"] = "0"
        r = self.client.post("/api/v1/run-at-rate-cards", json=payload)
        self.assertEqual(r.status_code, 422)


class TestV684Approve(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def _setup_running(self):
        # Query 1: status check returns RUNNING + targets
        # execute_non_query UPDATE
        # Query 2: SELECT full row
        return {
            "status": "RUNNING",
            "target_yield_pct": 95.0,
            "target_cpk": 1.33,
            "target_ftr_pct": 90.0,
        }

    def test_approve_passed_when_all_targets_met(self):
        running = self._setup_running()
        self.mock_db.execute_query.side_effect = [
            [running],
            [dict(_FULL_ROW, status="PASSED",
                  good_parts=970, scrap_parts=30, rework_parts=20,
                  yield_pct=97.0, cpk=1.4, ftr_pct=95.0,
                  approved_at="2026-06-03T11:00:00", run_ended_at="2026-06-03T11:00:00")],
        ]
        self.mock_db.execute_non_query.return_value = 1
        # yield = 970/1000=97%; ftr=(970-20)/1000=95%; cpk=1.4
        r = self.client.post(
            "/api/v1/run-at-rate-cards/66666666-6666-6666-6666-666666666666/approve",
            json={
                "good_parts": 970, "scrap_parts": 30,
                "rework_parts": 20, "cpk": "1.4",
                "notes": "Run normal",
            },
        )
        self.assertEqual(r.status_code, 200, r.text)
        body = r.json()
        self.assertEqual(body["status"], "PASSED")

    def test_approve_failed_when_yield_below_target(self):
        running = self._setup_running()
        self.mock_db.execute_query.side_effect = [
            [running],
            [dict(_FULL_ROW, status="FAILED",
                  good_parts=940, scrap_parts=60, rework_parts=10,
                  yield_pct=94.0, cpk=1.4, ftr_pct=93.0,
                  rejected_reason="yield_pct=94.00 < target=95.0")],
        ]
        self.mock_db.execute_non_query.return_value = 1
        # yield = 940/1000=94% (< 95)
        r = self.client.post(
            "/api/v1/run-at-rate-cards/66666666-6666-6666-6666-666666666666/approve",
            json={
                "good_parts": 940, "scrap_parts": 60,
                "rework_parts": 10, "cpk": "1.4",
            },
        )
        self.assertEqual(r.status_code, 200, r.text)
        body = r.json()
        self.assertEqual(body["status"], "FAILED")
        # rejected_reason mockeado pero verificamos que update_sql incluyó la razón
        update_params = self.mock_db.execute_non_query.call_args[0][1]
        # status, good, scrap, rework, yield, cpk, ftr, staff_id, rejected_reason, notes, staff_id, rar_id
        self.assertEqual(update_params[0], "FAILED")
        self.assertIn("yield_pct=94.00 < target=95", update_params[8])

    def test_approve_failed_when_cpk_below_target(self):
        running = self._setup_running()
        self.mock_db.execute_query.side_effect = [
            [running],
            [dict(_FULL_ROW, status="FAILED")],
        ]
        self.mock_db.execute_non_query.return_value = 1
        # yield=97, ftr=95, cpk=1.2 (< 1.33) → FAILED
        r = self.client.post(
            "/api/v1/run-at-rate-cards/66666666-6666-6666-6666-666666666666/approve",
            json={
                "good_parts": 970, "scrap_parts": 30,
                "rework_parts": 20, "cpk": "1.2",
            },
        )
        self.assertEqual(r.status_code, 200, r.text)
        update_params = self.mock_db.execute_non_query.call_args[0][1]
        self.assertEqual(update_params[0], "FAILED")
        self.assertIn("cpk=1.2", update_params[8])

    def test_approve_failed_when_ftr_below_target(self):
        running = self._setup_running()
        self.mock_db.execute_query.side_effect = [
            [running],
            [dict(_FULL_ROW, status="FAILED")],
        ]
        self.mock_db.execute_non_query.return_value = 1
        # yield=97, cpk=1.4, ftr=(970-80)/1000=89% (< 90) → FAILED
        r = self.client.post(
            "/api/v1/run-at-rate-cards/66666666-6666-6666-6666-666666666666/approve",
            json={
                "good_parts": 970, "scrap_parts": 30,
                "rework_parts": 80, "cpk": "1.4",
            },
        )
        self.assertEqual(r.status_code, 200, r.text)
        update_params = self.mock_db.execute_non_query.call_args[0][1]
        self.assertEqual(update_params[0], "FAILED")
        self.assertIn("ftr_pct=89.00 < target=90", update_params[8])

    def test_approve_rejects_non_running_state(self):
        self.mock_db.execute_query.return_value = [
            {"status": "PASSED", "target_yield_pct": 95.0, "target_cpk": 1.33, "target_ftr_pct": 90.0}
        ]
        r = self.client.post(
            "/api/v1/run-at-rate-cards/66666666-6666-6666-6666-666666666666/approve",
            json={"good_parts": 970, "scrap_parts": 30, "rework_parts": 20, "cpk": "1.4"},
        )
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.json()["detail"]["code"], "V684_RAR_NOT_RUNNING")

    def test_approve_rejects_zero_total(self):
        # model_validator: good+scrap=0
        r = self.client.post(
            "/api/v1/run-at-rate-cards/66666666-6666-6666-6666-666666666666/approve",
            json={"good_parts": 0, "scrap_parts": 0, "rework_parts": 0, "cpk": "1.4"},
        )
        self.assertEqual(r.status_code, 422)

    def test_approve_rejects_rework_greater_than_good(self):
        # model_validator: rework > good
        r = self.client.post(
            "/api/v1/run-at-rate-cards/66666666-6666-6666-6666-666666666666/approve",
            json={"good_parts": 100, "scrap_parts": 10, "rework_parts": 200, "cpk": "1.4"},
        )
        self.assertEqual(r.status_code, 422)

    def test_approve_404_when_rar_not_found(self):
        self.mock_db.execute_query.return_value = []
        r = self.client.post(
            "/api/v1/run-at-rate-cards/66666666-6666-6666-6666-666666666666/approve",
            json={"good_parts": 970, "scrap_parts": 30, "rework_parts": 0, "cpk": "1.4"},
        )
        self.assertEqual(r.status_code, 404)


if __name__ == "__main__":
    unittest.main()
