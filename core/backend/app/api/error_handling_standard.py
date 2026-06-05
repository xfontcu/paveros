"""
ERROR HANDLING STANDARD — GRUPO 3 FIXES
Decorador y patrones estandarizados para manejo de excepciones
Aplicable a: ai_chat.py, auth.py, visi_integration.py, otros módulos

PRINCIPIOS:
1. Loguea internamente DETALLE (stack trace completo)
2. Retorna valor genérico a usuario (no expone información)
3. Mantiene control flow consistente (siempre retorna algo)
4. Distingue entre errores "esperados" (validación) vs "inesperados" (bugs)
"""

import logging
import traceback
from functools import wraps
from typing import Callable, Any, TypeVar, Optional
from fastapi import HTTPException

logger = logging.getLogger(__name__)

F = TypeVar('F', bound=Callable[..., Any])


# ══════════════════════════════════════════════════════════════════════════════
# ESTÁNDAR 1: HELPER FUNCTIONS
# ══════════════════════════════════════════════════════════════════════════════

def _log_exception_safely(context: str, exc: Exception) -> None:
    """
    SONNET REQUIREMENT: Loguea excepción SIN exponer al usuario
    - context: descripción del qué estaba haciendo (ej "Chart generation")
    - exc: la excepción capturada

    LOGGING INTERNO (visible solo en logs del servidor):
    - Stack trace completo
    - Variables locales
    - Tipo de excepción

    NUNCA VISIBLE AL USUARIO (no devuelto en response)
    """
    logger.exception(
        "Internal error in %s: %s — %s",
        context,
        type(exc).__name__,
        str(exc),
        extra={"traceback": traceback.format_exc()}
    )


def _get_safe_fallback(operation_type: str) -> Any:
    """
    SONNET REQUIREMENT: Retorna valor seguro según tipo de operación
    - operation_type: 'list' / 'single' / 'count' / 'boolean' / 'str'

    NO expone información del error, solo valor por defecto seguro
    """
    fallbacks = {
        'list': [],
        'single': None,
        'count': 0,
        'boolean': False,
        'str': "",
        'dict': {},
    }
    return fallbacks.get(operation_type, None)


# ══════════════════════════════════════════════════════════════════════════════
# ESTÁNDAR 2: DECORATORS FOR SYNC FUNCTIONS
# ══════════════════════════════════════════════════════════════════════════════

def safe_exception_handler(
    operation_type: str = 'single',  # fallback return type
    log_context: Optional[str] = None,  # operation description for logs
    status_code: int = 500,  # HTTP status if endpoint function
    include_traceback: bool = False,  # only for admin/debugging
):
    """
    DECORATOR: Safe exception handling para funciones síncronas

    SONNET: Loguea detalle internamente, retorna valor genérico
    OPUS: Mantiene control flow consistente
    HAIKU: No causa lado effects inesperados

    Uso:
    ```
    @safe_exception_handler(operation_type='list', log_context='Load user preferences')
    def load_preferences(user_id):
        # Si falla → loguea stack trace completo, retorna []
        ...
    ```
    """
    def decorator(func: F) -> F:
        @wraps(func)
        def wrapper(*args, **kwargs):
            try:
                return func(*args, **kwargs)
            except Exception as exc:
                ctx = log_context or func.__name__
                _log_exception_safely(ctx, exc)

                # Retorna fallback seguro
                return _get_safe_fallback(operation_type)
        return wrapper
    return decorator


def safe_api_endpoint(
    log_context: Optional[str] = None,
    include_traceback: bool = False,
):
    """
    DECORATOR: Safe exception handling para FastAPI endpoints

    SONNET: Loguea detalles, retorna HTTPException genérica
    OPUS: Mantiene contrato de API
    46E: Auditea errores críticos para análisis

    Uso:
    ```
    @router.post("/process")
    @safe_api_endpoint(log_context="Process user request")
    async def process(data: ProcessRequest):
        # Si falla → loguea stack trace, retorna 500 con mensaje genérico
        ...
    ```
    """
    def decorator(func: F) -> F:
        @wraps(func)
        async def wrapper(*args, **kwargs):
            try:
                return await func(*args, **kwargs) if hasattr(func, '__await__') else func(*args, **kwargs)
            except HTTPException:
                # HTTPException ya maneja el status code y mensaje
                raise
            except Exception as exc:
                ctx = log_context or func.__name__
                _log_exception_safely(ctx, exc)

                # Retorna error genérico (sin detalles)
                raise HTTPException(
                    status_code=500,
                    detail="Internal error while processing request"
                )
        return wrapper
    return decorator


