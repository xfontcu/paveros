"""Tests V683 IATF Recambios R13 — PPAP retention 5 años override.

Cobertura:
  - POST: solo security_level >= 7 (Director); L<7 → 403
  - reason >= 50 chars; corto → 422
  - target_table inválida → 422
  - OK: 201 con audit_log_id presente
  - audit_log fallido pero override creado → 201 (best effort)

Ejecutar:
  cd F:/PaverOS/GrupoPaver/core/backend
  python -m pytest tests/test_v683_ppap_retention.py -v
"""
import unittest
from unittest.mock import MagicMock

from fastapi.testclient import TestClient


def _make_client(security_level: int = 7):
    from app.main import app
    from app.database import get_db
    from app.api.dependencies import get_current_user

    mock_db = MagicMock()
    app.dependency_overrides[get_db] = lambda: mock_db
    app.dependency_overrides[get_current_user] = lambda: {
        "staff_id": "11111111-1111-1111-1111-111111111111",
        "email": "director@paver.es",
        "company_id": "22222222-2222-2222-2222-222222222222",
        "security_level": security_level,
        "permissions": [],
        "role_code": "ROL47",
    }
    return TestClient(app), mock_db


_VALID_PAYLOAD = {
    "target_table": "ppap_submissions",
    "target_row_id": "33333333-3333-3333-3333-333333333333",
    "reason": "Auditor externo solicitó eliminación tras revisión 2026 — caso especial documento erróneo de proveedor",
    "expires_at": "2026-12-31T23:59:59",
}


class TestV683PpapRetention(unittest.TestCase):

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_create_override_director_ok(self):
        client, mock_db = _make_client(security_level=7)
        # Insert override + insert audit_log
        mock_db.execute_query.side_effect = [
            [{
                "override_id": "44444444-4444-4444-4444-444444444444",
                "created_at": "2026-06-03T10:00:00",
                "expires_at": "2026-12-31T23:59:59",
            }],
            [{"audit_log_id": 9999}],
        ]
        r = client.post("/api/v1/ppap/retention-overrides", json=_VALID_PAYLOAD)
        self.assertEqual(r.status_code, 201, r.text)
        body = r.json()
        self.assertEqual(body["override_id"], "44444444-4444-4444-4444-444444444444")
        self.assertEqual(body["audit_log_id"], 9999)

    def test_non_director_rejected(self):
        client, mock_db = _make_client(security_level=4)
        r = client.post("/api/v1/ppap/retention-overrides", json=_VALID_PAYLOAD)
        self.assertEqual(r.status_code, 403)
        # mock_db NO debe haber sido invocado (auth falla antes)
        mock_db.execute_query.assert_not_called()

    def test_short_reason_rejected(self):
        client, _ = _make_client(security_level=7)
        payload = dict(_VALID_PAYLOAD)
        payload["reason"] = "too short"  # < 50 chars
        r = client.post("/api/v1/ppap/retention-overrides", json=payload)
        self.assertEqual(r.status_code, 422)

    def test_invalid_target_table_rejected(self):
        client, _ = _make_client(security_level=7)
        payload = dict(_VALID_PAYLOAD)
        payload["target_table"] = "spare_part_inventory"
        r = client.post("/api/v1/ppap/retention-overrides", json=payload)
        self.assertEqual(r.status_code, 422)

    def test_audit_log_failure_does_not_break_override(self):
        client, mock_db = _make_client(security_level=7)
        # Override OK, audit_log raises
        mock_db.execute_query.side_effect = [
            [{
                "override_id": "44444444-4444-4444-4444-444444444444",
                "created_at": "2026-06-03T10:00:00",
                "expires_at": None,
            }],
            Exception("audit_log table not available"),
        ]
        payload = dict(_VALID_PAYLOAD)
        payload.pop("expires_at")
        r = client.post("/api/v1/ppap/retention-overrides", json=payload)
        # Override creado pese a fallo audit_log
        self.assertEqual(r.status_code, 201, r.text)
        body = r.json()
        self.assertIsNone(body["audit_log_id"])

    def test_override_payload_target_row_id_required(self):
        client, _ = _make_client(security_level=7)
        payload = dict(_VALID_PAYLOAD)
        payload.pop("target_row_id")
        r = client.post("/api/v1/ppap/retention-overrides", json=payload)
        self.assertEqual(r.status_code, 422)


if __name__ == "__main__":
    unittest.main()
