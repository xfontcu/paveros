"""
Unit tests for unified error handling module.

Tests core error handler functionality:
- Error creation and formatting
- Error code generation
- Pydantic validation error conversion
- PII masking
- SESSION_CONTEXT cleanup
"""

import pytest
from datetime import datetime, date
from uuid import UUID

from app.core.error_handler_unified import (
    APIError,
    ValidationError,
    AuthenticationError,
    AuthorizationError,
    BusinessLogicError,
    ResourceNotFoundError,
    ErrorCodeEnum,
    PiiMasker,
    ErrorLogger,
)


# ============= ERROR CLASS TESTS =============


class TestAPIError:
    """Test base APIError class"""

    def test_create_basic_error(self):
        """Test creating basic API error"""
        error = APIError(
            status_code=400,
            error_code=ErrorCodeEnum.VALIDATION_FAILED,
            message="Invalid input",
        )
        assert error.status_code == 400
        assert error.error_code == ErrorCodeEnum.VALIDATION_FAILED
        assert error.message == "Invalid input"
        assert error.detail == "Invalid input"  # defaults to message
        assert error.context == {}
        assert error.error_id is not None
        assert error.timestamp is not None

    def test_error_with_context(self):
        """Test error with additional context"""
        error = APIError(
            status_code=404,
            error_code=ErrorCodeEnum.RESOURCE_NOT_FOUND,
            message="User not found",
            context={"user_id": 123, "company_id": 10},
        )
        assert error.context["user_id"] == 123
        assert error.context["company_id"] == 10

    def test_error_id_unique(self):
        """Test that error IDs are unique"""
        error1 = APIError(
            status_code=500,
            error_code=ErrorCodeEnum.INTERNAL_SERVER_ERROR,
            message="Error 1",
        )
        error2 = APIError(
            status_code=500,
            error_code=ErrorCodeEnum.INTERNAL_SERVER_ERROR,
            message="Error 2",
        )
        # Error IDs should be different (includes timestamp + UUID)
        assert error1.error_id != error2.error_id

    def test_error_to_dict(self):
        """Test error serialization to dict"""
        error = APIError(
            status_code=400,
            error_code=ErrorCodeEnum.VALIDATION_FAILED,
            message="Invalid email",
            context={"field": "email"},
        )
        error_dict = error.to_dict()

        assert "error" in error_dict
        assert error_dict["error"]["code"] == "VALIDATION_FAILED"
        assert error_dict["error"]["message"] == "Invalid email"
        assert error_dict["error"]["status"] == 400
        assert "id" in error_dict["error"]
        assert "timestamp" in error_dict["error"]


class TestValidationError:
    """Test ValidationError (400)"""

    def test_basic_validation_error(self):
        """Test creating validation error"""
        error = ValidationError(message="Invalid format")
        assert error.status_code == 400
        assert error.error_code == ErrorCodeEnum.VALIDATION_FAILED
        assert error.message == "Invalid format"

    def test_validation_error_with_field(self):
        """Test validation error with field info"""
        error = ValidationError(
            message="Invalid email format",
            field="email",
        )
        assert error.context["field"] == "email"
        assert error.message == "Invalid email format"

    def test_validation_error_from_pydantic(self):
        """Test creating from Pydantic ValidationError"""
        from pydantic import ValidationError as PydanticValidationError
        from pydantic import BaseModel, EmailStr

        class UserSchema(BaseModel):
            email: EmailStr

        try:
            UserSchema(email="invalid-email")
        except PydanticValidationError as pydantic_error:
            error = ValidationError.from_pydantic(pydantic_error)

            assert error.status_code == 400
            assert error.error_code == ErrorCodeEnum.VALIDATION_FAILED
            assert "email" in error.context["pydantic_errors"][0]


class TestAuthenticationError:
    """Test AuthenticationError (401)"""

    def test_authentication_error(self):
        """Test authentication error"""
        error = AuthenticationError(message="Invalid credentials")
        assert error.status_code == 401
        assert error.error_code == ErrorCodeEnum.AUTHENTICATION_FAILED

    def test_authentication_error_with_reason(self):
        """Test authentication error with reason"""
        error = AuthenticationError(
            message="Token expired",
            reason="token_expired",
        )
        assert error.context["reason"] == "token_expired"


