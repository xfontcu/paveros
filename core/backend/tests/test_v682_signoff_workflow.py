"""Tests V682 IATF Recambios R9 — sign-off workflow 3 firmas.

Cobertura:
  - POST /approvals: REVISION sin previous_approval_id 422; OK 201 transitions DRAFT→PENDING_ENG
  - sign-engineering: PENDING_ENG → PENDING_QC OK; out-of-order 409
  - sign-quality: PENDING_QC → PENDING_COMP OK; out-of-order 409
  - sign-compliance: PENDING_COMP → APPROVED OK + approval_date set
  - reject: Director (security_level >= 7) → REJECTED desde cualquier estado
  - GET /pending: filtros + listado

Ejecutar:
  cd F:/PaverOS/GrupoPaver/core/backend
  python -m pytest tests/test_v682_signoff_workflow.py -v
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
        "email": "test@paver.es",
        "company_id": "22222222-2222-2222-2222-222222222222",
        "security_level": security_level,
        "permissions": [],
        "role_code": "ROL01",
    }
    return TestClient(app), mock_db


_FULL_ROW_TEMPLATE = {
    "approval_id": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
    "spare_part_id": "33333333-3333-3333-3333-333333333333",
    "approval_type": "NEW",
    "revision": "A",
    "status": "PENDING_ENG",
    "current_step": "PENDING_ENG",
    "engineering_lead_id": None,
    "engineering_signed_at": None,
    "quality_lead_id": None,
    "quality_signed_at": None,
    "compliance_id": None,
    "compliance_signed_at": None,
    "approval_date": None,
    "rejection_reason": None,
    "previous_approval_id": None,
    "ppap_submission_id": None,
    "die_id": None,
    "die_component_id": None,
    "notes": None,
    "company_id": "22222222-2222-2222-2222-222222222222",
    "created_at": "2026-06-03T10:00:00",
}


class TestV682CreateApproval(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_create_new_approval_succeeds(self):
        # INSERT OUTPUT approval_id + SELECT full row
        self.mock_db.execute_query.side_effect = [
            [{"approval_id": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"}],
            [_FULL_ROW_TEMPLATE.copy()],
        ]
        r = self.client.post("/api/v1/spare-parts/approvals", json={
            "spare_part_id": "33333333-3333-3333-3333-333333333333",
            "approval_type": "NEW",
            "revision": "A",
        })
        self.assertEqual(r.status_code, 201, r.text)
        body = r.json()
        self.assertEqual(body["status"], "PENDING_ENG")
        self.assertEqual(body["current_step"], "PENDING_ENG")

    def test_create_revision_without_previous_rejected(self):
        r = self.client.post("/api/v1/spare-parts/approvals", json={
            "spare_part_id": "33333333-3333-3333-3333-333333333333",
            "approval_type": "REVISION",
            "revision": "B",
        })
        self.assertEqual(r.status_code, 422)
        self.assertEqual(r.json()["detail"]["code"], "V682_REVISION_REQUIRES_PREVIOUS")

    def test_create_revision_with_previous_succeeds(self):
        self.mock_db.execute_query.side_effect = [
            [{"approval_id": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"}],
            [_FULL_ROW_TEMPLATE.copy()],
        ]
        r = self.client.post("/api/v1/spare-parts/approvals", json={
            "spare_part_id": "33333333-3333-3333-3333-333333333333",
            "approval_type": "REVISION",
            "revision": "B",
            "previous_approval_id": "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
        })
        self.assertEqual(r.status_code, 201, r.text)


class TestV682SignoffWorkflow(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_sign_engineering_pending_eng_ok(self):
        # SELECT status — PENDING_ENG
        # execute_non_query UPDATE (returns int)
        # SELECT full row
        self.mock_db.execute_query.side_effect = [
            [{"status": "PENDING_ENG", "current_step": "PENDING_ENG"}],
            [dict(_FULL_ROW_TEMPLATE, status="PENDING_QC", current_step="PENDING_QC",
                  engineering_lead_id="11111111-1111-1111-1111-111111111111",
                  engineering_signed_at="2026-06-03T11:00:00")],
        ]
        self.mock_db.execute_non_query.return_value = 1
        r = self.client.post(
            "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/sign-engineering",
            json={"notes": "OK"},
        )
        self.assertEqual(r.status_code, 200, r.text)
        body = r.json()
        self.assertEqual(body["current_step"], "PENDING_QC")

    def test_sign_engineering_out_of_order_rejected(self):
        # Estado actual = PENDING_QC pero llamamos sign-engineering → 409
        self.mock_db.execute_query.return_value = [
            {"status": "PENDING_QC", "current_step": "PENDING_QC"},
        ]
        r = self.client.post(
            "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/sign-engineering",
            json={},
        )
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.json()["detail"]["code"], "V682_OUT_OF_ORDER")

    def test_sign_quality_after_engineering_ok(self):
        self.mock_db.execute_query.side_effect = [
            [{"status": "PENDING_QC", "current_step": "PENDING_QC"}],
            [dict(_FULL_ROW_TEMPLATE, status="PENDING_COMP", current_step="PENDING_COMP",
                  quality_lead_id="11111111-1111-1111-1111-111111111111",
                  quality_signed_at="2026-06-03T12:00:00")],
        ]
        self.mock_db.execute_non_query.return_value = 1
        r = self.client.post(
            "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/sign-quality",
            json={},
        )
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.json()["current_step"], "PENDING_COMP")

    def test_sign_compliance_finalizes_to_approved(self):
        self.mock_db.execute_query.side_effect = [
            [{"status": "PENDING_COMP", "current_step": "PENDING_COMP"}],
            [dict(_FULL_ROW_TEMPLATE, status="APPROVED", current_step="APPROVED",
                  compliance_id="11111111-1111-1111-1111-111111111111",
                  compliance_signed_at="2026-06-03T13:00:00",
                  approval_date="2026-06-03T13:00:00")],
        ]
        self.mock_db.execute_non_query.return_value = 1
        r = self.client.post(
            "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/sign-compliance",
            json={},
        )
        self.assertEqual(r.status_code, 200, r.text)
        body = r.json()
        self.assertEqual(body["status"], "APPROVED")
        self.assertEqual(body["current_step"], "APPROVED")
        self.assertIsNotNone(body["approval_date"])

    def test_skip_step_to_compliance_directly_rejected(self):
        # Crear approval (PENDING_ENG) y saltar a sign-compliance → 409
        self.mock_db.execute_query.return_value = [
            {"status": "PENDING_ENG", "current_step": "PENDING_ENG"},
        ]
        r = self.client.post(
            "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/sign-compliance",
            json={},
        )
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.json()["detail"]["code"], "V682_OUT_OF_ORDER")

    def test_cannot_sign_already_approved(self):
        self.mock_db.execute_query.return_value = [
            {"status": "APPROVED", "current_step": "APPROVED"},
        ]
        r = self.client.post(
            "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/sign-engineering",
            json={},
        )
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.json()["detail"]["code"], "V682_ALREADY_APPROVED")


class TestV682RejectByDirector(unittest.TestCase):

    def test_director_can_reject_pending_eng(self):
        client, mock_db = _make_client(security_level=7)
        mock_db.execute_query.side_effect = [
            [{"status": "PENDING_ENG"}],
            [dict(_FULL_ROW_TEMPLATE, status="REJECTED", current_step="REJECTED",
                  rejection_reason="Diseño no cumple PPAP §4.3 — falta MSA Gauge R&R")],
        ]
        mock_db.execute_non_query.return_value = 1
        try:
            r = client.post(
                "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/reject",
                json={"rejection_reason": "Diseño no cumple PPAP §4.3 — falta MSA Gauge R&R"},
            )
            self.assertEqual(r.status_code, 200, r.text)
            body = r.json()
            self.assertEqual(body["status"], "REJECTED")
        finally:
            from app.main import app
            app.dependency_overrides.clear()

    def test_non_director_cannot_reject(self):
        client, _ = _make_client(security_level=4)
        try:
            r = client.post(
                "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/reject",
                json={"rejection_reason": "Razón válida con bastante texto > 20 chars"},
            )
            # L4 < L7 → 403
            self.assertEqual(r.status_code, 403)
        finally:
            from app.main import app
            app.dependency_overrides.clear()

    def test_director_cannot_reject_already_approved(self):
        client, mock_db = _make_client(security_level=7)
        mock_db.execute_query.return_value = [{"status": "APPROVED"}]
        try:
            r = client.post(
                "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/reject",
                json={"rejection_reason": "Razón válida con bastante texto > 20 chars"},
            )
            self.assertEqual(r.status_code, 409)
            self.assertEqual(r.json()["detail"]["code"], "V682_CANNOT_REJECT_APPROVED")
        finally:
            from app.main import app
            app.dependency_overrides.clear()

    def test_reject_short_reason_422(self):
        client, _ = _make_client(security_level=7)
        try:
            r = client.post(
                "/api/v1/spare-parts/approvals/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/reject",
                json={"rejection_reason": "short"},
            )
            self.assertEqual(r.status_code, 422)
        finally:
            from app.main import app
            app.dependency_overrides.clear()


class TestV682Pending(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_pending_returns_list(self):
        self.mock_db.execute_query.return_value = [
            dict(_FULL_ROW_TEMPLATE),
        ]
        r = self.client.get("/api/v1/spare-parts/approvals/pending")
        self.assertEqual(r.status_code, 200, r.text)
        body = r.json()
        self.assertIsInstance(body, list)
        self.assertEqual(len(body), 1)

    def test_pending_filters_by_step(self):
        self.mock_db.execute_query.return_value = []
        r = self.client.get("/api/v1/spare-parts/approvals/pending?step=PENDING_QC")
        self.assertEqual(r.status_code, 200)
        called_sql = self.mock_db.execute_query.call_args[0][0]
        self.assertIn("current_step = ?", called_sql)

    def test_pending_invalid_step_rejected(self):
        r = self.client.get("/api/v1/spare-parts/approvals/pending?step=BOGUS")
        self.assertEqual(r.status_code, 422)
        self.assertEqual(r.json()["detail"]["code"], "V682_INVALID_STEP")


if __name__ == "__main__":
    unittest.main()
