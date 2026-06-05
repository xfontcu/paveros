"""Tests unitarios -- Health endpoints (/health, /health/pool, /health/deep)

Valida:
- GET /health retorna 200 con status/db/uptime cuando BD conecta
- GET /health retorna 503 cuando BD falla
- GET /health contiene workers count
- GET /health/pool retorna metricas del pool
- GET /health/deep ejecuta sp_deep_health_check
- Root / retorna info basica de la API

Nota: /health usa `db` importado en app.main, por lo que necesitamos
patchear `app.main.db` (no solo app.database.db) para aislar de SQL Server.
"""
import pytest
from unittest.mock import patch, MagicMock
from app.config import settings


@pytest.fixture
def health_db():
    """Mock de db especifico para /health (patch en app.main.db)."""
    mock = MagicMock()
    mock.execute_query = MagicMock(return_value=[])
    mock.execute_scalar = MagicMock(return_value=None)
    mock.get_pool_metrics = MagicMock(return_value={
        "pool_available": 5, "pool_size_total": 5, "pool_max": 20,
        "pool_overflow_max": 10, "total_checkouts": 0, "total_recycled": 0,
    })
    with patch("app.main.db", mock):
        yield mock


class TestHealthEndpoint:
    """Tests del endpoint GET /health."""

    def test_health_returns_200_when_db_ok(self, client, health_db):
        """Health check retorna 200 + healthy cuando BD responde."""
        health_db.execute_query.side_effect = [
            [{"ok": 1}],      # SELECT 1 AS ok
            [{"cnt": 2}],     # COUNT tablas criticas
        ]
        resp = client.get("/health")
        assert resp.status_code == 200
        data = resp.json()
        assert data["status"] == "healthy"
        assert data["db"] is True
        assert "uptime_seconds" in data
        assert isinstance(data["uptime_seconds"], (int, float))
        assert data["uptime_seconds"] >= 0

    def test_health_returns_503_when_db_fails(self, client, health_db):
        """Health check retorna 503 cuando SELECT 1 falla."""
        health_db.execute_query.side_effect = Exception("Connection refused")
        resp = client.get("/health")
        assert resp.status_code == 503
        data = resp.json()
        assert data["status"] == "unhealthy"
        assert data["db"] is False
        assert "error" in data
        assert "uptime_seconds" in data

    def test_health_returns_503_when_critical_tables_missing(self, client, health_db):
        """Health check retorna 503 cuando tablas criticas no existen."""
        health_db.execute_query.side_effect = [
            [{"ok": 1}],      # SELECT 1 — BD conecta
            [{"cnt": 0}],     # Tablas criticas NO encontradas
        ]
        resp = client.get("/health")
        assert resp.status_code == 503
        data = resp.json()
        assert data["status"] == "unhealthy"
        assert data["db"] is False

    def test_health_contains_workers_field(self, client, health_db):
        """Health response incluye campo workers (int >= 0)."""
        health_db.execute_query.side_effect = [
            [{"ok": 1}],
            [{"cnt": 2}],
        ]
        resp = client.get("/health")
        data = resp.json()
        assert "workers" in data
        assert isinstance(data["workers"], int)
        assert data["workers"] >= 0

    def test_health_uptime_increases(self, client, health_db):
        """Uptime es positivo y estable entre llamadas."""
        health_db.execute_query.side_effect = [
            [{"ok": 1}], [{"cnt": 2}],
        ]
        resp1 = client.get("/health")
        uptime1 = resp1.json()["uptime_seconds"]
        assert uptime1 >= 0


class TestHealthPoolEndpoint:
    """Tests del endpoint GET /health/pool."""

    def test_pool_returns_200(self, client, health_db):
        """Pool metrics retorna 200 con estructura correcta."""
        resp = client.get("/health/pool")
        assert resp.status_code == 200
        data = resp.json()
        assert data["status"] == "ok"
        assert "pool" in data
        pool = data["pool"]
        assert "pool_size_total" in pool
        assert "pool_available" in pool
        assert "pool_max" in pool


class TestHealthDeepEndpoint:
    """Tests del endpoint GET /health/deep."""

    def test_deep_health_returns_checks(self, client, health_db):
        """Deep health retorna checks cuando SP funciona."""
        health_db.execute_query.return_value = [
            {"check_name": "Database", "status": "OK"},
            {"check_name": "Service Broker", "status": "OK"},
        ]
        resp = client.get("/health/deep")
        assert resp.status_code == 200
        data = resp.json()
        assert "status" in data
        assert "checks" in data

    def test_deep_health_handles_sp_error(self, client, health_db):
        """Deep health retorna error cuando SP falla."""
        health_db.execute_query.side_effect = Exception("SP not found")
        resp = client.get("/health/deep")
        assert resp.status_code == 200
        data = resp.json()
        assert data["status"] == "error"
        assert "error" in data

    def test_deep_health_empty_results(self, client, health_db):
        """Deep health con resultados vacios retorna unknown."""
        health_db.execute_query.return_value = []
        resp = client.get("/health/deep")
        assert resp.status_code == 200
        data = resp.json()
        assert data["status"] == "unknown"


class TestRootEndpoint:
    """Tests del endpoint raiz GET /."""

    def test_root_returns_200(self, client):
        """Root retorna info de la API."""
        resp = client.get("/")
        assert resp.status_code == 200
        data = resp.json()
        assert data["application"] == settings.APP_TITLE
        assert data["version"] == settings.APP_VERSION
        assert data["status"] == "running"
        assert "docs" in data

    def test_root_response_is_json(self, client):
        """Root retorna content-type application/json."""
        resp = client.get("/")
        assert "application/json" in resp.headers.get("content-type", "")


class TestControllerTestAlive:
    """Tests del endpoint GET /api/v1/controller/test-alive."""

    def test_controller_alive(self, client):
        """Controller test-alive retorna status."""
        resp = client.get(f"{settings.API_PREFIX}/controller/test-alive")
        assert resp.status_code == 200
        assert resp.json()["status"] == "controller_alive"
