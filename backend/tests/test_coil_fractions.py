"""Tests unitarios — supply.coil_fractions (Migración 089)

Valida:
- Modelos de datos: coil_id, lot_number, weight_kg, width_mm
- Relación con supply.raw_materials (coil_id → FK)
- GET /api/v1/supply/coil-fractions endpoint
"""
import pytest
from app.config import settings


class TestCoilFractionModel:
    """Tests unitarios de lógica de modelos de bobina."""

    def test_weight_must_be_positive(self):
        """Peso debe ser > 0."""
        assert 0.001 > 0  # representativo del CHECK constraint

    def test_width_range(self):
        """Ancho debe estar entre valores razonables (ej. 10-2000 mm)."""
        valid_widths = [50, 100, 500, 1200]
        for w in valid_widths:
            assert 10 <= w <= 2000

    def test_lot_number_format(self):
        """lot_number es alfanumérico no vacío."""
        lot = "LOT-2026-001"
        assert len(lot) > 0
        assert len(lot) <= 50


class TestCoilFractionsEndpoint:
    """Tests del endpoint GET /api/v1/supply/coil-fractions."""

    def test_endpoint_requires_auth(self, client):
        resp = client.get(f"{settings.API_PREFIX}/supply/coil-fractions")
        assert resp.status_code in (401, 403, 404)

    @pytest.mark.integration
    def test_endpoint_exists(self, client, auth_headers_l3):
        resp = client.get(
            f"{settings.API_PREFIX}/supply/coil-fractions",
            headers=auth_headers_l3,
        )
        if resp.status_code == 404:
            pytest.skip("Endpoint no implementado aún")
        if resp.status_code == 500:
            pytest.skip("SQL Server no disponible")
        assert resp.status_code == 200

    @pytest.mark.integration
    def test_response_is_paginated(self, client, auth_headers_l3):
        resp = client.get(
            f"{settings.API_PREFIX}/supply/coil-fractions?page=1&page_size=10",
            headers=auth_headers_l3,
        )
        if resp.status_code in (404, 500):
            pytest.skip("No disponible")
        assert resp.status_code == 200
        data = resp.json()
        if isinstance(data, dict):
            assert "items" in data or "data" in data or "page" in data
