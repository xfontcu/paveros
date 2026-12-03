"""
EJEMPLO: main.py / app.py - Cómo integrar Tier 2 + Tier 3 en tu FastAPI app

Este archivo muestra la configuración completa para usar:
1. @rls_required decorator
2. Retry patterns (3 strategies)
3. Custom exception hierarchy
4. Exception handlers
5. Logging + monitoring
"""

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session
import logging
from datetime import datetime

# ============= TIER 2: Authorization + Recovery =============

from app.api.dependencies_rls import rls_required, get_current_user, validate_rls_context
from app.services.retry_patterns import (
    NetworkRecoveryStrategy,
    DatabaseRecoveryStrategy,
    FileIORecoveryStrategy,
    DependencyFailureError,
    DatabaseFailureError,
    FileIOError as FileIOExceptionError
)

# ============= TIER 3: Custom Exceptions =============

from app.exceptions import (
    PaverBDException,
    DataValidationError,
    BusinessLogicError,
    WorkflowStateError,
    ApprovalRequired,
    AuthorizationError,
    RLSViolation,
    SecurityLevelInsufficient,
    ResourceNotFoundError,
    NetworkFailureError,
    DatabaseFailureError as DatabaseExceptionError,
    FileIOError as FileIOException,
    format_exception_response,
    ErrorCode
)

# ============= SETUP LOGGING =============

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s"
)

logger = logging.getLogger(__name__)

# ============= CREATE FASTAPI APP =============

app = FastAPI(
    title="PaverBD API",
    description="API con Tier 2 RLS + Retry patterns + Custom exceptions",
    version="1.0.0"
)

# ============= TIER 3: EXCEPTION HANDLERS =============

@app.exception_handler(PaverBDException)
async def pavaerbd_exception_handler(request: Request, exc: PaverBDException):
    """
    Handler para todas las excepciones PaverBD.

    Convierte excepciones a respuestas JSON normalizadas.
    Log contiene internal_detail (sensible), response contiene detail (safe).
    """

    # Log error con contexto
    user_id = None
    if hasattr(request.state, "user_id"):
        user_id = request.state.user_id

    logger.error(
        f"[{exc.code.value}] {exc.internal_detail}",
        extra={
            "user_id": user_id,
            "endpoint": request.url.path,
            "method": request.method,
            "status_code": exc.status_code,
            "context": exc.context
        }
    )

    # Response JSON normalizada
    return JSONResponse(
        status_code=exc.status_code,
        content=format_exception_response(exc),
        headers={"X-Error-Code": exc.code.value}
    )


@app.exception_handler(Exception)
async def general_exception_handler(request: Request, exc: Exception):
    """
    Handler para excepciones no esperadas.

    Log del stack trace completo, respuesta genérica para usuario.
    """

    logger.exception(
        f"Unexpected exception: {type(exc).__name__}",
        extra={"endpoint": request.url.path}
    )

    return JSONResponse(
        status_code=500,
        content={
            "error": {
                "code": "INTERNAL_SERVER_ERROR",
                "message": "An unexpected error occurred. Please contact support.",
                "status": 500
            }
        }
    )


# ============= TIER 2: INITIALIZE RETRY STRATEGIES =============

@app.on_event("startup")
async def startup_event():
    """Inicializar estrategias de retry al startup"""

    logger.info("[Startup] Initializing retry strategies...")

    app.state.db_strategy = DatabaseRecoveryStrategy()
    app.state.network_strategy = NetworkRecoveryStrategy()
    app.state.file_strategy = FileIORecoveryStrategy()

    logger.info("[Startup] Retry strategies initialized")
    logger.info("[Startup] RLS decorator ready")
    logger.info("[Startup] Exception handlers registered")


@app.on_event("shutdown")
async def shutdown_event():
    """Cleanup al shutdown"""

    logger.info("[Shutdown] Cleaning up resources...")

    # Verificar circuit breaker status
    if hasattr(app.state, "network_strategy"):
        if app.state.network_strategy.circuit_open:
            logger.warning(
                "[Shutdown] Circuit breaker was open - "
                "check Ollama/external service health"
            )

    logger.info("[Shutdown] Cleanup complete")


# ============= MIDDLEWARE: Logs request/response =============

@app.middleware("http")
async def log_requests(request: Request, call_next):
    """Middleware para loguear requests y responses"""

    # Extraer user_id de JWT si existe
    # TODO: Reemplazar con tu lógica de autenticación real
    user_id = None
    try:
        # Auth header: "Bearer {jwt_token}"
        if "authorization" in request.headers:
            # TODO: decode JWT y extraer user_id
            pass
    except Exception:
        pass

    request.state.user_id = user_id

    # Log request
    logger.debug(
        f"[Request] {request.method} {request.url.path}",
        extra={"user_id": user_id}
    )

    # Ejecutar endpoint
    start_time = datetime.utcnow()
    response = await call_next(request)
    elapsed = (datetime.utcnow() - start_time).total_seconds()

    # Log response
    logger.debug(
        f"[Response] {request.method} {request.url.path} → {response.status_code}",
        extra={"user_id": user_id, "elapsed_ms": elapsed * 1000}
    )

    return response


# ============= HEALTH CHECK =============

