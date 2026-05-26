"""Tests para /healthz/workers + /healthz/workers/metrics — sin SQL."""
from fastapi.testclient import TestClient
import pytest


@pytest.fixture(scope="module")
def client():
    from app.main import app
    return TestClient(app)


def test_workers_health_json(client):
    r = client.get("/healthz/workers")
    assert r.status_code == 200
    j = r.json()
    # Estructura esperada
    assert isinstance(j, dict)
    assert "total" in j
    assert "healthy" in j
    assert "unhealthy" in j
    assert "workers" in j
    assert isinstance(j["workers"], list)
    # total == healthy + unhealthy
    assert j["total"] == j["healthy"] + j["unhealthy"]


def test_workers_health_metrics_prometheus_format(client):
    r = client.get("/healthz/workers/metrics")
    assert r.status_code == 200
    assert r.headers.get("content-type", "").startswith("text/plain")
    body = r.text
    # Prometheus exposition format
    assert "# HELP paverbd_worker_up" in body
    assert "# TYPE paverbd_worker_up gauge" in body
    assert "paverbd_worker_total" in body
    assert "paverbd_worker_healthy" in body


def test_workers_health_response_time_under_500ms(client):
    """SLO: workers health debe responder rápido (<500ms)."""
    import time
    t0 = time.monotonic()
    r = client.get("/healthz/workers")
    elapsed_ms = (time.monotonic() - t0) * 1000
    assert r.status_code == 200
    assert elapsed_ms < 500, f"workers health respondió en {elapsed_ms:.0f}ms (target <500ms)"


def test_workers_metrics_no_secrets_exposed(client):
    """Métricas Prometheus no deben exponer info sensible."""
    r = client.get("/healthz/workers/metrics")
    body = r.text.lower()
    forbidden = ["password", "secret", "token", "jwt_secret", "api_key", "private_key"]
    for word in forbidden:
        assert word not in body, f"Métricas exponen palabra sensible: {word}"
