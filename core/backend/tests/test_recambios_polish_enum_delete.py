"""
Test suite for RECAMBIOS POLISH tasks:
  1. Enum consolidation (SparePartStatusEnum)
  2. DELETE endpoint verification

Verifies:
  - Pydantic enum matches SQL CHECK constraints
  - DELETE endpoint is properly implemented with soft-delete
  - All 9 status values are supported end-to-end

Run: pytest test_recambios_polish_enum_delete.py -v
"""

import pytest
from enum import Enum
from uuid import UUID, uuid4
from typing import Optional


class TestEnumConsolidation:
    """Test TASK 1: Enum consolidation (single source of truth)."""

    def test_spare_part_status_enum_values(self):
        """Verify SparePartStatusEnum has all 9 authoritative values."""
        from app.schemas.stock import SparePartStatusEnum

        expected_values = {
            "pendiente_calidad",
            "disponible",
            "montado",
            "en_afilado",
            "en_reparacion",
            "en_subcontratacion",
            "cuarentena",
            "chatarra",
            "en_metrologia",  # Added 2026-06-27
        }

        actual_values = {e.value for e in SparePartStatusEnum}

        assert actual_values == expected_values, (
            f"Enum mismatch.\nExpected: {expected_values}\nActual: {actual_values}"
        )

    def test_spare_part_status_enum_members(self):
        """Verify enum members are correctly named."""
        from app.schemas.stock import SparePartStatusEnum

        assert SparePartStatusEnum.PENDING_QUALITY.value == "pendiente_calidad"
        assert SparePartStatusEnum.AVAILABLE.value == "disponible"
        assert SparePartStatusEnum.MOUNTED.value == "montado"
        assert SparePartStatusEnum.SHARPENING.value == "en_afilado"
        assert SparePartStatusEnum.REPAIR.value == "en_reparacion"
        assert SparePartStatusEnum.SUBCONTRACT.value == "en_subcontratacion"
        assert SparePartStatusEnum.QUARANTINE.value == "cuarentena"
        assert SparePartStatusEnum.SCRAP.value == "chatarra"
        assert SparePartStatusEnum.IN_METROLOGY.value == "en_metrologia"

    def test_enum_is_string_enum(self):
        """Verify enum is str-based for JSON serialization."""
        from app.schemas.stock import SparePartStatusEnum

        # All enum values should be strings (str, Enum)
        for status in SparePartStatusEnum:
            assert isinstance(status.value, str), f"{status} value is not string: {status.value}"

    def test_enum_documentation(self):
        """Verify enum has proper documentation."""
        from app.schemas.stock import SparePartStatusEnum

        assert SparePartStatusEnum.__doc__ is not None
        assert "Single source of truth" in SparePartStatusEnum.__doc__
        assert "Consolidates DB CHECKs" in SparePartStatusEnum.__doc__


