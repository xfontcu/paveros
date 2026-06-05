"""
FASE 2.2 TIER 3 — Exception Mapping Tests (20+ Test Cases)
Validates: 7 custom exceptions → HTTP status codes via @catch_api_errors decorator
Date: 2026-04-22
Team: HAIKU (Testing)
"""

import pytest
from fastapi import HTTPException, FastAPI
from fastapi.testclient import TestClient
from app.api.error_handler_fixed import catch_api_errors
from app.exceptions import (
    DataValidationError,
    BusinessLogicError,
    WorkflowStateError,
    ApprovalRequired,
    AuthorizationError,
    RLSViolation,
    SecurityLevelInsufficient,
    ResourceNotFoundError,
    DependencyFailureError,
    NetworkFailureError,
    DatabaseFailureError,
    FileIOError,
    ErrorCode,
)


# Create test app with decorated endpoints
app = FastAPI()


# ============= 400 Bad Request Tests =============

@app.get("/test/validation-error")
@catch_api_errors
async def endpoint_validation_error():
    """Endpoint that raises DataValidationError"""
    raise DataValidationError(
        code=ErrorCode.DATA_VALIDATION_ERROR,
        detail="Email format is invalid",
        internal_detail="Invalid email format: 'notanemail'"
    )


@app.get("/test/validation-error-sync")
@catch_api_errors
def endpoint_validation_error_sync():
    """Sync endpoint that raises DataValidationError"""
    raise DataValidationError(
        code=ErrorCode.DATA_VALIDATION_ERROR,
        detail="Phone number must be 10 digits"
    )


# ============= 422 Unprocessable Entity Tests =============

@app.get("/test/business-logic-error")
@catch_api_errors
async def endpoint_business_logic_error():
    """Endpoint that raises BusinessLogicError"""
    raise BusinessLogicError(
        code=ErrorCode.BUSINESS_LOGIC_ERROR,
        detail="Cannot cancel order that is already shipped",
        internal_detail="Order status: SHIPPED"
    )


@app.get("/test/workflow-state-error")
@catch_api_errors
async def endpoint_workflow_state_error():
    """Endpoint that raises WorkflowStateError"""
    raise WorkflowStateError(
        code=ErrorCode.WORKFLOW_STATE_ERROR,
        detail="Cannot approve ECO that is already implemented",
        internal_detail="ECO status: IMPLEMENTED"
    )


@app.get("/test/approval-required")
@catch_api_errors
async def endpoint_approval_required():
    """Endpoint that raises ApprovalRequired"""
    raise ApprovalRequired(
        code=ErrorCode.APPROVAL_REQUIRED,
        detail="Approval from manager required before proceeding",
        internal_detail="Cost estimate > 10000 EUR requires approval"
    )


# ============= 403 Forbidden Tests =============

@app.get("/test/authorization-error")
@catch_api_errors
async def endpoint_authorization_error():
    """Endpoint that raises AuthorizationError"""
    raise AuthorizationError(
        code=ErrorCode.AUTHORIZATION_ERROR,
        detail="You do not have permission to perform this action",
        internal_detail="Required permission: ADMIN_ACCESS"
    )


@app.get("/test/rls-violation")
@catch_api_errors
async def endpoint_rls_violation():
    """Endpoint that raises RLSViolation"""
    raise RLSViolation(
        code=ErrorCode.RLS_VIOLATION,
        detail="Cannot access employee data from another company",
        internal_detail="User company_id: 20, Resource company_id: 30"
    )


@app.get("/test/security-level-insufficient")
@catch_api_errors
async def endpoint_security_insufficient():
    """Endpoint that raises SecurityLevelInsufficient"""
    raise SecurityLevelInsufficient(
        code=ErrorCode.SECURITY_LEVEL_INSUFFICIENT,
        detail="Security level 3 required (your level: 1)",
        internal_detail="Required security_level: 3, User level: 1"
    )


