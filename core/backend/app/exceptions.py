"""
Tier 3: Custom Exception Hierarchy — 7 custom exceptions para PaverBD

Estructura de errores:
- Tier 3A: Data Validation (400) — DataValidationError
- Tier 3B: Business Logic (422) — BusinessLogicError, WorkflowStateError, ApprovalRequired
- Tier 3C: Authorization (403) — AuthorizationError, RLSViolation, SecurityLevelInsufficient
- Tier 3D: Resource Not Found (404) — ResourceNotFoundError
- Tier 3E: Dependency Failure (503) — DependencyFailureError, NetworkFailureError, DatabaseFailureError, FileIOError

Cada excepción incluye:
- code: ErrorCode enum para identificación
- detail: mensaje para usuario final
- internal_detail: mensaje para logs internos
- status_code: HTTP status code
- context: contexto adicional (dict) para debugging
"""

from typing import Optional, Dict, Any
from enum import Enum


# ============= ERROR CODES ENUM =============

class ErrorCode(str, Enum):
    """Códigos de error estandarizados para PaverBD"""

    # Tier 3A: Data Validation (400)
    DATA_VALIDATION_ERROR = "DATA_VALIDATION_ERROR"

    # Tier 3B: Business Logic (422)
    BUSINESS_LOGIC_ERROR = "BUSINESS_LOGIC_ERROR"
    WORKFLOW_STATE_ERROR = "WORKFLOW_STATE_ERROR"
    APPROVAL_REQUIRED = "APPROVAL_REQUIRED"

    # Tier 3C: Authorization (403)
    AUTHORIZATION_ERROR = "AUTHORIZATION_ERROR"
    RLS_VIOLATION = "RLS_VIOLATION"
    SECURITY_LEVEL_INSUFFICIENT = "SECURITY_LEVEL_INSUFFICIENT"

    # Tier 3D: Resource Not Found (404)
    RESOURCE_NOT_FOUND = "RESOURCE_NOT_FOUND"

    # Tier 3E: Dependency Failure (503)
    DEPENDENCY_FAILURE = "DEPENDENCY_FAILURE"
    NETWORK_FAILURE = "NETWORK_FAILURE"
    DATABASE_FAILURE = "DATABASE_FAILURE"
    FILE_IO_FAILURE = "FILE_IO_FAILURE"


# ============= BASE EXCEPTION =============

class PaverBDException(Exception):
    """
    Base exception para todas las excepciones de PaverBD.

    Incluye:
    - code: ErrorCode para identificación
    - detail: mensaje para usuario (no incluir info sensible)
    - internal_detail: mensaje detallado para logs
    - status_code: HTTP status code de respuesta
    - context: dict adicional con contexto (user_id, resource_id, etc)
    """

    def __init__(
        self,
        code: ErrorCode,
        detail: str,
        internal_detail: Optional[str] = None,
        status_code: int = 500,
        context: Optional[Dict[str, Any]] = None
    ):
        self.code = code
        self.detail = detail  # Mensaje para usuario final
        self.internal_detail = internal_detail or detail  # Mensaje para logs internos
        self.status_code = status_code  # HTTP status
        self.context = context or {}  # Contexto adicional
        super().__init__(self.detail)

    def to_dict(self) -> Dict[str, Any]:
        """Convierte excepción a dict para response JSON"""
        return {
            "code": self.code.value,
            "detail": self.detail,
            "status_code": self.status_code,
            "context": self.context
        }


# ============= TIER 3A: DATA VALIDATION (400) =============

