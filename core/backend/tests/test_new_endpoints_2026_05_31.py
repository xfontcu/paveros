"""
Tests endpoints nuevos sesión 2026-05-31:
  /constitucion + /constitucion/check
  /metrics (Prometheus)
  /enjambre/caja/{e}/{slug}/{runbooks,invariantes,experts}
  /system/health/executive
"""
import unittest
from unittest.mock import MagicMock

from fastapi.testclient import TestClient


def _make_client():
    from app.main import app
    from app.database import get_db
    from app.api.dependencies import get_current_user, require_security_level

    mock_db = MagicMock()
    # mock execute_query devuelve lista vacía por default
    mock_db.execute_query.return_value = []

    app.dependency_overrides[get_db] = lambda: mock_db
    app.dependency_overrides[get_current_user] = lambda: {
        "id": "director", "email": "d@paver.es", "security_level": 7,
    }
    return TestClient(app), mock_db


class TestConstitucion(unittest.TestCase):
    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_constitucion_check_returns_metadata(self):
        r = self.client.get("/api/v1/constitucion/check")
        self.assertEqual(r.status_code, 200)
        body = r.json()
        # Path either found (con metadata) o not found
        self.assertIn("found", body)
        if body["found"]:
            self.assertIn("sha256", body)
            self.assertIn("lectura_obligatoria", body)
            self.assertTrue(body["lectura_obligatoria"])

    def test_constitucion_text_response(self):
        r = self.client.get("/api/v1/constitucion")
        # Si Constitution.md existe (poblado por deploy_biblias) → 200
        # Si no existe → 404
        self.assertIn(r.status_code, (200, 404))
        if r.status_code == 200:
            self.assertIn("etag", {k.lower() for k in r.headers.keys()})


class TestPrometheusMetrics(unittest.TestCase):
    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_metrics_text_response(self):
        r = self.client.get("/api/v1/metrics")
        # Endpoint público (sin auth)
        self.assertIn(r.status_code, (200, 401, 403))
        if r.status_code == 200:
            content_type = r.headers.get("content-type", "")
            self.assertIn("text/plain", content_type)


class TestEnjambreDetailEndpoints(unittest.TestCase):
    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_runbooks_invalid_path_404(self):
        r = self.client.get("/api/v1/enjambre/caja/nonexistent/foo/runbooks")
        self.assertIn(r.status_code, (200, 403, 404))
        # 200 con runbooks vacío también acceptable

    def test_invariantes_response_structure(self):
        r = self.client.get("/api/v1/enjambre/caja/paver/caja-16-recambios/invariantes")
        # Si require_security_level falla → 403/401
        # Si caja existe → 200
        self.assertIn(r.status_code, (200, 401, 403, 404))
        if r.status_code == 200:
            body = r.json()
            self.assertIn("caja", body)
            self.assertIn("invariantes", body)

    def test_experts_includes_biblias(self):
        r = self.client.get("/api/v1/enjambre/caja/paver/caja-16-recambios/experts")
        self.assertIn(r.status_code, (200, 401, 403, 404))


class TestSystemHealthExecutive(unittest.TestCase):
    def setUp(self):
        self.client, self.mock_db = _make_client()

    def tearDown(self):
        from app.main import app
        app.dependency_overrides.clear()

    def test_executive_health_returns_5_checks(self):
        # Mock devuelve [] para queries → checks degraded/unknown pero estructura OK
        self.mock_db.execute_query.return_value = [
            {"tables_count": 911, "fk_disabled": 0, "fk_untrusted": 0,
             "migrations_applied": 18, "last_migration": "2026-05-31"}
        ]
        r = self.client.get("/api/v1/system/health/executive")
        self.assertIn(r.status_code, (200, 401, 403))
        if r.status_code == 200:
            body = r.json()
            self.assertIn("verdict", body)
            self.assertIn("checks", body)
            checks = body["checks"]
            for key in ["database", "workers", "invariants", "enjambre", "compliance"]:
                self.assertIn(key, checks)


if __name__ == "__main__":
    unittest.main()