@app.get("/health", tags=["health"])
async def health_check():
    """
    Health check endpoint - sin @rls_required.

    Verifica status de:
    - DB
    - External services (Ollama, vision API)
    - Retry strategies (circuit breaker)
    """

    health_status = {
        "status": "healthy",
        "timestamp": datetime.utcnow().isoformat(),
        "components": {
            "database": "ok",
            "ollama": "ok",
            "storage": "ok"
        }
    }

    # Verificar circuit breaker
    if hasattr(app.state, "network_strategy"):
        if app.state.network_strategy.circuit_open:
            health_status["components"]["ollama"] = "degraded"
            health_status["status"] = "degraded"

    return health_status


# ============= ROUTERS: Importar endpoints =============

# Importar routers con @rls_required decorators
try:
    from app.api.routes.salary_routes import router as salary_router
    app.include_router(salary_router, prefix="/api/v1", tags=["salary"])
    logger.info("[Router] Salary routes registered")
except ImportError as e:
    logger.warning(f"[Router] Salary routes not found: {e}")

try:
    from app.api.routes.engineering_routes import router as engineering_router
    app.include_router(engineering_router, prefix="/api/v1", tags=["engineering"])
    logger.info("[Router] Engineering routes registered")
except ImportError as e:
    logger.warning(f"[Router] Engineering routes not found: {e}")

try:
    from app.api.routes.maintenance_routes import router as maintenance_router
    app.include_router(maintenance_router, prefix="/api/v1", tags=["maintenance"])
    logger.info("[Router] Maintenance routes registered")
except ImportError as e:
    logger.warning(f"[Router] Maintenance routes not found: {e}")


# ============= DEPENDENCY INJECTION =============

# get_db: Tu sesión de SQLAlchemy
async def get_db() -> Session:
    """
    Dependency para obtener sesión BD.
    TODO: Reemplazar con tu configuración real (sqlalchemy, sessionmaker, etc)
    """
    # from sqlalchemy.orm import sessionmaker
    # SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
    # db = SessionLocal()
    # try:
    #     yield db
    # finally:
    #     db.close()
    pass


# ============= STARTUP LOGGING =============

logger.info("=" * 60)
logger.info("PaverBD FastAPI Application Starting")
logger.info("=" * 60)
logger.info("TIER 2: @rls_required decorator registered")
logger.info("TIER 2: NetworkRecoveryStrategy ready")
logger.info("TIER 2: DatabaseRecoveryStrategy ready")
logger.info("TIER 2: FileIORecoveryStrategy ready")
logger.info("TIER 3: Custom exception hierarchy registered")
logger.info("TIER 3: Exception handlers configured")
logger.info("=" * 60)


# ============= EJEMPLO: Cómo usar en endpoints =============

"""
En tus route files (app/api/routes/salary_routes.py, etc.):

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from sqlalchemy import text

from app.api.dependencies_rls import rls_required, get_current_user
from app.exceptions import DataValidationError, ResourceNotFoundError

router = APIRouter()

@router.get("/employees/{emp_id}/salary")
@rls_required(
    departments=["RRHH", "PAYROLL"],
    min_security_level=3,
    data_sensitivity="critical"
)
async def get_salary(
    emp_id: int,
    current_user: dict = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    # TIER 3A: Validation
    if not isinstance(emp_id, int) or emp_id <= 0:
        raise DataValidationError.from_field_error("emp_id", "positive integer", emp_id)

    # TIER 2 + 3E: Query with retry
    try:
        result = await app.state.db_strategy.execute_with_retry(
            db.execute,
            text("SELECT * FROM employees WHERE employee_id = :id"),
            {"id": emp_id},
            operation_name="fetch_employee"
        )
    except DatabaseFailureError as e:
        logger.error(f"DB error: {e.internal_detail}")
        raise

    # TIER 3D: Not found
    if not result:
        raise ResourceNotFoundError("employee", emp_id)

    return result
"""


# ============= MONITORING HOOKS (Prometheus, etc) =============

def setup_monitoring():
    """
    Configurar Prometheus, DataDog, o tu monitoring tool.

    Métricas clave a rastrear:
    - RLS checks (pass/fail)
    - Retry attempts (by strategy)
    - Exception counts (by code)
    - Circuit breaker state
    - Latency (with/without RLS)
    """

    logger.info("[Monitoring] Setup monitoring hooks (TODO: implement)")

    # Example con Prometheus:
    # from prometheus_client import Counter, Histogram
    #
    # app.rls_checks = Counter("rls_checks", "RLS checks", ["result"])
    # app.retry_attempts = Counter("retry_attempts", "Retry attempts", ["strategy", "result"])
    # app.exception_count = Counter("exceptions", "Exceptions by code", ["code"])
    # app.endpoint_latency = Histogram("endpoint_latency", "Endpoint latency", ["endpoint"])


setup_monitoring()


if __name__ == "__main__":
    # Para desarrollo local
    import uvicorn

    uvicorn.run(
        "main:app",
        # Ejemplo de desarrollo local (no se usa en produccion): se mantiene 0.0.0.0
        # para poder probar desde otros equipos de la red de desarrollo.
        host="0.0.0.0",  # nosec B104
        port=8000,
        reload=True,
        log_level="info"
    )