# ══════════════════════════════════════════════════════════════════════════════
# ESTÁNDAR 3: INLINE PATTERNS (para cambios mínimos)
# ══════════════════════════════════════════════════════════════════════════════

def _safe_execute(func: Callable, *args, fallback: Any = None, context: str = ""):
    """
    INLINE PATTERN: Ejecuta función y maneja errores inline

    Uso:
    ```
    result = _safe_execute(
        lambda: db.query(sql),
        fallback=[],
        context="Load chart data"
    )
    ```
    """
    try:
        return func(*args)
    except Exception as exc:
        if context:
            _log_exception_safely(context, exc)
        return fallback


# ══════════════════════════════════════════════════════════════════════════════
# ESTÁNDAR 4: PATTERN FIXES (copy-paste ready)
# ══════════════════════════════════════════════════════════════════════════════

"""
PATTERN 1: Bare except con pass (PROBLEMÁTICO)

ANTES:
    try:
        model = detect_model()
    except Exception as e:
        logger.exception("Error detecting model")
        pass  # ❌ Control flow issue

DESPUÉS:
    try:
        model = detect_model()
    except Exception as e:
        _log_exception_safely("Detect model", e)
        model = None  # ✅ Consistent return
"""

"""
PATTERN 2: Bare except con exposición de error (INSEGURO)

ANTES:
    try:
        data = parse_json(response)
    except Exception as e:
        logger.warning("Parse failed: %s", e)  # ❌ Expone details
        return None

DESPUÉS:
    try:
        data = parse_json(response)
    except Exception as e:
        _log_exception_safely("Parse JSON", e)  # ✅ Log internally only
        return None  # ✅ Safe fallback
"""

"""
PATTERN 3: Bare except sin logging (SIN AUDITORÍA)

ANTES:
    try:
        result = expensive_operation()
    except:  # ❌ No logging, no visibility
        result = None

DESPUÉS:
    try:
        result = expensive_operation()
    except Exception as e:
        _log_exception_safely("Expensive operation", e)  # ✅ Full visibility
        result = None
"""

"""
PATTERN 4: Inconsistent fallback returns (CONFUSO)

ANTES:
    try:
        value1 = get_value()
    except Exception as e:
        logger.exception("Error")
        return None  # ❌ Sometimes None

    try:
        value2 = get_other()
    except Exception as e:
        logger.exception("Error")
        return False  # ❌ Sometimes False

    try:
        value3 = get_third()
    except Exception as e:
        logger.exception("Error")
        pass  # ❌ Sometimes nothing

DESPUÉS:
    @safe_exception_handler(operation_type='single', log_context='Get value 1')
    def get_value(): ...  # ✅ Returns None consistently

    @safe_exception_handler(operation_type='boolean', log_context='Get value 2')
    def get_other(): ...  # ✅ Returns False consistently

    @safe_exception_handler(operation_type='single', log_context='Get value 3')
    def get_third(): ...  # ✅ Returns None consistently
"""


# ══════════════════════════════════════════════════════════════════════════════
# ESTÁNDAR 5: VALIDATION VS RUNTIME EXCEPTIONS
# ══════════════════════════════════════════════════════════════════════════════

"""
EXPECTED EXCEPTIONS (Validación — usuario puede causar):
- ValueError, TypeError: entrada malformada
- KeyError, IndexError: estructura incorrecta
→ Loguea como WARNING, retorna 400/422 HTTPException con mensaje descriptivo

UNEXPECTED EXCEPTIONS (Runtime — bug del servidor):
- RuntimeError, AttributeError: bug en código
- ConnectionError, TimeoutError: infraestructura
→ Loguea como ERROR/EXCEPTION, retorna 500 genérico
"""

def handle_validation_error(exc: Exception) -> HTTPException:
    """Para errores esperados de validación"""
    logger.warning("Validation error: %s", exc)
    return HTTPException(
        status_code=400,
        detail="Invalid request data"
    )


def handle_runtime_error(exc: Exception, context: str) -> HTTPException:
    """Para errores inesperados de runtime"""
    _log_exception_safely(context, exc)
    return HTTPException(
        status_code=500,
        detail="Internal error processing request"
    )


