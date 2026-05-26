"""Tests para el modulo de ordenes de trabajo."""
import pytest
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


class TestWorkOrderEndpoints:

    def test_list_work_orders_requires_auth(self):
        resp = client.get("/api/v1/work-orders/")
        assert resp.status_code in (401, 403)

    def test_create_work_order_requires_auth(self):
        resp = client.post("/api/v1/work-orders/", json={"description": "test"})
        assert resp.status_code in (401, 403)

    def test_complete_work_order_requires_auth(self):
        # complete endpoint is POST, not PUT
        resp = client.post("/api/v1/work-orders/00000000-0000-0000-0000-000000000000/complete")
        assert resp.status_code in (401, 403)