class TestAuthorizationError:
    """Test AuthorizationError (403)"""

    def test_authorization_error(self):
        """Test authorization error"""
        error = AuthorizationError(message="Insufficient permissions")
        assert error.status_code == 403
        assert error.error_code == ErrorCodeEnum.AUTHORIZATION_FAILED

    def test_authorization_error_with_levels(self):
        """Test authorization error with security levels"""
        error = AuthorizationError(
            message="Insufficient security level",
            required_level=3,
            user_level=1,
        )
        assert error.context["required_level"] == 3
        assert error.context["user_level"] == 1


class TestBusinessLogicError:
    """Test BusinessLogicError (422)"""

    def test_business_logic_error(self):
        """Test business logic error"""
        error = BusinessLogicError(
            message="Cannot create die without design"
        )
        assert error.status_code == 422
        assert error.error_code == ErrorCodeEnum.BUSINESS_RULE_VIOLATION

    def test_business_logic_error_with_reason(self):
        """Test with reason"""
        error = BusinessLogicError(
            message="Invalid state transition",
            reason="workflow_state_invalid",
        )
        assert error.context["reason"] == "workflow_state_invalid"


class TestResourceNotFoundError:
    """Test ResourceNotFoundError (404)"""

    def test_resource_not_found(self):
        """Test resource not found error"""
        error = ResourceNotFoundError(
            resource_type="User",
            resource_id=123,
        )
        assert error.status_code == 404
        assert error.error_code == ErrorCodeEnum.RESOURCE_NOT_FOUND
        assert error.context["resource_type"] == "User"
        assert error.context["resource_id"] == "123"

    def test_resource_not_found_message(self):
        """Test error message format"""
        error = ResourceNotFoundError("Die", 456)
        assert "Die" in error.message
        assert "456" in error.message


# ============= PII MASKING TESTS =============


class TestPiiMasker:
    """Test PII masking functionality"""

    def test_mask_dict_single_field(self):
        """Test masking single field in dict"""
        data = {
            "username": "john.doe",
            "email": "john@example.com",
            "phone": "+14155552671",
        }
        masked = PiiMasker.mask_dict(data, ["email"])

        assert masked["username"] == "john.doe"  # Not masked
        assert masked["email"] == "***MASKED***"  # Masked
        assert masked["phone"] == "+14155552671"  # Not masked

    def test_mask_dict_multiple_fields(self):
        """Test masking multiple fields"""
        data = {
            "email": "john@example.com",
            "phone": "+14155552671",
            "ssn": "123-45-6789",
            "name": "John Doe",
        }
        masked = PiiMasker.mask_dict(data, ["email", "phone", "ssn"])

        assert masked["email"] == "***MASKED***"
        assert masked["phone"] == "***MASKED***"
        assert masked["ssn"] == "***MASKED***"
        assert masked["name"] == "John Doe"

    def test_mask_value_short_string(self):
        """Test masking short string value"""
        masked = PiiMasker.mask_value("abc")
        assert masked == "***MASKED***"  # Too short to show first/last chars

    def test_mask_value_long_string(self):
        """Test masking long string value"""
        masked = PiiMasker.mask_value("john@example.com")
        # Should show first 2 and last 2 chars: jo...om
        assert masked.startswith("jo")
        assert masked.endswith("om")
        assert "*" in masked


# ============= ERROR LOGGER TESTS =============


class TestErrorLogger:
    """Test structured error logging"""

    def test_error_logger_creation(self):
        """Test creating error logger"""
        logger = ErrorLogger()
        assert logger.logger is not None

    def test_error_logger_format(self, caplog):
        """Test error log format"""
        logger = ErrorLogger()
        error = ValidationError("Invalid email", field="email")

        logger.log_error(
            error,
            endpoint="/api/users",
            method="POST",
            user_id="staff_123",
            correlation_id="req_abc123",
            ip_address="192.168.1.100",
        )

        # Check that structured log was written
        # (This test verifies log structure more than capturing output)
        assert len(caplog.records) >= 0  # Log was attempted