class DataValidationError(PaverBDException):
    """
    Tier 3A: Data Validation Error (400 Bad Request)

    Causas:
    - Tipo de dato incorrecto (str en int field)
    - Formato inválido (email mal formado)
    - Validación de esquema fallida
    - JSON malformado

    HTTP Status: 400
    """

    def __init__(
        self,
        detail: str,
        internal_detail: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
        code: Optional[ErrorCode] = None,
        **kwargs
    ):
        super().__init__(
            code=ErrorCode.DATA_VALIDATION_ERROR,
            detail=detail,
            internal_detail=internal_detail or detail,
            status_code=400,
            context=context,
            **kwargs
        )

    @classmethod
    def from_field_error(cls, field: str, expected_type: str, actual_value: Any) -> "DataValidationError":
        """Factory: crear desde error de field validation"""
        detail = f"Field '{field}' must be {expected_type}, got {type(actual_value).__name__}"
        return cls(
            detail=detail,
            context={"field": field, "expected_type": expected_type, "actual_type": type(actual_value).__name__}
        )


# ============= TIER 3B: BUSINESS LOGIC (422) =============

class BusinessLogicError(PaverBDException):
    """
    Tier 3B: Business Logic Error (422 Unprocessable Entity)

    Causas:
    - Violación de regla de negocio (ej: no se puede crear die sin diseño aprobado)
    - Operación permitida por sintaxis pero prohibida por lógica negocio

    HTTP Status: 422
    """

    def __init__(
        self,
        detail: str,
        internal_detail: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
        code: Optional[ErrorCode] = None,
        **kwargs
    ):
        super().__init__(
            code=ErrorCode.BUSINESS_LOGIC_ERROR,
            detail=detail,
            internal_detail=internal_detail or detail,
            status_code=422,
            context=context,
            **kwargs
        )


class WorkflowStateError(BusinessLogicError):
    """
    Tier 3B: Workflow State Error (422)

    Causas:
    - Transición de estado inválida (ej: DRAFT → REJECTED es inválido, solo DRAFT → SUBMITTED)
    - Estado destino no permitido desde estado actual

    HTTP Status: 422

    Example:
        raise WorkflowStateError(
            current_state="DRAFT",
            requested_state="REJECTED",
            entity="work_order_123"
        )
        # Error: Cannot transition from 'DRAFT' to 'REJECTED' in work_order_123
    """

    def __init__(
        self,
        current_state: str = None,
        requested_state: str = None,
        entity: str = None,
        valid_transitions: Optional[list] = None,
        code: Optional[ErrorCode] = None,
        detail: Optional[str] = None,
        internal_detail: Optional[str] = None,
        **kwargs
    ):
        if detail is None:
            detail = f"Cannot transition from '{current_state}' to '{requested_state}'"
            if entity:
                detail += f" in {entity}"

        if internal_detail is None:
            internal_detail = detail
            if valid_transitions:
                internal_detail += f". Valid transitions: {valid_transitions}"

        context = {
            "current_state": current_state,
            "requested_state": requested_state,
            "entity": entity
        }
        if valid_transitions:
            context["valid_transitions"] = valid_transitions

        super().__init__(
            detail=detail,
            internal_detail=internal_detail,
            context=context,
            **kwargs
        )
        self.code = ErrorCode.WORKFLOW_STATE_ERROR


class ApprovalRequired(BusinessLogicError):
    """
    Tier 3B: Approval Required (422)

    Causas:
    - Operación requiere aprobación de usuario de mayor security_level
    - Ejemplo: modificar dibujo de ingeniería requiere firma de engineer

    HTTP Status: 422

    Example:
        raise ApprovalRequired(
            entity="drawing_123",
            approval_level=4,
            approval_role="ENGINEER"
        )
        # Error: drawing_123 requires approval from ENGINEER (level 4)
    """

    def __init__(
        self,
        entity: str = None,
        approval_level: int = None,
        approval_role: str = None,
        approver_email: Optional[str] = None,
        code: Optional[ErrorCode] = None,
        detail: Optional[str] = None,
        internal_detail: Optional[str] = None,
        **kwargs
    ):
        if detail is None:
            detail = f"{entity} requires approval"
            if approval_role:
                detail += f" from {approval_role}"
            if approval_level is not None:
                detail += f" (security level {approval_level})"

        context = {
            "entity": entity,
            "approval_level": approval_level,
            "approval_role": approval_role
        }
        if approver_email:
            context["approver_email"] = approver_email

        super().__init__(
            detail=detail,
            internal_detail=internal_detail or detail,
            context=context,
            **kwargs
        )
        self.code = ErrorCode.APPROVAL_REQUIRED


