"""Tests V681 IATF Recambios R3 — lot traceability FIFO.

Cobertura mockeada (sin BD real):
  - POST /spare-parts/lot-trace: insufficient stock 409, formato lote 422, OK 201
  - GET single: 404 cross-company (RLS filter), OK 200
  - GET por spare: ordenado por fifo_position
  - POST /return: ya devuelto 409, OK 200
  - Pool reset critical: cross-tenant leak con TestClient.dependency_overrides reset

Ejecutar:
  cd F:/PaverOS/GrupoPaver/core/backend
  python -m pytest tests/test_v681_lot_traceability.py -v
"""
import unittest
from unittest.mock import MagicMock

from fastapi.testclient import TestClient


def _make_client(
    company_id: str = "11111111-1111-1111-1111-111111111111",
    staff_id: str = "22222222-2222-2222-2222-222222222222",
    security_level: int = 4,
):
    """TestClient con app + overrides de get_db + get_current_user."""
    from app.main import app
    from app.database import get_db
    from app.api.dependencies import get_current_user

    mock_db = MagicMock()
    app.dependency_overrides[get_db] = lambda: mock_db
    app.dependency_overrides[get_current_user] = lambda: {
        "staff_id": staff_id,
        "email": "test@paver.es",
        "company_id": company_id,
        "security_level": security_level,
        "permissions": [],
        "role_code": "ROL01",
    }
    return TestClient(app), mock_db


_VALID_CREATE_PAYLOAD = {
    "spare_part_id": "33333333-3333-3333-3333-333333333333",
    "customer_id": "44444444-4444-4444-4444-444444444444",
    "production_lot": "PAV-12345-AB12",
    "customer_po_number": "PO-2026-001",
    "quantity_shipped": 5,
    "ship_address_country": "ES",
    "ship_carrier": "DHL",
    "ship_tracking_ref": "1Z999",
}


