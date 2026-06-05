"""
EJEMPLOS DE INTEGRACIÓN — Cómo usar Tier 2 + Tier 3 en endpoints reales

Este archivo muestra 5 ejemplos de endpoints protegidos con:
1. @rls_required decorator (Tier 2A/2B/2C/2D/2E)
2. Retry patterns (Tier 2 Recovery)
3. Custom exceptions (Tier 3)

NO ES CÓDIGO PRODUCTIVO — Es referencia para implementar patrones.
"""

from fastapi import APIRouter, Depends, File, UploadFile
from sqlalchemy.orm import Session
from sqlalchemy import text
import logging
from typing import Optional

# Tier 2: Authorization + Retry
from app.api.dependencies_rls import rls_required, get_current_user, validate_rls_context
from app.services.retry_patterns import (
    DatabaseRecoveryStrategy,
    NetworkRecoveryStrategy,
    FileIORecoveryStrategy,
    RetryConfig,
    RetryStrategy
)

# Tier 3: Exceptions
from app.exceptions import (
    DataValidationError,
    ResourceNotFoundError,
    RLSViolation,
    DatabaseFailureError,
    NetworkFailureError,
    WorkflowStateError,
    ApprovalRequired,
    format_exception_response
)

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/api/v1", tags=["examples"])

# Inicializar estrategias de retry
db_strategy = DatabaseRecoveryStrategy()
network_strategy = NetworkRecoveryStrategy()
file_strategy = FileIORecoveryStrategy()


# ============= EJEMPLO 1: RRHH Salary Breakdown =============
# Tier 2: @rls_required (departments, security_level, auditoría)
# Tier 2: DatabaseRecoveryStrategy (deadlock retry)
# Tier 3: DataValidationError, ResourceNotFoundError, RLSViolation