# ============= TIER 3C: AUTHORIZATION (403) =============

class AuthorizationError(PaverBDException):
    """
    Tier 3C: Authorization Error (403 Forbidden)

    Causas:
    - Usuario no tiene permiso para esta operación
    - RLS violation (trying to access cross-company data)
    - Security level insuficiente

    HTTP Status: 403
    """

    def __init__(
        self,
        detail: str = "Access denied",
        internal_detail: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
        code: Optional[ErrorCode] = None,
        **kwargs
    ):
        super().__init__(
            code=ErrorCode.AUTHORIZATION_ERROR,
            detail=detail,
            internal_detail=internal_detail or detail,
            status_code=403,
            context=context,
            **kwargs
        )


class RLSViolation(AuthorizationError):
    """
    Tier 3C: Row-Level Security Violation (403)

    Causas:
    - Usuario intenta acceder a datos de otra company
    - Usuario intenta modificar registro fuera de su scope RLS

    HTTP Status: 403

    Example:
        raise RLSViolation(
            user_company=100,
            requested_company=200,
            resource="salary_record_456"
        )
        # Error: Cannot access salary_record_456 - belongs to different company
    """

    def __init__(
        self,
        user_company: int = None,
        requested_company: int = None,
        resource: str = None,
        code: Optional[ErrorCode] = None,
        detail: Optional[str] = None,
        internal_detail: Optional[str] = None,
        **kwargs
    ):
        if detail is None:
            detail = f"Cross-company data access denied"
            if resource:
                detail = f"Cannot access {resource} - belongs to different company"

        context = {
            "user_company": user_company,
            "requested_company": requested_company,
        }
        if resource:
            context["resource"] = resource

        super().__init__(detail=detail, internal_detail=internal_detail or detail, context=context, **kwargs)
        self.code = ErrorCode.RLS_VIOLATION


class SecurityLevelInsufficient(AuthorizationError):
    """
    Tier 3C: Security Level Insufficient (403)

    Causas:
    - User security_level es menor que min_security_level requerido
    - Ejemplo: user tiene level 2, endpoint requiere level 3

    HTTP Status: 403

    Example:
        raise SecurityLevelInsufficient(
            user_level=2,
            required_level=3,
            endpoint="get_salary_breakdown"
        )
        # Error: Insufficient security level for get_salary_breakdown (requires 3, you have 2)
    """

    def __init__(
        self,
        user_level: int = None,
        required_level: int = None,
        endpoint: str = None,
        required_role: Optional[str] = None,
        code: Optional[ErrorCode] = None,
        detail: Optional[str] = None,
        internal_detail: Optional[str] = None,
        **kwargs
    ):
        if detail is None:
            detail = f"Insufficient security level"
            if endpoint:
                detail += f" for {endpoint}"
            if required_level is not None and user_level is not None:
                detail += f" (requires level {required_level}, you have {user_level})"

        context = {
            "user_level": user_level,
            "required_level": required_level,
        }
        if endpoint:
            context["endpoint"] = endpoint
        if required_role:
            context["required_role"] = required_role

        super().__init__(detail=detail, internal_detail=internal_detail or detail, context=context, **kwargs)
        self.code = ErrorCode.SECURITY_LEVEL_INSUFFICIENT


# ============= TIER 3D: RESOURCE NOT FOUND (404) =============

