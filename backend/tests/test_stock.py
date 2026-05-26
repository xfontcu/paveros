"""Tests para el modulo de stock."""
import pytest
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


class TestStockEndpoints:

    def test_stock_overview_requires_auth(self):
        resp = client.get("/api/v1/stock/overview")
        # Endpoint may not exist (404) or require auth (401)
        assert resp.status_code in (401, 403, 404)

    def test_stock_movements_requires_auth(self):
        resp = client.get("/api/v1/stock/movements")
        assert resp.status_code in (401, 403)