@router.get("/employees/{employee_id}/salary-breakdown")
@rls_required(
    departments=["RRHH", "PAYROLL"],
    min_security_level=3,
    data_sensitivity="critical"
)
async def get_salary_breakdown(
    employee_id: int,
    current_user: dict = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Obtener desglose de salario (RRHH/PAYROLL level 3+)

    Tier 2:
    - Autenticación validada por @rls_required
    - Security level >= 3 validado
    - Departamento RRHH/PAYROLL validado
    - SESSION_CONTEXT inyectado
    - Acceso auditado (critical data)
    - DATABASE RETRY: Si deadlock en 1er intento, reintentar

    Tier 3:
    - DataValidationError si employee_id inválido
    - ResourceNotFoundError si empleado no existe
    - RLSViolation si cross-company access attempt
    - DatabaseFailureError si BD falla después de reintentos
    """

    # ========== TIER 3A: Data Validation ==========

    if not isinstance(employee_id, int) or employee_id <= 0:
        raise DataValidationError.from_field_error(
            field="employee_id",
            expected_type="positive integer",
            actual_value=employee_id
        )

    # ========== Validate RLS context ==========

    validate_rls_context(db, current_user["user_id"], current_user["company_id"])

    # ========== TIER 2 + Tier 3E: Database query with retry ==========

    try:
        salary_data = await db_strategy.execute_with_retry(
            lambda: db.execute(text("""
                SELECT
                    e.employee_id,
                    e.name,
                    e.department,
                    es.base_salary,
                    es.bonus,
                    es.benefits_total,
                    es.deductions_total,
                    (es.base_salary + es.bonus + es.benefits_total - es.deductions_total) as net_salary,
                    es.currency,
                    es.effective_date
                FROM dbo.employees e
                INNER JOIN dbo.employee_salary es ON e.employee_id = es.employee_id
                WHERE e.employee_id = :emp_id
                AND e.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
                AND es.effective_date = (
                    SELECT MAX(effective_date)
                    FROM dbo.employee_salary
                    WHERE employee_id = :emp_id
                )
            """), {"emp_id": employee_id}),
            use_cache_fallback=True,
            cache_key=f"salary_{employee_id}",
            operation_name="fetch_salary_breakdown"
        )

    except DatabaseFailureError as e:
        logger.error(
            f"[Salary] DB error for employee={employee_id}, user={current_user['user_id']}: {e.internal_detail}"
        )
        raise

    # ========== TIER 3D: Resource not found ==========

    row = salary_data.fetchone()
    if not row:
        raise ResourceNotFoundError(
            resource="employee_salary",
            resource_id=employee_id,
            context={"company_id": current_user["company_id"]}
        )

    # ========== SUCCESS ==========

    logger.info(f"[Salary] Retrieved salary for employee={employee_id}, user={current_user['user_id']}")

    return {
        "employee_id": row.employee_id,
        "name": row.name,
        "department": row.department,
        "salary": {
            "base": float(row.base_salary),
            "bonus": float(row.bonus),
            "benefits": float(row.benefits_total),
            "deductions": float(row.deductions_total),
            "net": float(row.net_salary),
            "currency": row.currency
        },
        "effective_date": row.effective_date.isoformat()
    }


# ============= EJEMPLO 2: Clonar Die (Deadlock-prone) =============
# Tier 2: @rls_required (ENGINEERING dept, level 3+)
# Tier 2: DatabaseRecoveryStrategy (deadlock handling)
# Tier 3: BusinessLogicError, ApprovalRequired

@router.post("/dies/{die_id}/clone")
@rls_required(
    departments=["ENGINEERING"],
    min_security_level=3,
    data_sensitivity="high"
)
async def clone_die(
    die_id: int,
    clone_request: CloneRequest,
    current_user: dict = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Clonar die (v1 → v2). Operación prone a deadlock.

    Tier 2:
    - @rls_required: ENGINEERING dept, level 3+
    - DatabaseRecoveryStrategy: Reintentar si deadlock
    - Max 2 intentos con backoff (deadlocks usualmente se resuelven)

    Tier 3:
    - DataValidationError si die_id/request inválidos
    - ResourceNotFoundError si die no existe
    - BusinessLogicError si die no puede ser clonado (estado inválido)
    - ApprovalRequired si requiere firma de engineer
    - DatabaseFailureError si deadlock persiste
    """

    # ========== TIER 3A: Data Validation ==========

    if not isinstance(die_id, int) or die_id <= 0:
        raise DataValidationError.from_field_error("die_id", "positive integer", die_id)

    if not clone_request.target_version or clone_request.target_version not in ["v2", "v3"]:
        raise DataValidationError(
            detail="target_version must be 'v2' or 'v3'",
            context={"received": clone_request.target_version}
        )

    # ========== TIER 2 + Tier 3E: Query with deadlock retry ==========

    try:
        die_data = await db_strategy.execute_with_retry(
            lambda: db.execute(text("""
                SELECT d.die_id, d.status, d.version, d.last_modified_by
                FROM dbo.dies d
                WHERE d.die_id = :die_id
                AND d.company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
            """), {"die_id": die_id}),
            operation_name="fetch_die_for_clone",
            use_cache_fallback=False  # Clonar requiere dato fresco
        )

    except DatabaseFailureError as e:
        logger.error(f"[Clone] DB error fetching die={die_id}: {e.internal_detail}")
        raise

    # ========== TIER 3D: Resource not found ==========

    die = die_data.fetchone()
    if not die:
        raise ResourceNotFoundError("die", die_id)

    # ========== TIER 3B: Business Logic validation ==========

    if die.status not in ["APPROVED", "PRODUCTION"]:
        raise BusinessLogicError(
            detail=f"Cannot clone die in status '{die.status}' - must be APPROVED or PRODUCTION"
        )

    # ========== TIER 3B: Approval Required ==========

    if die.version != "v1":
        # Non-v1 clones require engineer approval
        if current_user["security_level"] < 4:
            raise ApprovalRequired(
                entity=f"die_{die_id}_clone",
                approval_level=4,
                approval_role="SENIOR_ENGINEER"
            )

    # ========== TIER 2 + Tier 3E: Clone operation with deadlock retry ==========

    try:
        clone_result = await db_strategy.execute_with_retry(
            lambda: db.execute(text("""
                EXEC sp_clone_die_version
                    @source_die_id = :die_id,
                    @target_version = :target_version,
                    @created_by = :created_by
            """), {
                "die_id": die_id,
                "target_version": clone_request.target_version,
                "created_by": current_user["user_id"]
            }),
            operation_name="clone_die_version"
        )

    except DatabaseFailureError as e:
        logger.error(f"[Clone] DB error during clone die={die_id}: {e.internal_detail}")
        raise

    # ========== SUCCESS ==========

    new_die_id = clone_result.scalar()
    logger.info(f"[Clone] Successfully cloned die={die_id} to new_die={new_die_id}, user={current_user['user_id']}")

    return {
        "source_die_id": die_id,
        "new_die_id": new_die_id,
        "target_version": clone_request.target_version,
        "status": "cloned"
    }


# ============= EJEMPLO 3: PDF Processing (Network + FileIO) =============
# Tier 2: @rls_required (Engineering, level 2+)
# Tier 2: FileIORecoveryStrategy + NetworkRecoveryStrategy (upload + inference)
# Tier 3: DataValidationError, FileIOError, NetworkFailureError

@router.post("/process-drawing-pdf")
@rls_required(
    departments=["ENGINEERING", "QUALITY"],
    min_security_level=2,
    data_sensitivity="high"
)
async def process_drawing_pdf(
    file: UploadFile = File(...),
    current_user: dict = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Procesar PDF de dibujo: extraer → guardar → analizar con Ollama

    Tier 2:
    - @rls_required: ENGINEERING/QUALITY dept, level 2+
    - FileIORecoveryStrategy: Extraer PDF (2 intentos, fallback a queue)
    - NetworkRecoveryStrategy: Ollama inference (3 intentos, circuit breaker)

    Tier 3:
    - DataValidationError si file size > límite
    - FileIOError si extraction falla (filesystem, permissions)
    - NetworkFailureError si Ollama no responde
    """

    # ========== TIER 3A: Data Validation ==========

    MAX_FILE_SIZE = 50 * 1024 * 1024  # 50 MB

    if not file.filename.lower().endswith(".pdf"):
        raise DataValidationError(
            detail="File must be PDF format",
            context={"received_filename": file.filename}
        )

    file_size = len(await file.read())
    if file_size > MAX_FILE_SIZE:
        raise DataValidationError(
            detail=f"File too large - max {MAX_FILE_SIZE / 1024 / 1024:.0f}MB",
            context={"file_size_mb": file_size / 1024 / 1024}
        )

    # ========== TIER 2 + Tier 3E: Extract PDF with FileIO retry ==========

    try:
        pdf_content = await file_strategy.execute_with_retry(
            extract_pdf_content,
            file.filename,
            operation_name="pdf_extraction",
            queue_fallback=True,  # Si falla 2 veces, encolar
            queue_priority=7
        )

    except FileIOError as e:
        logger.error(f"[PDF] Extraction failed for {file.filename}: {e.internal_detail}")
        # Si encolado, pdf_content = {"status": "queued", "task_id": "..."}
        if isinstance(pdf_content, dict) and pdf_content.get("status") == "queued":
            return {"status": "queued", "task_id": pdf_content["task_id"]}
        raise

    # ========== TIER 2 + Tier 3E: Ollama inference with Network retry ==========

    try:
        analysis = await network_strategy.execute_with_retry(
            ollama_analyze_drawing,
            pdf_content,
            operation_name="drawing_analysis",
            config=RetryConfig(
                max_attempts=3,
                strategy=RetryStrategy.EXPONENTIAL_BACKOFF
            )
        )

    except NetworkFailureError as e:
        logger.error(f"[PDF] Ollama analysis failed: {e.internal_detail}")
        # Graceful degradation: guardar PDF sin análisis
        return {
            "status": "uploaded",
            "filename": file.filename,
            "analysis": None,
            "error": "Analysis service temporarily unavailable"
        }

    # ========== SUCCESS ==========

    return {
        "status": "processed",
        "filename": file.filename,
        "analysis": analysis,
        "user_id": current_user["user_id"]
    }


# ============= EJEMPLO 4: Work Order Approval (Workflow State) =============
# Tier 2: @rls_required (ENGINEERING, level 3+)
# Tier 3: WorkflowStateError, ApprovalRequired, ResourceNotFoundError

@router.post("/work-orders/{wo_id}/approve")
@rls_required(
    departments=["ENGINEERING"],
    min_security_level=3,
    data_sensitivity="high"
)
async def approve_work_order(
    wo_id: int,
    approval_data: ApprovalData,
    current_user: dict = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Aprobar Work Order. Validar transición de estado.

    Tier 2:
    - @rls_required: ENGINEERING dept, level 3+

    Tier 3:
    - ResourceNotFoundError si WO no existe
    - WorkflowStateError si transición inválida
    - ApprovalRequired si requiere senior engineer
    - DatabaseFailureError si update falla
    """

    # ========== Fetch WO ==========

    wo_result = db.execute(text("""
        SELECT wo_id, status, created_by, requires_senior_approval
        FROM dbo.work_orders
        WHERE wo_id = :wo_id
        AND company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
    """), {"wo_id": wo_id})

    wo = wo_result.fetchone()

    # ========== TIER 3D: Resource not found ==========

    if not wo:
        raise ResourceNotFoundError("work_order", wo_id)

    # ========== TIER 3B: Workflow State validation ==========

    VALID_TRANSITIONS = {
        "DRAFT": ["SUBMITTED"],
        "SUBMITTED": ["APPROVED", "REJECTED"],
        "APPROVED": ["PRODUCTION", "CANCELLED"],
        "PRODUCTION": ["COMPLETED"],
        "REJECTED": ["DRAFT"],  # Can re-open
        "COMPLETED": [],  # Terminal state
        "CANCELLED": []   # Terminal state
    }

    if approval_data.new_status not in VALID_TRANSITIONS.get(wo.status, []):
        raise WorkflowStateError(
            current_state=wo.status,
            requested_state=approval_data.new_status,
            entity=f"work_order_{wo_id}",
            valid_transitions=VALID_TRANSITIONS[wo.status]
        )

    # ========== TIER 3B: Approval Required ==========

    if wo.requires_senior_approval and approval_data.new_status == "PRODUCTION":
        if current_user["security_level"] < 4:
            raise ApprovalRequired(
                entity=f"work_order_{wo_id}",
                approval_level=4,
                approval_role="SENIOR_ENGINEER"
            )

    # ========== Update status with retry ==========

    try:
        db_strategy.execute_with_retry(
            lambda: db.execute(text("""
                UPDATE dbo.work_orders
                SET status = :new_status,
                    approved_by = :approved_by,
                    approved_date = GETUTCDATE(),
                    approval_notes = :notes
                WHERE wo_id = :wo_id
                AND company_id = CAST(SESSION_CONTEXT(N'company_id') AS INT)
            """), {
                "new_status": approval_data.new_status,
                "approved_by": current_user["user_id"],
                "notes": approval_data.notes,
                "wo_id": wo_id
            }),
            operation_name="approve_work_order"
        )

    except DatabaseFailureError as e:
        logger.error(f"[WO] Update failed for wo={wo_id}: {e.internal_detail}")
        raise

    logger.info(f"[WO] Approved wo={wo_id} (status={wo.status}→{approval_data.new_status}), user={current_user['user_id']}")

    return {
        "wo_id": wo_id,
        "previous_status": wo.status,
        "new_status": approval_data.new_status,
        "approved_by": current_user["user_id"]
    }


# ============= EJEMPLO 5: Cross-company access attempt (RLS violation) =============
# Tier 2: @rls_required
# Tier 3: RLSViolation

@router.get("/supplier-invoices/{invoice_id}")
@rls_required(
    departments=["PROCUREMENT", "FINANCE"],
    min_security_level=2,
    data_sensitivity="high"
)
async def get_supplier_invoice(
    invoice_id: int,
    current_user: dict = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    """
    Obtener invoice de supplier. RLS: solo invoices de mi company.

    Tier 2:
    - @rls_required: SESSION_CONTEXT inyectado con company_id

    Tier 3:
    - RLSViolation si invoice es de otra company
    """

    invoice_result = db.execute(text("""
        SELECT si.invoice_id, si.supplier_id, si.amount, si.company_id
        FROM dbo.supplier_invoices si
        WHERE si.invoice_id = :inv_id
    """), {"inv_id": invoice_id})

    invoice = invoice_result.fetchone()

    # ========== TIER 3D: Resource not found ==========

    if not invoice:
        raise ResourceNotFoundError("supplier_invoice", invoice_id)

    # ========== TIER 3C: RLS Violation ==========

    if invoice.company_id != current_user["company_id"]:
        raise RLSViolation(
            user_company=current_user["company_id"],
            requested_company=invoice.company_id,
            resource=f"supplier_invoice_{invoice_id}"
        )

    return {
        "invoice_id": invoice.invoice_id,
        "supplier_id": invoice.supplier_id,
        "amount": float(invoice.amount)
    }


# ============= Exception Handler (Tier 3) =============

from fastapi.responses import JSONResponse

@router.exception_handler(Exception)
async def general_exception_handler(request, exc: Exception):
    """Maneja todas las excepciones y las convierte a response JSON"""

    if isinstance(exc, PaverBDException):
        return JSONResponse(
            status_code=exc.status_code,
            content=format_exception_response(exc)
        )

    # Excepciones no esperadas: log + generic error
    logger.exception(f"Unhandled exception: {exc}")
    return JSONResponse(
        status_code=500,
        content={
            "error": {
                "code": "INTERNAL_SERVER_ERROR",
                "message": "An unexpected error occurred",
                "status": 500
            }
        }
    )


# ============= TYPE DEFINITIONS (Pydantic models) =============

from pydantic import BaseModel

class CloneRequest(BaseModel):
    target_version: str  # "v2" o "v3"

class ApprovalData(BaseModel):
    new_status: str
    notes: Optional[str] = None

# ============= PLACEHOLDER FUNCTIONS (implementar según BD real) =============

async def extract_pdf_content(filename: str):
    """TODO: Implementar extracción de PDF"""
    pass

async def ollama_analyze_drawing(pdf_content: str):
    """TODO: Implementar análisis con Ollama"""
    pass

async def get_db():
    """TODO: Implementar según tu configuración DB"""
    pass