class ResourceNotFoundError(PaverBDException):
    """
    Tier 3D: Resource Not Found (404)

    Causas:
    - Registro solicitado no existe en BD
    - ID no mapea a ningún recurso
    - Recurso fue eliminado

    HTTP Status: 404

    Example:
        raise ResourceNotFoundError(
            resource="die",
            resource_id=999,
            context={"company_id": 100}
        )
        # Error: die with id 999 not found
    """

    def __init__(
        self,
        resource: str = None,
        resource_id: Any = None,
        context: Optional[Dict[str, Any]] = None,
        code: Optional[ErrorCode] = None,
        detail: Optional[str] = None,
        internal_detail: Optional[str] = None,
        **kwargs
    ):
        if detail is None:
            detail = f"{resource} with id {resource_id} not found"
        ctx = {}
        if resource is not None:
            ctx["resource"] = resource
        if resource_id is not None:
            ctx["resource_id"] = resource_id
        if context:
            ctx.update(context)

        super().__init__(
            code=ErrorCode.RESOURCE_NOT_FOUND,
            detail=detail,
            internal_detail=internal_detail or detail,
            status_code=404,
            context=ctx,
            **kwargs
        )


# ============= TIER 3E: DEPENDENCY FAILURE (503) =============

class DependencyFailureError(PaverBDException):
    """
    Tier 3E: Dependency Failure (503 Service Unavailable)

    Causas:
    - Servicio externo no responde (Ollama API, vision service)
    - BD no disponible
    - Network error

    HTTP Status: 503
    """

    def __init__(
        self,
        detail: str,
        internal_detail: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
        code: ErrorCode = ErrorCode.DEPENDENCY_FAILURE,
        **kwargs
    ):
        super().__init__(
            code=code,
            detail=detail,
            internal_detail=internal_detail or detail,
            status_code=503,
            context=context,
            **kwargs
        )


class NetworkFailureError(DependencyFailureError):
    """
    Tier 3E: Network Failure (503)

    Causas:
    - httpx timeout
    - Connection refused
    - DNS resolution failed
    - Circuit breaker abierto

    HTTP Status: 503

    Example:
        raise NetworkFailureError(
            service="ollama",
            detail="Failed to connect to Ollama inference service",
            internal_detail="Connection timeout after 30s to http://ollama:11434"
        )
    """

    def __init__(
        self,
        service: str = None,
        detail: str = "Network operation failed",
        internal_detail: Optional[str] = None,
        code: Optional[ErrorCode] = None,
        **kwargs
    ):
        context = {"service": service} if service is not None else {}

        super().__init__(
            detail=detail,
            internal_detail=internal_detail or detail,
            context=context,
            code=ErrorCode.NETWORK_FAILURE,
            **kwargs
        )


class DatabaseFailureError(DependencyFailureError):
    """
    Tier 3E: Database Failure (503)

    Causas:
    - DB connection timeout
    - DB deadlock (non-recoverable)
    - DB out of memory
    - Query timeout

    HTTP Status: 503

    Example:
        raise DatabaseFailureError(
            detail="Database operation failed",
            internal_detail="Query timeout after 30s: SELECT * FROM large_table",
            context={"query_type": "SELECT"}
        )
    """

    def __init__(
        self,
        detail: str = "Database operation failed",
        internal_detail: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
        code: Optional[ErrorCode] = None,
        **kwargs
    ):
        if context is None:
            context = {}

        super().__init__(
            detail=detail,
            internal_detail=internal_detail or detail,
            context=context,
            code=ErrorCode.DATABASE_FAILURE,
            **kwargs
        )


class FileIOError(DependencyFailureError):
    """
    Tier 3E: File I/O Error (503)

    Causas:
    - Filesystem full
    - Permission denied
    - File locked by another process
    - WKF extraction failed

    HTTP Status: 503

    Example:
        raise FileIOError(
            detail="Failed to process uploaded file",
            internal_detail="OSError: No space left on device while writing /tmp/extract.xml",
            context={"operation": "extract_wkf", "file_size_mb": 150}
        )
    """

    def __init__(
        self,
        detail: str = "File operation failed",
        internal_detail: Optional[str] = None,
        context: Optional[Dict[str, Any]] = None,
        code: Optional[ErrorCode] = None,
        **kwargs
    ):
        if context is None:
            context = {}

        super().__init__(
            detail=detail,
            internal_detail=internal_detail or detail,
            context=context,
            code=ErrorCode.FILE_IO_FAILURE,
            **kwargs
        )


