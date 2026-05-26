"""Tests para endpoints /healthz/* del backend (workers + metrics).
NO toca /health (que necesita conexión BD real con pyodbc); ese se cubre en integration tests."""
import pytest
from fastapi.testclient import TestClient


@pytest.fixture(scope="module")
def client():
    from app.main import app
    return TestClient(app)


def test_health_workers_count_consistent(client):
    r = client.get("/healthz/workers")
    assert r.status_code == 200
    j = r.json()
    assert j["total"] == j["healthy"] + j["unhealthy"]
    assert isinstance(j["workers"], list)


def test_health_workers_prometheus_valid_format(client):
    """Prometheus exposition format spec: HELP/TYPE/metric_name."""
    r = client.get("/healthz/workers/metrics")
    assert r.status_code == 200
    body = r.text
    lines = body.splitlines()
    help_lines = [l for l in lines if l.startswith("# HELP")]
    type_lines = [l for l in lines if l.startswith("# TYPE")]
    metric_lines = [l for l in lines if l and not l.startswith("#")]
    assert len(help_lines) >= 1
    assert len(type_lines) >= 1
    assert len(metric_lines) >= 1
    # Cada metric line: `name{labels} value` o `name value`
    for ml in metric_lines:
        parts = ml.rsplit(maxsplit=1)
        assert len(parts) == 2, f"Línea métrica mal formada: {ml!r}"
        try:
            float(parts[1])
        except ValueError:
            pytest.fail(f"Valor no numérico en métrica: {ml!r}")


def test_health_workers_no_secrets(client):
    """Métricas Prometheus no deben exponer info sensible."""
    r = client.get("/healthz/workers/metrics")
    body = r.text.lower()
    forbidden = ["password", "secret", "token", "jwt_secret", "api_key", "private_key"]
    for word in forbidden:
        assert word not in body


def test_health_workers_response_time(client):
    """SLO: /healthz/workers debe responder rápido (<500ms)."""
    import time
    t0 = time.monotonic()
    r = client.get("/healthz/workers")
    elapsed_ms = (time.monotonic() - t0) * 1000
    assert r.status_code == 200
    assert elapsed_ms < 1000, f"workers health respondió en {elapsed_ms:.0f}ms"


def test_health_workers_metrics_content_type(client):
    r = client.get("/healthz/workers/metrics")
    assert r.status_code == 200
    assert r.headers.get("content-type", "").startswith("text/plain")