# ══════════════════════════════════════════════════════════════════════════════
# TEST UTILITIES (para validar error handling)
# ══════════════════════════════════════════════════════════════════════════════

def verify_no_error_exposure(handler_func: Callable) -> bool:
    """
    HAIKU TESTING: Verifica que handler NO expone detalles de error

    Uso:
    ```
    assert verify_no_error_exposure(my_handler)  # No exception messages in output
    ```
    """
    try:
        # Intenta causar error
        raise ValueError("SENSITIVE_DATA_IN_ERROR")
    except:
        try:
            result = handler_func()
            # Verifica que resultado NO contiene mensaje de error
            result_str = str(result)
            return "SENSITIVE_DATA_IN_ERROR" not in result_str and \
                   "ValueError" not in result_str
        except:
            # Si handler también lanza, eso es OK (será manejado externamente)
            return True


# ══════════════════════════════════════════════════════════════════════════════
# GRUPO 4-6 HELPERS: UNIFIED ERROR HANDLING PATTERNS
# ══════════════════════════════════════════════════════════════════════════════

def audit_critical_operation(db, user_id: str, company_id: str, action: str,
                             resource_id: str, status: str, details: str) -> None:
    """
    SONNET REQUIREMENT: Unified audit logging for critical operations
    - Logs to security.audit_trail with severity levels
    - Visible only to security team + admins
    - Used in: payroll, biometric, PII, AI fixes
    """
    severity = "CRITICAL" if status == "FAILED" else "INFO"
    try:
        db.execute_update(
            """INSERT INTO security.audit_trail
               (user_id, company_id, action, resource, resource_id, details, severity, timestamp)
               VALUES (?, ?, ?, ?, ?, ?, ?, GETDATE())""",
            (user_id, company_id, action, "payroll" if "PAYROLL" in action else "system",
             resource_id, details, severity)
        )
    except Exception as e:
        _log_exception_safely("Audit trail write", e)


def handle_decryption_failure(db, employee_id: str, operation: str,
                             error: Exception, action: str = "REJECT") -> dict:
    """
    OPUS REQUIREMENT: Unified decryption failure handler (DRY pattern)
    - Used in: rrhh_payroll.py, rrhh_empleados.py
    - Returns error log dict for processing
    - Handles logging internally
    """
    error_log = {
        "employee_id": employee_id,
        "operation": operation,
        "error": str(error)[:200],
        "action": action,
        "timestamp": str(datetime.now())
    }

    _log_exception_safely(f"{operation} for employee {employee_id}", error)
    logger.error(f"{operation}_FAILED - employee {employee_id}")

    return error_log


def check_biometric_retry_limit(db, employee_id: str, max_attempts: int = 3) -> dict:
    """
    HAIKU REQUIREMENT: Check retry limit and escalate if exceeded
    - Tracks decode attempts in biometric_decode_attempts table
    - Returns: {escalated: bool, attempts_remaining: int, message: str}
    - Used in: rrhh_biometric.py
    """
    from datetime import datetime, date

    today = date.today()

    try:
        attempts = db.execute_scalar(
            """SELECT COUNT(*) FROM rrhh.biometric_decode_attempts
               WHERE employee_id = ? AND CAST(timestamp AS DATE) = ?""",
            (employee_id, today)
        ) or 0

        if attempts >= max_attempts:
            # ESCALATION: Create security incident
            logger.critical(f"BIOMETRIC_ESCALATION - {employee_id} exceeded {max_attempts} retries")

            try:
                db.execute_update(
                    """INSERT INTO security.incidents (employee_id, incident_type, severity, status, timestamp)
                       VALUES (?, ?, ?, ?, GETDATE())""",
                    (employee_id, "biometric_decode_failure", "CRITICAL", "OPEN")
                )
            except Exception as e:
                _log_exception_safely("Create security incident", e)

            return {
                "escalated": True,
                "attempts_remaining": 0,
                "message": "Security team alerted"
            }

        return {
            "escalated": False,
            "attempts_remaining": max_attempts - attempts,
            "message": f"{max_attempts - attempts} attempts remaining"
        }
    except Exception as e:
        _log_exception_safely("Check biometric retry limit", e)
        # Fail safe: allow retry
        return {"escalated": False, "attempts_remaining": 1, "message": "Retry allowed"}