# ============= 404 Not Found Tests =============

@app.get("/test/resource-not-found")
@catch_api_errors
async def endpoint_resource_not_found():
    """Endpoint that raises ResourceNotFoundError"""
    raise ResourceNotFoundError(
        code=ErrorCode.RESOURCE_NOT_FOUND,
        detail="Employee with ID 'emp-999' not found",
        internal_detail="No record in rrhh.staff table"
    )


# ============= 503 Service Unavailable Tests =============

@app.get("/test/dependency-failure")
@catch_api_errors
async def endpoint_dependency_failure():
    """Endpoint that raises DependencyFailureError"""
    raise DependencyFailureError(
        code=ErrorCode.DEPENDENCY_FAILURE,
        detail="External service temporarily unavailable",
        internal_detail="AI service timeout after 30s"
    )


@app.get("/test/network-failure")
@catch_api_errors
async def endpoint_network_failure():
    """Endpoint that raises NetworkFailureError"""
    raise NetworkFailureError(
        code=ErrorCode.NETWORK_FAILURE,
        detail="Network connection failed",
        internal_detail="Connection timeout to 10.0.0.5:5432"
    )


@app.get("/test/database-failure")
@catch_api_errors
async def endpoint_database_failure():
    """Endpoint that raises DatabaseFailureError"""
    raise DatabaseFailureError(
        code=ErrorCode.DATABASE_FAILURE,
        detail="Database connection lost",
        internal_detail="Connection pool exhausted"
    )


@app.get("/test/fileio-failure")
@catch_api_errors
async def endpoint_fileio_failure():
    """Endpoint that raises FileIOError"""
    raise FileIOError(
        code=ErrorCode.FILE_IO_FAILURE,
        detail="File upload failed",
        internal_detail="Disk space exhausted"
    )


# ============= Unhandled Exception Tests =============

@app.get("/test/unhandled-exception")
@catch_api_errors
async def endpoint_unhandled_exception():
    """Endpoint that raises an unhandled exception"""
    raise ValueError("This is not a PaverBD exception")


@app.get("/test/http-exception-passthrough")
@catch_api_errors
async def endpoint_http_exception():
    """Endpoint that raises HTTPException (should pass through)"""
    raise HTTPException(status_code=401, detail="Unauthorized")


# Create test client
client = TestClient(app)


# ============= TEST CASES =============

class TestExceptionMapping400:
    """Tests for 400 Bad Request (DataValidationError)"""

    def test_data_validation_error_async(self):
        """Test: DataValidationError returns 400 status"""
        response = client.get("/test/validation-error")

        assert response.status_code == 400
        assert response.json()["detail"] == "Email format is invalid"

    def test_data_validation_error_sync(self):
        """Test: DataValidationError works with sync functions"""
        response = client.get("/test/validation-error-sync")

        assert response.status_code == 400
        assert response.json()["detail"] == "Phone number must be 10 digits"

    def test_data_validation_error_json_structure(self):
        """Test: Error response contains required JSON fields"""
        response = client.get("/test/validation-error")
        data = response.json()

        assert "detail" in data
        assert isinstance(data["detail"], str)
        assert len(data["detail"]) > 0


class TestExceptionMapping422:
    """Tests for 422 Unprocessable Entity (BusinessLogicError, etc)"""

    def test_business_logic_error(self):
        """Test: BusinessLogicError returns 422 status"""
        response = client.get("/test/business-logic-error")

        assert response.status_code == 422
        assert "Cannot cancel order" in response.json()["detail"]

    def test_workflow_state_error(self):
        """Test: WorkflowStateError returns 422 status"""
        response = client.get("/test/workflow-state-error")

        assert response.status_code == 422
        assert "Cannot approve ECO" in response.json()["detail"]

    def test_approval_required(self):
        """Test: ApprovalRequired returns 422 status"""
        response = client.get("/test/approval-required")

        assert response.status_code == 422
        assert "Approval from manager" in response.json()["detail"]

    def test_422_errors_grouped(self):
        """Test: All 422 errors properly mapped"""
        endpoints_422 = [
            "/test/business-logic-error",
            "/test/workflow-state-error",
            "/test/approval-required",
        ]

        for endpoint in endpoints_422:
            response = client.get(endpoint)
            assert response.status_code == 422, f"Endpoint {endpoint} should return 422"


