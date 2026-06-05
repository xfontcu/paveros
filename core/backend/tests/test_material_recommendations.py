"""
Tests endpoint /engineering/material-recommendations (V599+V600 Director 2026-05-30).

Cobertura:
  - Filtros: stamped_material_family (req) + operation + max_thickness
  - Endpoint /for-die/{die_id}:
    * Die sin stamping_material_id → message + items=[]
    * Die con material válido → recomendaciones aplicables
    * Die inexistente → 404
  - Ordering por priority_rank + operation

Diseño:
  - FastAPI TestClient + override get_db dependency
  - Mock db.execute_query side_effect
  - Sin BD real

Ejecutar:
  cd F:/PaverOS/backend
  python -m pytest tests/test_material_recommendations.py -v
"""

import unittest
from unittest.mock import MagicMock

from fastapi.testclient import TestClient


def _make_client():
    """Construye TestClient mínimo con app + override deps."""
    from app.main import app
    from app.database import get_db
    from app.api.dependencies import get_current_user

    mock_db = MagicMock()
    app.dependency_overrides[get_db] = lambda: mock_db
    app.dependency_overrides[get_current_user] = lambda: {
        "id": "11111111-1111-1111-1111-111111111111",
        "username": "test_director",
        "company_id": "22222222-2222-2222-2222-222222222222",
        "security_level": 7,
    }
    return TestClient(app), mock_db


class TestMaterialRecommendationsEndpoint(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_requires_stamped_material_family_param(self):
        r = self.client.get("/api/v1/engineering/material-recommendations")
        # Sin family debe dar 422 validation error
        self.assertEqual(r.status_code, 422)

    def test_returns_recommendations_for_family(self):
        self.mock_db.execute_query.return_value = [
            {"id": "x1", "stamped_material_family": "ALUMINIUM",
             "component_operation": "CUT",
             "recommended_steel_grade": "1.2379",
             "recommended_coating": "DLC", "priority_rank": 1,
             "rationale": "Aluminio: DLC evita pegado.",
             "max_thickness_mm": 6.0, "signed_by_expert": None,
             "signed_at": None},
        ]
        r = self.client.get(
            "/api/v1/engineering/material-recommendations",
            params={"stamped_material_family": "aluminium"},
        )
        self.assertEqual(r.status_code, 200)
        body = r.json()
        self.assertEqual(body["total"], 1)
        self.assertEqual(body["family"], "ALUMINIUM")  # uppercased
        self.assertEqual(body["items"][0]["recommended_coating"], "DLC")

    def test_filter_by_operation(self):
        self.mock_db.execute_query.return_value = []
        r = self.client.get(
            "/api/v1/engineering/material-recommendations",
            params={"stamped_material_family": "STAINLESS", "operation": "DRAW"},
        )
        self.assertEqual(r.status_code, 200)
        # Verificar que la query incluyó component_operation = ?
        called_sql = self.mock_db.execute_query.call_args[0][0]
        self.assertIn("component_operation = ?", called_sql)
        called_params = self.mock_db.execute_query.call_args[0][1]
        self.assertIn("DRAW", called_params)

    def test_invalid_operation_rejected(self):
        # Operation no whitelisted
        r = self.client.get(
            "/api/v1/engineering/material-recommendations",
            params={"stamped_material_family": "CARBON_STEEL", "operation": "EXPLODE"},
        )
        # Patrón no permite → 422
        self.assertEqual(r.status_code, 422)

    def test_for_die_returns_404_when_die_not_found(self):
        self.mock_db.execute_query.return_value = []
        r = self.client.get(
            "/api/v1/engineering/material-recommendations/for-die/missing-id"
        )
        self.assertEqual(r.status_code, 404)

    def test_for_die_returns_message_when_no_stamping_material(self):
        self.mock_db.execute_query.return_value = [{
            "id": "d1", "die_number": "D-001",
            "stamping_material_id": None,
            "material_code": None, "material_name": None,
            "material_family": None, "typical_thickness_max_mm": None,
        }]
        r = self.client.get(
            "/api/v1/engineering/material-recommendations/for-die/d1"
        )
        self.assertEqual(r.status_code, 200)
        body = r.json()
        self.assertIn("message", body)
        self.assertEqual(body["items"], [])
        self.assertIsNone(body["stamping_material_id"])

    def test_for_die_returns_recommendations(self):
        # Primera query: die info · Segunda query: recomendaciones
        self.mock_db.execute_query.side_effect = [
            [{
                "id": "d2", "die_number": "D-002",
                "stamping_material_id": "mat1",
                "material_code": "AL-5083", "material_name": "Aluminio 5083",
                "material_family": "ALUMINIUM",
                "typical_thickness_max_mm": 8.0,
            }],
            [{
                "stamped_material_family": "ALUMINIUM",
                "component_operation": "CUT",
                "recommended_steel_grade": "1.2379",
                "recommended_coating": "DLC", "priority_rank": 1,
                "rationale": "test", "max_thickness_mm": 6.0,
            }],
        ]
        r = self.client.get(
            "/api/v1/engineering/material-recommendations/for-die/d2"
        )
        self.assertEqual(r.status_code, 200)
        body = r.json()
        self.assertEqual(body["material_family"], "ALUMINIUM")
        self.assertEqual(body["total"], 1)
        self.assertEqual(body["items"][0]["recommended_coating"], "DLC")


class TestMaterialRecommendationsAIEnrich(unittest.TestCase):

    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def _payload(self):
        return {
            "stamped_material_family": "ALUMINIUM",
            "component_operation": "CUT",
            "base_steel_grade": "1.2379",
            "base_coating": "DLC",
            "sheet_thickness_mm": 4.0,
            "expected_cycles": 500_000,
            "customer_segment": "automoción",
        }

    def test_ai_enrich_graceful_fallback_when_ollama_down(self):
        # No mock httpx → connect refused → ollama_available=false
        # (asumimos Ollama no corriendo en :11434 durante tests)
        import os
        os.environ["OLLAMA_BASE_URL"] = "http://localhost:65535"  # puerto cerrado
        r = self.client.post(
            "/api/v1/engineering/material-recommendations/ai-enrich",
            json=self._payload(),
        )
        self.assertEqual(r.status_code, 200)
        body = r.json()
        self.assertFalse(body["ollama_available"])
        self.assertIsNone(body["ai_enrichment"])
        self.assertEqual(body["base"]["stamped_material_family"], "ALUMINIUM")

    def test_ai_enrich_validates_input(self):
        # Missing required field → 422
        r = self.client.post(
            "/api/v1/engineering/material-recommendations/ai-enrich",
            json={"stamped_material_family": "AL"},  # missing component_operation
        )
        self.assertEqual(r.status_code, 422)

    def test_ai_enrich_rejects_excessive_thickness(self):
        payload = self._payload()
        payload["sheet_thickness_mm"] = 999.0  # >50 max
        r = self.client.post(
            "/api/v1/engineering/material-recommendations/ai-enrich",
            json=payload,
        )
        self.assertEqual(r.status_code, 422)


if __name__ == "__main__":
    unittest.main()
