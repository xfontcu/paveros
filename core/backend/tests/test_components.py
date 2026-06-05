"""Tests para el módulo de componentes."""
import pytest
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


class TestComponentsEndpoints:

    def test_list_components_requires_auth(self):
        resp = client.get("/api/v1/components/")
        assert resp.status_code in (401, 403)

    def test_create_component_requires_auth(self):
        resp = client.post("/api/v1/components/", json={"name": "test"})
        assert resp.status_code in (401, 403)