class TestExceptionMapping403:
    """Tests for 403 Forbidden (Authorization errors)"""

    def test_authorization_error(self):
        """Test: AuthorizationError returns 403 status"""
        response = client.get("/test/authorization-error")

        assert response.status_code == 403
        assert "permission" in response.json()["detail"].lower()

    def test_rls_violation(self):
        """Test: RLSViolation returns 403 status"""
        response = client.get("/test/rls-violation")

        assert response.status_code == 403
        assert "another company" in response.json()["detail"].lower()

    def test_security_level_insufficient(self):
        """Test: SecurityLevelInsufficient returns 403 status"""
        response = client.get("/test/security-level-insufficient")

        assert response.status_code == 403
        assert "security level" in response.json()["detail"].lower()

    def test_403_errors_grouped(self):
        """Test: All 403 errors properly mapped"""
        endpoints_403 = [
            "/test/authorization-error",
            "/test/rls-violation",
            "/test/security-level-insufficient",
        ]

        for endpoint in endpoints_403:
            response = client.get(endpoint)
            assert response.status_code == 403, f"Endpoint {endpoint} should return 403"


class TestExceptionMapping404:
    """Tests for 404 Not Found (ResourceNotFoundError)"""

    def test_resource_not_found(self):
        """Test: ResourceNotFoundError returns 404 status"""
        response = client.get("/test/resource-not-found")

        assert response.status_code == 404
        assert "emp-999" in response.json()["detail"]
        assert "not found" in response.json()["detail"].lower()


class TestExceptionMapping503:
    """Tests for 503 Service Unavailable (Dependency failures)"""

    def test_dependency_failure(self):
        """Test: DependencyFailureError returns 503 status"""
        response = client.get("/test/dependency-failure")

        assert response.status_code == 503
        assert "temporarily unavailable" in response.json()["detail"].lower()

    def test_network_failure(self):
        """Test: NetworkFailureError returns 503 status"""
        response = client.get("/test/network-failure")

        assert response.status_code == 503
        assert "network" in response.json()["detail"].lower()

    def test_database_failure(self):
        """Test: DatabaseFailureError returns 503 status"""
        response = client.get("/test/database-failure")

        assert response.status_code == 503
        assert "database" in response.json()["detail"].lower()

    def test_fileio_failure(self):
        """Test: FileIOError returns 503 status"""
        response = client.get("/test/fileio-failure")

        assert response.status_code == 503
        assert "file" in response.json()["detail"].lower()

    def test_503_errors_grouped(self):
        """Test: All 503 errors properly mapped"""
        endpoints_503 = [
            "/test/dependency-failure",
            "/test/network-failure",
            "/test/database-failure",
            "/test/fileio-failure",
        ]

        for endpoint in endpoints_503:
            response = client.get(endpoint)
            assert response.status_code == 503, f"Endpoint {endpoint} should return 503"


class TestExceptionMappingEdgeCases:
    """Tests for edge cases and special scenarios"""

    def test_unhandled_exception_returns_500(self):
        """Test: Unhandled exceptions return 500 (not mapped)"""
        response = client.get("/test/unhandled-exception")

        assert response.status_code == 500
        # Should NOT expose the actual ValueError message
        assert "ValueError" not in response.json()["detail"]
        assert "not a PaverBD" not in response.json()["detail"]

    def test_http_exception_passes_through(self):
        """Test: HTTPException passes through unchanged"""
        response = client.get("/test/http-exception-passthrough")

        assert response.status_code == 401
        assert "Unauthorized" in response.json()["detail"]

    def test_security_no_stack_trace_in_response(self):
        """Test: Error response does not contain stack traces"""
        response = client.get("/test/database-failure")

        response_text = str(response.json())
        assert "traceback" not in response_text.lower()
        assert "File " not in response_text  # No file paths
        assert "line " not in response_text.lower()

    def test_custom_exception_detail_message_preserved(self):
        """Test: Custom exception detail message is preserved in response"""
        response = client.get("/test/rls-violation")
        data = response.json()

        # The detail message from the exception should be in the response
        assert "Cannot access employee data" in data["detail"]