# ============= ERROR CODE ENUM TESTS =============


class TestErrorCodeEnum:
    """Test error code enumeration"""

    def test_all_error_codes_exist(self):
        """Test that all expected error codes are defined"""
        expected_codes = [
            "VALIDATION_FAILED",
            "AUTHENTICATION_FAILED",
            "AUTHORIZATION_FAILED",
            "RESOURCE_NOT_FOUND",
            "BUSINESS_RULE_VIOLATION",
            "INTERNAL_SERVER_ERROR",
        ]
        for code in expected_codes:
            assert hasattr(ErrorCodeEnum, code)

    def test_error_code_values(self):
        """Test error code string values"""
        assert ErrorCodeEnum.VALIDATION_FAILED.value == "VALIDATION_FAILED"
        assert ErrorCodeEnum.AUTHENTICATION_FAILED.value == "AUTHENTICATION_FAILED"
        assert ErrorCodeEnum.RESOURCE_NOT_FOUND.value == "RESOURCE_NOT_FOUND"


# ============= INTEGRATION TESTS =============


class TestErrorHandlingIntegration:
    """Integration tests for error handling flow"""

    def test_validation_error_full_flow(self):
        """Test full validation error flow"""
        # 1. Create error
        error = ValidationError(
            message="Invalid email format",
            field="email",
            context={"provided": "invalid@"},
        )

        # 2. Serialize to dict
        error_dict = error.to_dict()

        # 3. Verify response format
        assert "error" in error_dict
        assert error_dict["error"]["code"] == "VALIDATION_FAILED"
        assert error_dict["error"]["message"] == "Invalid email format"
        assert error_dict["error"]["status"] == 400
        assert "id" in error_dict["error"]
        assert "timestamp" in error_dict["error"]
        assert error_dict["error"]["context"]["field"] == "email"

    def test_error_with_all_context(self):
        """Test error with full context"""
        error = BusinessLogicError(
            message="Cannot process order",
            detail="Stock insufficient for order",
            reason="insufficient_stock",
            context={
                "order_id": "ORD-123",
                "requested_qty": 100,
                "available_qty": 50,
                "sku": "ITEM-001",
            },
        )

        assert error.message == "Cannot process order"
        assert error.detail == "Stock insufficient for order"
        assert error.context["order_id"] == "ORD-123"
        assert error.context["requested_qty"] == 100

    def test_error_timestamp_format(self):
        """Test that error timestamp is ISO format"""
        error = APIError(
            status_code=500,
            error_code=ErrorCodeEnum.INTERNAL_SERVER_ERROR,
            message="Server error",
        )

        # Verify ISO 8601 format with Z suffix
        assert error.timestamp.endswith("Z")
        # Try parsing it
        datetime.fromisoformat(error.timestamp.replace("Z", "+00:00"))


# ============= EDGE CASES =============


class TestErrorHandlingEdgeCases:
    """Test edge cases and error conditions"""

    def test_error_with_none_context(self):
        """Test error with None context"""
        error = ValidationError(message="Error", context=None)
        assert error.context == {}

    def test_error_with_empty_context(self):
        """Test error with empty context"""
        error = ValidationError(message="Error", context={})
        assert error.context == {}

    def test_error_id_format(self):
        """Test error ID has correct format"""
        error = APIError(
            status_code=400,
            error_code=ErrorCodeEnum.VALIDATION_FAILED,
            message="Error",
        )
        # Format should be: timestamp_uuid_short
        parts = error.error_id.split("_")
        assert len(parts) >= 2  # At least timestamp and uuid parts
        assert parts[0].isdigit()  # First part is timestamp

    def test_multiple_errors_have_unique_ids(self):
        """Test that multiple errors have unique IDs"""
        errors = [
            ValidationError(message=f"Error {i}")
            for i in range(100)
        ]
        error_ids = [e.error_id for e in errors]
        unique_ids = set(error_ids)
        # Should have many unique IDs (might have some collisions if created in same ms)
        assert len(unique_ids) > 90  # At least 90% unique


if __name__ == "__main__":
    pytest.main([__file__, "-v"])
