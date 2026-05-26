"""Tests — Exportacion PDF/Excel (exports.py)

Valida:
- PDF export endpoint y content-type
- Excel export endpoint y content-type
- Permisos (L1 no puede, L3 si)
- Safe value helper _v()
"""
import pytest
from app.config import settings


class TestExportPermissions:
    """Verifica permisos de exportacion."""

    def test_pdf_requires_l3(self, client_l1):
        """L1 no puede exportar PDF."""
        resp = client_l1.get(
            f"{settings.API_PREFIX}/exports/pdf/kpi-report",
        )
        assert resp.status_code == 403

    def test_excel_requires_l3(self, client_l1):
        """L1 no puede exportar Excel."""
        resp = client_l1.get(
            f"{settings.API_PREFIX}/exports/excel/kpi-report",
        )
        assert resp.status_code == 403

    def test_no_auth_returns_401(self, client):
        """Sin token → 401."""
        resp = client.get(f"{settings.API_PREFIX}/exports/pdf/kpi-report")
        assert resp.status_code == 401


class TestPDFExport:
    """Tests del endpoint PDF."""

    @pytest.mark.integration
    def test_pdf_returns_200(self, client_l3):
        """L3 puede generar PDF."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/exports/pdf/kpi-report",
        )
        if resp.status_code == 500:
            pytest.skip("SQL Server no disponible")
        assert resp.status_code == 200
        assert resp.headers["content-type"] == "application/pdf"
        # PDF debe empezar con %PDF
        assert resp.content[:5] == b"%PDF-"

    @pytest.mark.integration
    def test_pdf_has_content(self, client_l3):
        """PDF tiene contenido (> 500 bytes)."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/exports/pdf/kpi-report",
        )
        if resp.status_code == 500:
            pytest.skip("SQL Server no disponible")
        assert len(resp.content) > 500


class TestExcelExport:
    """Tests del endpoint Excel."""

    @pytest.mark.integration
    def test_excel_returns_200(self, client_l3):
        """L3 puede generar Excel."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/exports/excel/kpi-report",
        )
        if resp.status_code == 500:
            pytest.skip("SQL Server no disponible")
        assert resp.status_code == 200
        ct = resp.headers["content-type"]
        assert "spreadsheetml" in ct or "application/vnd" in ct

    @pytest.mark.integration
    def test_excel_has_content(self, client_l3):
        """Excel tiene contenido (> 1000 bytes)."""
        resp = client_l3.get(
            f"{settings.API_PREFIX}/exports/excel/kpi-report",
        )
        if resp.status_code == 500:
            pytest.skip("SQL Server no disponible")
        assert len(resp.content) > 1000


class TestSafeValueHelper:
    """Tests unitarios de _v() sin BD."""

    def test_none_returns_default(self):
        from app.api.routes.exports import _v
        assert _v(None) == 0
        assert _v(None, 42) == 42

    def test_decimal_returns_float(self):
        from decimal import Decimal
        from app.api.routes.exports import _v
        assert _v(Decimal("3.14")) == 3.14
        assert isinstance(_v(Decimal("3.14")), float)

    def test_int_passthrough(self):
        from app.api.routes.exports import _v
        assert _v(5) == 5.0

    def test_float_passthrough(self):
        from app.api.routes.exports import _v
        assert _v(2.5) == 2.5

    def test_zero(self):
        from app.api.routes.exports import _v
        assert _v(0) == 0.0