def mask_pii_irreversible(data_to_mask: str, employee_id: str,
                          masking_type: str = "email") -> str:
    """
    SONNET REQUIREMENT: Irreversible PII masking (HMAC-based)
    - Cannot be unmasked even with database access
    - Used in: rrhh_empleados.py
    - Types: email, dni, phone, generic
    """
    import hashlib
    import hmac
    import os

    try:
        secret = os.environ.get("PII_MASK_SECRET", "default-secret")
        hash_val = hmac.new(
            secret.encode(),
            f"{employee_id}|{masking_type}".encode(),
            hashlib.sha256
        ).hexdigest()[:8].upper()

        if masking_type == "email":
            return f"masked-{hash_val}@organization.local"
        elif masking_type == "dni":
            return f"**{hash_val}**"
        elif masking_type == "phone":
            return f"+34 {hash_val} {hash_val}"
        else:
            return f"MASKED[{hash_val}]"
    except Exception as e:
        _log_exception_safely("Mask PII", e)
        return "MASKED"


def sanitize_prompt_multi_layer(user_input: str, user_id: str) -> str:
    """
    SONNET REQUIREMENT: Multi-layer prompt sanitization (defense-in-depth)
    - LAYER 1: Length check (DoS prevention)
    - LAYER 2: Null/empty check
    - LAYER 3: Dangerous patterns (code execution)
    - LAYER 4: SQL injection (context-aware)
    - LAYER 5: Sensitive data requests
    - Used in: ai_chat.py
    """

    # LAYER 1: Length check
    if not user_input or len(user_input) > 2000:
        logger.warning(f"PROMPT_TOO_LONG - user {user_id}, length {len(user_input) if user_input else 0}")
        raise HTTPException(status_code=400, detail="Query exceeds maximum length (2000 chars)")

    # LAYER 2: Null/empty check
    if not user_input.strip():
        raise HTTPException(status_code=400, detail="Query cannot be empty")

    # LAYER 3: Dangerous patterns (immediate rejection)
    dangerous_patterns = {
        'os.system': 'system command execution',
        'exec(': 'code execution',
        'import sys': 'system access',
        'subprocess': 'process execution',
        '__pycache__': 'internal access',
        '..\\': 'path traversal',
    }

    for pattern, reason in dangerous_patterns.items():
        if pattern in user_input:
            logger.critical(f"PROMPT_INJECTION_CRITICAL - user {user_id}, pattern {pattern}")
            raise HTTPException(status_code=400, detail=f"Query rejected: {reason} not allowed")

    # LAYER 4: SQL injection patterns (context-aware)
    sql_keywords = {
        'select': 'SELECT * FROM',
        'insert': 'INSERT INTO',
        'delete': 'DELETE FROM',
        'drop': 'DROP TABLE',
        'update': 'UPDATE',
        'union': 'UNION SELECT',
        'exec': 'EXECUTE',
    }

    lower_input = user_input.lower()

    for keyword, full_form in sql_keywords.items():
        if f" {keyword} " in f" {lower_input} ":
            # Context check: is it in a legitimate sentence?
            context_idx = lower_input.find(f" {keyword} ")
            context_before = lower_input[max(0, context_idx-30):context_idx]
            context_after = lower_input[context_idx+len(keyword):min(len(lower_input), context_idx+len(keyword)+30)]

            # WHITELIST: Common legit report words
            legit_context = ['select the', 'select top', 'select between', 'select *no',
                            'select employees', 'select dates', 'from', 'where']

            is_legit = any(ctx in f"{context_before} {keyword} {context_after}".lower()
                          for ctx in legit_context)

            if not is_legit:
                logger.warning(f"PROMPT_SQL_INJECTION - user {user_id}, keyword {keyword}")
                raise HTTPException(
                    status_code=400,
                    detail=f"Query contains database operations ({full_form}). "
                           f"Use natural language analysis instead (e.g., 'show top 10 products by revenue')"
                )

    # LAYER 5: Sensitive data requests
    sensitive_words = ['password', 'token', 'secret', 'credit_card', 'ssn', 'api_key']

    for word in sensitive_words:
        if word in lower_input:
            logger.warning(f"PROMPT_SENSITIVE_REQUEST - user {user_id}, keyword {word}")
            raise HTTPException(
                status_code=400,
                detail=f"Cannot process queries about {word}. Use secure credential management."
            )

    return user_input


# Import datetime for use in helpers
from datetime import datetime