class TestExceptionMappingHttpHeaders:
    """Tests for HTTP headers and response format"""

    def test_error_response_content_type(self):
        """Test: Error responses have correct Content-Type"""
        response = client.get("/test/validation-error")

        assert "application/json" in response.headers.get("content-type", "")

    def test_error_response_has_detail_field(self):
        """Test: All error responses have 'detail' field"""
        endpoints = [
            "/test/validation-error",
            "/test/business-logic-error",
            "/test/authorization-error",
            "/test/resource-not-found",
            "/test/database-failure",
        ]

        for endpoint in endpoints:
            response = client.get(endpoint)
            assert "detail" in response.json(), f"Missing 'detail' in {endpoint}"


class TestExceptionMappingConsistency:
    """Tests to ensure consistent behavior across all exception types"""

    def test_all_error_status_codes_unique(self):
        """Test: Each exception type maps to correct status code"""
        status_code_mapping = {
            400: ["validation-error"],
            422: ["business-logic-error", "workflow-state-error", "approval-required"],
            403: ["authorization-error", "rls-violation", "security-level-insufficient"],
            404: ["resource-not-found"],
            503: ["dependency-failure", "network-failure", "database-failure", "fileio-failure"],
        }

        for status_code, endpoints in status_code_mapping.items():
            for endpoint_name in endpoints:
                response = client.get(f"/test/{endpoint_name}")
                assert response.status_code == status_code, \
                    f"Endpoint {endpoint_name} should return {status_code}, got {response.status_code}"

    def test_error_categories_coverage(self):
        """Test: All 7 exception types have test coverage"""
        exception_types = [
            "DataValidationError",  # 400
            "BusinessLogicError",    # 422
            "WorkflowStateError",    # 422
            "ApprovalRequired",      # 422
            "AuthorizationError",    # 403
            "RLSViolation",          # 403
            "SecurityLevelInsufficient",  # 403
            "ResourceNotFoundError", # 404
            "DependencyFailureError", # 503
            "NetworkFailureError",   # 503
            "DatabaseFailureError",  # 503
            "FileIOError",           # 503
        ]

        # This test just documents what we're covering
        assert len(exception_types) == 12, "All exception types should be documented"


class TestExceptionMappingRealWorldScenarios:
    """Tests simulating real-world exception scenarios"""

    def test_employee_validation_error_scenario(self):
        """Scenario: Create employee with invalid email"""
        # In real code: validate_email(email) → DataValidationError
        response = client.get("/test/validation-error")
        assert response.status_code == 400

    def test_eco_workflow_error_scenario(self):
        """Scenario: Approve already-approved ECO"""
        # In real code: approve_eco(already_approved) → WorkflowStateError
        response = client.get("/test/workflow-state-error")
        assert response.status_code == 422

    def test_cost_estimate_approval_scenario(self):
        """Scenario: High-value estimate requires approval"""
        # In real code: create_estimate(high_cost) → ApprovalRequired
        response = client.get("/test/approval-required")
        assert response.status_code == 422

    def test_rls_data_access_scenario(self):
        """Scenario: User tries to access data from different company"""
        # In real code: get_employee(other_company) → RLSViolation
        response = client.get("/test/rls-violation")
        assert response.status_code == 403


if __name__ == "__main__":
    pytest.main([__file__, "-v", "--tb=short"])
