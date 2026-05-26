"""Tests para el módulo de troqueles (dies)."""
import pytest
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


class TestDiesEndpoints:
    """Tests básicos de endpoints de troqueles."""

    def test_list_dies_requires_auth(self):
        resp = client.get("/api/v1/dies/")
        assert resp.status_code in (401, 403)

    def test_create_die_requires_auth(self):
        resp = client.post("/api/v1/dies/", json={"die_number": "M-9999"})
        assert resp.status_code in (401, 403)

    def test_get_nonexistent_die_returns_404_or_401(self):
        resp = client.get("/api/v1/dies/00000000-0000-0000-0000-000000000000")
        assert resp.status_code in (401, 403, 404)