class TestV681LotTraceCreate(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_create_lot_trace_success(self):
        # Query 1: spare_part exists con available_qty=100
        # Query 2: INSERT OUTPUT
        self.mock_db.execute_query.side_effect = [
            [{"id": _VALID_CREATE_PAYLOAD["spare_part_id"], "available_qty": 100, "company_id": "c1"}],
            [{
                "lot_trace_id": "55555555-5555-5555-5555-555555555555",
                "fifo_position": 1,
                "shipped_at": "2026-06-03T10:00:00",
                "created_at": "2026-06-03T10:00:00",
            }],
        ]
        r = self.client.post("/api/v1/spare-parts/lot-trace", json=_VALID_CREATE_PAYLOAD)
        self.assertEqual(r.status_code, 201, r.text)
        body = r.json()
        self.assertEqual(body["lot_trace_id"], "55555555-5555-5555-5555-555555555555")
        self.assertEqual(body["fifo_position"], 1)
        self.assertEqual(body["quantity_shipped"], 5)

    def test_create_rejects_insufficient_stock(self):
        # available_qty=2 < quantity_shipped=5 → 409
        self.mock_db.execute_query.side_effect = [
            [{"id": _VALID_CREATE_PAYLOAD["spare_part_id"], "available_qty": 2, "company_id": "c1"}],
        ]
        r = self.client.post("/api/v1/spare-parts/lot-trace", json=_VALID_CREATE_PAYLOAD)
        self.assertEqual(r.status_code, 409)
        body = r.json()
        # detail viene como dict con code dentro
        detail = body.get("detail", {})
        self.assertEqual(detail.get("code"), "V681_INSUFFICIENT_STOCK")
        self.assertEqual(detail.get("available_qty"), 2)

    def test_create_404_when_spare_not_found(self):
        # spare_part no encontrado (RLS filtra cross-company) → 404
        self.mock_db.execute_query.side_effect = [[]]
        r = self.client.post("/api/v1/spare-parts/lot-trace", json=_VALID_CREATE_PAYLOAD)
        self.assertEqual(r.status_code, 404)

    def test_create_rejects_invalid_production_lot(self):
        payload = dict(_VALID_CREATE_PAYLOAD)
        payload["production_lot"] = "bad-lot"
        r = self.client.post("/api/v1/spare-parts/lot-trace", json=payload)
        self.assertEqual(r.status_code, 422)

    def test_create_rejects_negative_quantity(self):
        payload = dict(_VALID_CREATE_PAYLOAD)
        payload["quantity_shipped"] = 0
        r = self.client.post("/api/v1/spare-parts/lot-trace", json=payload)
        self.assertEqual(r.status_code, 422)

    def test_create_rejects_invalid_country_code(self):
        payload = dict(_VALID_CREATE_PAYLOAD)
        payload["ship_address_country"] = "ESP"  # 3 chars no es alpha-2
        r = self.client.post("/api/v1/spare-parts/lot-trace", json=payload)
        self.assertEqual(r.status_code, 422)


class TestV681LotTraceRead(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_get_lot_trace_returns_404_cross_company(self):
        # RLS filtra → 0 rows
        self.mock_db.execute_query.return_value = []
        r = self.client.get(
            "/api/v1/spare-parts/lot-trace/55555555-5555-5555-5555-555555555555"
        )
        self.assertEqual(r.status_code, 404)

    def test_get_lot_trace_returns_record(self):
        self.mock_db.execute_query.return_value = [{
            "lot_trace_id": "55555555-5555-5555-5555-555555555555",
            "spare_part_id": "33333333-3333-3333-3333-333333333333",
            "customer_id": "44444444-4444-4444-4444-444444444444",
            "production_lot": "PAV-12345-AB12",
            "customer_po_number": "PO-2026-001",
            "quantity_shipped": 5,
            "fifo_position": 17,
            "shipped_at": "2026-06-03T10:00:00",
            "returned_at": None,
            "returned_reason": None,
            "ship_address_country": "ES",
            "ship_carrier": "DHL",
            "ship_tracking_ref": "1Z999",
            "company_id": "11111111-1111-1111-1111-111111111111",
            "created_at": "2026-06-03T10:00:00",
        }]
        r = self.client.get(
            "/api/v1/spare-parts/lot-trace/55555555-5555-5555-5555-555555555555"
        )
        self.assertEqual(r.status_code, 200, r.text)
        body = r.json()
        self.assertEqual(body["fifo_position"], 17)
        self.assertEqual(body["production_lot"], "PAV-12345-AB12")

    def test_list_by_spare_ordered_by_fifo(self):
        # Mock devuelve rows ordenadas — el endpoint solo pasa al cliente
        self.mock_db.execute_query.return_value = [
            {
                "lot_trace_id": "11111111-1111-1111-1111-111111111111",
                "spare_part_id": "33333333-3333-3333-3333-333333333333",
                "customer_id": None, "production_lot": "PAV-1234-AA",
                "customer_po_number": None, "quantity_shipped": 1, "fifo_position": 1,
                "shipped_at": "2026-06-01T10:00:00", "returned_at": None,
                "returned_reason": None, "ship_address_country": None,
                "ship_carrier": None, "ship_tracking_ref": None,
                "company_id": "11111111-1111-1111-1111-111111111111",
                "created_at": "2026-06-01T10:00:00",
            },
            {
                "lot_trace_id": "22222222-2222-2222-2222-222222222222",
                "spare_part_id": "33333333-3333-3333-3333-333333333333",
                "customer_id": None, "production_lot": "PAV-1234-BB",
                "customer_po_number": None, "quantity_shipped": 2, "fifo_position": 2,
                "shipped_at": "2026-06-02T10:00:00", "returned_at": None,
                "returned_reason": None, "ship_address_country": None,
                "ship_carrier": None, "ship_tracking_ref": None,
                "company_id": "11111111-1111-1111-1111-111111111111",
                "created_at": "2026-06-02T10:00:00",
            },
        ]
        r = self.client.get(
            "/api/v1/spare-parts/lot-trace/spare/33333333-3333-3333-3333-333333333333"
        )
        self.assertEqual(r.status_code, 200, r.text)
        body = r.json()
        self.assertIsInstance(body, list)
        self.assertEqual(body[0]["fifo_position"], 1)
        self.assertEqual(body[1]["fifo_position"], 2)
        # Verificar que el SQL incluye ORDER BY fifo_position ASC
        called_sql = self.mock_db.execute_query.call_args[0][0]
        self.assertIn("ORDER BY fifo_position ASC", called_sql)


class TestV681LotTraceReturn(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_return_success(self):
        # Query 1: existing not yet returned
        # Query 2: UPDATE OUTPUT
        self.mock_db.execute_query.side_effect = [
            [{"id": "55555555-5555-5555-5555-555555555555", "returned_at": None}],
            [{
                "lot_trace_id": "55555555-5555-5555-5555-555555555555",
                "spare_part_id": "33333333-3333-3333-3333-333333333333",
                "customer_id": None, "production_lot": "PAV-12345-AB12",
                "customer_po_number": None, "quantity_shipped": 5, "fifo_position": 1,
                "shipped_at": "2026-06-03T10:00:00",
                "returned_at": "2026-06-04T10:00:00",
                "returned_reason": "Cliente devolvió por defecto medida",
                "ship_address_country": None, "ship_carrier": None, "ship_tracking_ref": None,
                "company_id": "c1", "created_at": "2026-06-03T10:00:00",
            }],
        ]
        r = self.client.post(
            "/api/v1/spare-parts/lot-trace/55555555-5555-5555-5555-555555555555/return",
            json={"returned_reason": "Cliente devolvió por defecto medida"},
        )
        self.assertEqual(r.status_code, 200, r.text)
        body = r.json()
        self.assertIsNotNone(body["returned_at"])

    def test_return_409_already_returned(self):
        self.mock_db.execute_query.return_value = [
            {"id": "55555555-5555-5555-5555-555555555555", "returned_at": "2026-06-03T10:00:00"}
        ]
        r = self.client.post(
            "/api/v1/spare-parts/lot-trace/55555555-5555-5555-5555-555555555555/return",
            json={"returned_reason": "Razón válida 10+ chars"},
        )
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.json()["detail"]["code"], "V681_ALREADY_RETURNED")

    def test_return_404_not_found(self):
        self.mock_db.execute_query.return_value = []
        r = self.client.post(
            "/api/v1/spare-parts/lot-trace/55555555-5555-5555-5555-555555555555/return",
            json={"returned_reason": "Razón válida 10+ chars"},
        )
        self.assertEqual(r.status_code, 404)

    def test_return_rejects_short_reason(self):
        # min_length=10 en schema
        r = self.client.post(
            "/api/v1/spare-parts/lot-trace/55555555-5555-5555-5555-555555555555/return",
            json={"returned_reason": "short"},
        )
        self.assertEqual(r.status_code, 422)


class TestV681PoolResetCrossTenantLeak(unittest.TestCase):
    """Pool reset critical: garantiza que dependency_overrides no fugan entre tenants.

    Patrón obligatorio (brief V681-V685): si Paver crea lot, Relem debe ver 404
    (RLS filter). El test valida que el override de get_current_user se resetea
    correctamente entre el primer y el segundo TestClient.
    """

    def test_pool_reset_between_tenants(self):
        from app.main import app
        # 1) Paver crea lot_trace
        client_paver, mock_db_paver = _make_client(
            company_id="aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
            staff_id="bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb",
        )
        mock_db_paver.execute_query.side_effect = [
            [{"id": _VALID_CREATE_PAYLOAD["spare_part_id"], "available_qty": 100, "company_id": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"}],
            [{
                "lot_trace_id": "99999999-9999-9999-9999-999999999999",
                "fifo_position": 42,
                "shipped_at": "2026-06-03T10:00:00",
                "created_at": "2026-06-03T10:00:00",
            }],
        ]
        r1 = client_paver.post("/api/v1/spare-parts/lot-trace", json=_VALID_CREATE_PAYLOAD)
        self.assertEqual(r1.status_code, 201, r1.text)

        # CLEAR overrides (simula request termination + pool checkin)
        app.dependency_overrides.clear()

        # 2) Relem (otra company) trata de leer → debe 404 (RLS filter mockeado)
        client_relem, mock_db_relem = _make_client(
            company_id="cccccccc-cccc-cccc-cccc-cccccccccccc",
            staff_id="dddddddd-dddd-dddd-dddd-dddddddddddd",
        )
        mock_db_relem.execute_query.return_value = []  # RLS filtra para Relem
        r2 = client_relem.get(
            "/api/v1/spare-parts/lot-trace/55555555-5555-5555-5555-555555555555"
        )
        self.assertEqual(r2.status_code, 404)

        # Verificar que el mock_db_paver NO fue llamado en el segundo request
        # (garantía no-leak: cada TestClient tiene su mock_db propio)
        first_call_count = mock_db_paver.execute_query.call_count
        # El primer cliente hizo 2 calls (lookup + insert), el segundo 1 (get)
        self.assertEqual(first_call_count, 2)
        self.assertEqual(mock_db_relem.execute_query.call_count, 1)

        app.dependency_overrides.clear()


if __name__ == "__main__":
    unittest.main()
