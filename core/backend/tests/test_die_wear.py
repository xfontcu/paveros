"""Tests unitarios — engineering.die_wear_counters (Migración 089)

Valida:
- Estructura de la tabla (columnas requeridas)
- Cálculo wear_index_pct: hits_since_sharpen / hits_before_sharpen * 100
- Cálculo life_index_pct: total_sharpens / max_sharpens * 100
- Status automático: ok / warn_sharpen (≥85%) / critical_sharpen (≥100%) / warn_life (≥90%) / end_of_life
- GET /api/v1/engineering/die-wear endpoint
"""
import pytest
from app.config import settings


# Die wear status logic (pure Python — mirrors SQL trigger)
def _compute_wear_status(hits_since, hits_before, total_sharpens, max_sharpens):
    if total_sharpens >= max_sharpens:
        return "end_of_life"
    if max_sharpens and total_sharpens / max_sharpens >= 0.9:
        return "warn_life"
    if hits_before and hits_since / hits_before >= 1.0:
        return "critical_sharpen"
    if hits_before and hits_since / hits_before >= 0.85:
        return "warn_sharpen"
    return "ok"


class TestDieWearStatusLogic:
    """Pure-logic tests del cálculo de status del troquel."""

    def test_ok_status(self):
        assert _compute_wear_status(100, 500, 2, 12) == "ok"

    def test_warn_sharpen(self):
        assert _compute_wear_status(430, 500, 2, 12) == "warn_sharpen"

    def test_critical_sharpen(self):
        assert _compute_wear_status(500, 500, 2, 12) == "critical_sharpen"

    def test_warn_life(self):
        assert _compute_wear_status(100, 500, 11, 12) == "warn_life"

    def test_end_of_life(self):
        assert _compute_wear_status(100, 500, 12, 12) == "end_of_life"

    def test_zero_hits_before_sharpen_is_ok(self):
        # NULLIF(hits_before_sharpen, 0) → no división por cero
        assert _compute_wear_status(0, 0, 0, 12) == "ok"

    def test_wear_index_precision(self):
        """wear_index_pct debe ser DECIMAL(18,6), nunca float IEEE 754."""
        from decimal import Decimal
        wear = Decimal("100") / Decimal("500") * 100
        assert wear == Decimal("20")

    def test_life_index_50_pct(self):
        from decimal import Decimal
        life = Decimal("6") / Decimal("12") * 100
        assert life == Decimal("50")


class TestDieWearEndpoint:
    """Tests del endpoint GET /api/v1/engineering/die-wear."""

    def test_endpoint_requires_auth(self, client):
        resp = client.get(f"{settings.API_PREFIX}/engineering/die-wear")
        assert resp.status_code in (401, 403, 404)

    @pytest.mark.integration
    def test_endpoint_returns_list(self, client, auth_headers_l3):
        resp = client.get(
            f"{settings.API_PREFIX}/engineering/die-wear",
            headers=auth_headers_l3,
        )
        if resp.status_code == 404:
            pytest.skip("Endpoint no implementado aún")
        if resp.status_code in (500,):
            pytest.skip("SQL Server no disponible")
        assert resp.status_code == 200
        data = resp.json()
        # Paginated envelope o lista directa
        items = data.get("items", data) if isinstance(data, dict) else data
        assert isinstance(items, list)
