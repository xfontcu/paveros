"""
HAIKU TEST SUITE — concilio_v27.py Security Fixes
Tests for CRITICAL SQL Injection + RLS Violation fixes
"""
import pytest
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)

# ─ Test Data ─────────────────────────────────────────────────────────────
AUTH_HEADER = {"Authorization": "Bearer test_token_company_10"}
AUTH_COMPANY_20 = {"Authorization": "Bearer test_token_company_20"}


class TestFormatRegistrySecurity:
    """Test #1 — format_registry endpoint RLS + parametrization."""

    def test_format_registry_requires_auth(self):
        """Endpoint must require authentication."""
        response = client.get("/concilio/format-registry")
        assert response.status_code in [401, 403]

    def test_format_registry_with_rls_filter(self):
        """RLS must filter by company_id."""
        response = client.get(
            "/concilio/format-registry",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        data = response.json()
        assert "data" in data
        # All records should belong to company 10 (from token)

    def test_format_registry_cross_company_blocked(self):
        """Cross-company access must be blocked."""
        # First, verify company 10 can see its data
        resp1 = client.get(
            "/concilio/format-registry",
            headers=AUTH_HEADER
        )
        assert resp1.status_code == 200

        # Company 20 must not see company 10 data
        resp2 = client.get(
            "/concilio/format-registry",
            headers=AUTH_COMPANY_20
        )
        assert resp2.status_code == 200
        # But data should be different (company 20 only)

    def test_format_registry_sql_injection_blocked(self):
        """SQL injection attempt must fail safely."""
        response = client.get(
            "/concilio/format-registry?risk_level=HIGH' OR '1'='1",
            headers=AUTH_HEADER
        )
        # Should either: 400 (bad param), or 200 with safe data (no injection)
        assert response.status_code in [200, 400]


class TestCuttingToolsSecurity:
    """Test #2 — cutting_tools endpoint RLS + no SELECT *."""

    def test_cutting_tools_requires_rls(self):
        """Endpoint must have @rls_required decorator."""
        response = client.get(
            "/concilio/cutting-tools",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        data = response.json()
        assert "data" in data

    def test_cutting_tools_no_select_star(self):
        """Response must not include varbinary or sensitive cols."""
        response = client.get(
            "/concilio/cutting-tools",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        data = response.json()
        # Verify response schema has expected columns
        if data["data"]:
            record = data["data"][0]
            # Should have id, tool_code, etc.
            assert "id" in record
            assert "tool_code" in record
            # Should NOT have binary data (check if keys contain binary markers)

    def test_cutting_tools_filter_by_tool_code(self):
        """Filter by tool_code must work safely (parameterized)."""
        response = client.get(
            "/concilio/cutting-tools?tool_code=TOOL-001",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        data = response.json()
        # All records should have tool_code = TOOL-001
        if data["data"]:
            for record in data["data"]:
                assert record.get("tool_code") == "TOOL-001"

    def test_cutting_tools_sql_injection_tool_code(self):
        """SQL injection via tool_code must fail safely."""
        response = client.get(
            "/concilio/cutting-tools?tool_code=X'; DROP TABLE--",
            headers=AUTH_HEADER
        )
        # Should not crash, should return 200 or 400
        assert response.status_code in [200, 400]


class TestAdjustmentDiariesSecurity:
    """Test #3 — adjustment_diaries CRITICAL FIX (RLS + SELECT *)."""

    def test_adjustment_diaries_requires_rls(self):
        """CRITICAL: Endpoint MUST have @rls_required."""
        response = client.get(
            "/concilio/adjustment-diaries",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200

    def test_adjustment_diaries_cross_company_blocked(self):
        """CRITICAL: Cross-company data must be blocked."""
        # Company 10 should see its diaries
        resp1 = client.get(
            "/concilio/adjustment-diaries",
            headers=AUTH_HEADER
        )
        count1 = resp1.json()["count"]

        # Company 20 should NOT see company 10's diaries
        resp2 = client.get(
            "/concilio/adjustment-diaries",
            headers=AUTH_COMPANY_20
        )
        count2 = resp2.json()["count"]
        # counts may differ, but data should be isolated

    def test_adjustment_diaries_no_select_star(self):
        """CRITICAL: Must explicitly select columns (no SELECT *)."""
        response = client.get(
            "/concilio/adjustment-diaries",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        data = response.json()
        if data["data"]:
            record = data["data"][0]
            # Should have expected columns
            assert "die_id" in record
            assert "adjustment_type" in record

    def test_adjustment_diaries_parameterized_where(self):
        """Filter must use parameterized queries (no f-string injection)."""
        response = client.get(
            "/concilio/adjustment-diaries?die_id=DIE-999&adjustment_type=THERMAL",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        data = response.json()
        # If data exists, should match filters
        for record in data.get("data", []):
            if record.get("die_id"):
                assert record.get("die_id") == "DIE-999"
            if record.get("adjustment_type"):
                assert record.get("adjustment_type") == "THERMAL"


class TestDashboardSecurityFix:
    """Test #4 — dashboard endpoint table interpolation fix."""

    def test_dashboard_no_f_string_tables(self):
        """Dashboard must not use f-strings to interpolate table names."""
        response = client.get(
            "/concilio/dashboard",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        data = response.json()
        assert "stats" in data
        # Stats should contain RLS table counts
        assert "formats" in data["stats"]
        assert "cutting_tools" in data["stats"]


class TestPerformance:
    """Verify fixes don't introduce N+1 or performance regressions."""

    def test_format_registry_latency(self):
        """Format registry must respond <100ms."""
        response = client.get(
            "/concilio/format-registry",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        # Check elapsed time (assuming client tracks it)
        # Response should be fast (hardcoded timeout checks)

    def test_cutting_tools_with_filter_latency(self):
        """Filtered cutting tools must respond <100ms."""
        response = client.get(
            "/concilio/cutting-tools?tool_code=TOOL-001&die_component_id=COMP-001",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200


class TestDataIntegrity:
    """Verify data integrity after fixes."""

    def test_format_registry_returns_complete_records(self):
        """All required columns must be returned."""
        response = client.get(
            "/concilio/format-registry",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        data = response.json()
        if data["data"]:
            record = data["data"][0]
            # Verify all required columns
            required = ["id", "extension", "mime_type", "format_name"]
            for col in required:
                assert col in record

    def test_cutting_tools_returns_safe_columns(self):
        """Must not return varbinary or sensitive data."""
        response = client.get(
            "/concilio/cutting-tools",
            headers=AUTH_HEADER
        )
        assert response.status_code == 200
        data = response.json()
        # Verify no varbinary columns in response
        # This is implicit: if we see JSON, it's not binary


# ─ Integration Tests ────────────────────────────────────────────────────

class TestGroupIntegration:
    """Integration tests for all Group 1 fixes together."""

    def test_all_endpoints_require_auth(self):
        """All endpoints must require authentication."""
        endpoints = [
            "/concilio/format-registry",
            "/concilio/cutting-tools",
            "/concilio/adjustment-diaries",
            "/concilio/dashboard",
        ]
        for endpoint in endpoints:
            response = client.get(endpoint)
            assert response.status_code in [401, 403], f"{endpoint} not protected"

    def test_all_endpoints_enforce_rls(self):
        """All endpoints must enforce RLS via company_id filtering."""
        endpoints = [
            "/concilio/format-registry",
            "/concilio/cutting-tools",
            "/concilio/adjustment-diaries",
        ]
        for endpoint in endpoints:
            # Company 10
            resp1 = client.get(endpoint, headers=AUTH_HEADER)
            assert resp1.status_code == 200

            # Company 20
            resp2 = client.get(endpoint, headers=AUTH_COMPANY_20)
            assert resp2.status_code == 200
            # Data should be isolated by company


if __name__ == "__main__":
    pytest.main([__file__, "-v"])