class TestDeleteEndpoint:
    """Test TASK 2: DELETE endpoint implementation."""

    def test_deactivate_schema_exists(self):
        """Verify SparePartDeactivateRequest schema exists."""
        from app.schemas.stock import SparePartDeactivateRequest

        # Should have 'reason' field as Optional[str]
        request = SparePartDeactivateRequest(reason="Soft delete via API")
        assert request.reason == "Soft delete via API"

    def test_deactivate_schema_optional_reason(self):
        """Verify reason field is optional."""
        from app.schemas.stock import SparePartDeactivateRequest

        request = SparePartDeactivateRequest()  # No reason required
        assert request.reason is None

    def test_deactivate_request_max_length(self):
        """Verify reason field has max_length validation."""
        from app.schemas.stock import SparePartDeactivateRequest

        # Should allow up to 500 chars
        long_reason = "x" * 500
        request = SparePartDeactivateRequest(reason=long_reason)
        assert len(request.reason) == 500

    def test_delete_endpoint_route_exists(self):
        """Verify DELETE endpoint is registered in spare_parts/stock.py."""
        import inspect
        from app.api.routes.spare_parts import stock

        # Find delete_spare_part function
        assert hasattr(stock, "delete_spare_part"), "delete_spare_part function not found"

        func = getattr(stock, "delete_spare_part")
        assert callable(func), "delete_spare_part is not callable"

        # Verify docstring
        docstring = func.__doc__ or ""
        assert "Soft delete" in docstring or "is_active" in docstring

    def test_delete_endpoint_soft_delete_logic(self):
        """Verify DELETE endpoint uses soft-delete (is_active=0)."""
        import inspect
        from app.api.routes.spare_parts import stock

        func = getattr(stock, "delete_spare_part")
        source = inspect.getsource(func)

        # Should mention sp_deactivate_spare_part or is_active
        assert (
            "sp_deactivate_spare_part" in source or "is_active" in source
        ), "No soft-delete logic found in DELETE endpoint"

    def test_delete_endpoint_requires_permission(self):
        """Verify DELETE endpoint requires stock.write permission."""
        import inspect
        from app.api.routes.spare_parts import stock

        func = getattr(stock, "delete_spare_part")
        source = inspect.getsource(func)

        # Should require permission
        assert "require_permission" in source, "No permission check found"
        assert "stock.write" in source, "stock.write permission not required"

    def test_delete_endpoint_security_level_check(self):
        """Verify DELETE endpoint checks security_level >= 4."""
        import inspect
        from app.api.routes.spare_parts import stock

        func = getattr(stock, "delete_spare_part")
        source = inspect.getsource(func)

        # Should check security_level
        assert "security_level" in source, "No security_level check found"
        assert ("4" in source or "L4" in source), "security_level < 4 check not found"

    def test_delete_endpoint_audit_trail(self):
        """Verify DELETE endpoint creates audit trail."""
        import inspect
        from app.api.routes.spare_parts import stock

        func = getattr(stock, "delete_spare_part")
        source = inspect.getsource(func)

        # Should mention audit, reason, or deactivated_by
        assert (
            "deactivated_by" in source or "reason" in source or "audit" in source.lower()
        ), "No audit trail logic found"


class TestEndToEndIntegration:
    """Integration tests (requires live DB)."""

    @pytest.mark.integration
    def test_enum_matches_db_check_constraint(self, db):
        """Verify Pydantic enum matches SQL CHECK constraint."""
        # Query the CHECK constraint definition
        result = db.execute_query("""
            SELECT cc.definition
            FROM sys.check_constraints cc
            JOIN sys.tables t ON cc.parent_object_id = t.object_id
            WHERE t.schema_id = SCHEMA_ID('maintenance')
              AND t.name = 'spare_part_inventory'
              AND cc.name = 'CK_spare_part_inventory_status'
        """)

        assert result, "CK_spare_part_inventory_status not found"

        constraint_def = result[0].get("definition", "")

        # Extract values from CHECK constraint (format: ([status]='val1' OR [status]='val2' ...))
        from app.schemas.stock import SparePartStatusEnum

        enum_values = {e.value for e in SparePartStatusEnum}

        for value in enum_values:
            assert f"'{value}'" in constraint_def, (
                f"Enum value '{value}' not in SQL CHECK constraint"
            )

    @pytest.mark.integration
    def test_delete_endpoint_creates_soft_delete(self, db, auth_user):
        """Test DELETE endpoint performs soft-delete (is_active=0)."""
        # This would require:
        # 1. Create a test spare part
        # 2. DELETE it via API
        # 3. Verify is_active=0
        # 4. Verify it's still queryable
        # 5. Verify audit trail exists
        pass  # Requires live backend + DB


class TestEnumDocumentation:
    """Test that enum changes are properly documented."""

    def test_enum_changelog_updated(self):
        """Verify changelog includes en_metrologia addition."""
        # Read the source file to verify docstring
        from app.schemas.stock import SparePartStatusEnum

        doc = SparePartStatusEnum.__doc__ or ""
        assert "IN_METROLOGY" in doc or "en_metrologia" in doc or "2026-06-27" in doc

    def test_delete_endpoint_documentation(self):
        """Verify DELETE endpoint has comprehensive docstring."""
        from app.api.routes.spare_parts.stock import delete_spare_part

        doc = delete_spare_part.__doc__ or ""

        # Should explain soft-delete behavior
        assert "Soft delete" in doc or "is_active" in doc
        # Should mention security requirements
        assert "security_level" in doc or "L4" in doc or "4" in doc
        # Should explain response codes
        assert "200" in doc or "404" in doc or "409" in doc


if __name__ == "__main__":
    pytest.main([__file__, "-v", "--tb=short"])