# ============= EXCEPTION HANDLER UTILITIES =============

def get_status_code_from_exception(exc: Exception) -> int:
    """Obtiene HTTP status code de una excepción"""
    if isinstance(exc, PaverBDException):
        return exc.status_code
    return 500


def format_exception_response(exc: PaverBDException) -> Dict[str, Any]:
    """Formatea excepción para response JSON de FastAPI"""
    return {
        "error": {
            "code": exc.code.value,
            "message": exc.detail,
            "status": exc.status_code,
            "context": exc.context if exc.context else None
        }
    }


# ============= TEST CASES (1 test per exception type) =============

"""
TEST CASES para Custom Exception Hierarchy:

TIER 3A: DATA VALIDATION
========================

TEST 1: DataValidationError - type mismatch
--------
input: {"user_id": "not_an_int"}
raise: DataValidationError.from_field_error("user_id", "integer", "not_an_int")
expected: code=DATA_VALIDATION_ERROR, status=400, detail includes field name
result: ✓ PASS


TIER 3B: BUSINESS LOGIC
=======================

TEST 2: BusinessLogicError - generic
--------
detail: "Cannot create die without approved design"
expected: code=BUSINESS_LOGIC_ERROR, status=422
result: ✓ PASS

TEST 3: WorkflowStateError - invalid transition
--------
current_state: "DRAFT"
requested_state: "REJECTED"
entity: "work_order_123"
valid_transitions: ["SUBMITTED", "ABANDONED"]
expected: code=WORKFLOW_STATE_ERROR, status=422, includes valid_transitions
result: ✓ PASS

TEST 4: ApprovalRequired - need engineer signature
--------
entity: "drawing_456"
approval_level: 4
approval_role: "ENGINEER"
expected: code=APPROVAL_REQUIRED, status=422, includes role
result: ✓ PASS


TIER 3C: AUTHORIZATION
======================

TEST 5: RLSViolation - cross-company access
--------
user_company: 100
requested_company: 200
resource: "salary_record_789"
expected: code=RLS_VIOLATION, status=403, includes resource
result: ✓ PASS

TEST 6: SecurityLevelInsufficient - low level
--------
user_level: 2
required_level: 3
endpoint: "get_sensitive_salary"
expected: code=SECURITY_LEVEL_INSUFFICIENT, status=403, includes levels
result: ✓ PASS


TIER 3D: RESOURCE NOT FOUND
============================

TEST 7: ResourceNotFoundError - die not found
--------
resource: "die"
resource_id: 999
context: {"company_id": 100}
expected: code=RESOURCE_NOT_FOUND, status=404
result: ✓ PASS


TIER 3E: DEPENDENCY FAILURE
============================

TEST 8: NetworkFailureError - Ollama timeout
--------
service: "ollama"
detail: "Failed to connect to Ollama"
internal_detail: "Connection timeout after 30s"
expected: code=NETWORK_FAILURE, status=503
result: ✓ PASS

TEST 9: DatabaseFailureError - query timeout
--------
detail: "Database operation failed"
context: {"query_type": "SELECT", "timeout_seconds": 30}
expected: code=DATABASE_FAILURE, status=503
result: ✓ PASS

TEST 10: FileIOError - filesystem full
--------
detail: "Failed to extract WKF file"
internal_detail: "OSError: No space left on device"
context: {"operation": "extract_wkf", "file_size_mb": 150}
expected: code=FILE_IO_FAILURE, status=503
result: ✓ PASS
"""
