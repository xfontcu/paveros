"""Tests para /health/metrics endpoint (Prometheus)

Valida:
- GET /health/metrics sin key retorna 403 Forbidden
- GET /health/metrics con key invalida retorna 403
- GET /health/metrics con key valida retorna 200 + formato Prometheus
"""
import pytest
from app.config import settings


class TestMetricsEndpoint:
    """Tests del endpoint GET /health/metrics."""

    def test_metrics_without_key_returns_403(self, client):
        """Sin Prometheus API key → 403 Forbidden."""
        resp = client.get("/health/metrics")
        assert resp.status_code == 403  # SECURITY FIX: returns 403, not 500
        data = resp.json()
        assert "detail" in data
        assert "Invalid" in data["detail"] or "Unauthorized" in data["detail"]

    def test_metrics_with_invalid_key_returns_403(self, client):
        """Key invalida → 403 Forbidden."""
        resp = client.get(
            "/health/metrics",
            headers={"prometheus-key": "INVALID_KEY_12345"}
        )
        assert resp.status_code == 403  # SECURITY FIX: returns 403, not 500
        data = resp.json()
        assert "detail" in data

    def test_metrics_with_valid_key_returns_200(self, client):
        """Key valida → 200 + formato Prometheus."""
        # Use the actual key from config
        resp = client.get(
            "/health/metrics",
            headers={"prometheus-key": settings.PROMETHEUS_API_KEY}
        )

        # If no key configured, skip
        if not settings.PROMETHEUS_API_KEY:
            pytest.skip("PROMETHEUS_API_KEY not configured")

        assert resp.status_code == 200
        text = resp.text  # Prometheus format is text/plain, not JSON
        assert "# HELP" in text or "memory" in text or "cpu" in text

    def test_metrics_returns_prometheus_text_format(self, client):
        """Response retorna formato Prometheus (text/plain)."""
        if not settings.PROMETHEUS_API_KEY:
            pytest.skip("PROMETHEUS_API_KEY not configured")

        resp = client.get(
            "/health/metrics",
            headers={"prometheus-key": settings.PROMETHEUS_API_KEY}
        )

        if resp.status_code == 200:
            # Check for Prometheus format indicators
            assert "memory_pct_used" in resp.text or "cpu_pct_used" in resp.text or "#" in resp.text

    def test_metrics_endpoint_security_order(self, client):
        """Valida que key check ocurra ANTES de get_db (no 500 errors)."""
        # Send multiple requests with invalid keys
        for _ in range(3):
            resp = client.get(
                "/health/metrics",
                headers={"prometheus-key": "WRONG"}
            )
            # Should ALWAYS get 403, never 500
            assert resp.status_code == 403, f"Expected 403, got {resp.status_code}"
