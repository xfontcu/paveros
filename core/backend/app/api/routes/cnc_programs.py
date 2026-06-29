"""Rutas API para Programas CNC - PaverBD v27
Sistema Concilio: control de versiones, flujo de aprobacion (Ley de la Firma de Version),
validacion de integridad y ciclo de vida de programas CNC."""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, status, Depends, Query
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# -- Schemas de request ----------------------------------------------------------

class CNCProgramCreate(BaseModel):
    """Datos para crear un nuevo programa CNC."""
    program_number: str = Field(..., min_length=1, max_length=50, description="Numero identificador del programa")
    die_id: UUID
    version_id: str = Field(..., min_length=1, max_length=20, description="Identificador de version (ej: v1.0)")
    machine_type: str = Field(..., description="Tipo de maquina: edm_wire, cnc_mill, cnc_lathe, subcontract, edm_sink, grinder, press")
    component_def_id: Optional[UUID] = None
    visi_project_ref: Optional[str] = Field(None, max_length=100, description="Referencia al proyecto VISI")
    cutting_strategy: Optional[str] = Field(None, max_length=200, description="Estrategia de mecanizado")
    estimated_cycle_minutes: Optional[float] = Field(None, ge=0, description="Tiempo estimado de ciclo en minutos")
    press_line_id: Optional[UUID] = None
    file_hash_sha256: Optional[str] = Field(None, max_length=64, description="Hash SHA-256 del archivo del programa")

class CNCProgramUpdate(BaseModel):
    """Campos actualizables de un programa CNC."""
    version_id: Optional[str] = Field(None, max_length=20)
    cutting_strategy: Optional[str] = Field(None, max_length=200)
    estimated_cycle_minutes: Optional[float] = Field(None, ge=0)
    press_line_id: Optional[UUID] = None
    visi_project_ref: Optional[str] = Field(None, max_length=100)
    file_hash_sha256: Optional[str] = Field(None, max_length=64)
    notes: Optional[str] = None

class CNCProgramApproveRequest(BaseModel):
    """Datos para aprobar un programa CNC (Ley de la Firma de Version)."""
    approval_method: str = Field(
        ...,
        description="Metodo de aprobacion: biometric, digital_signature, manual"
    )

# -- Constantes ------------------------------------------------------------------

_VALID_MACHINE_TYPES = {"press", "edm_wire", "edm_sink", "cnc_mill", "cnc_lathe", "grinder", "subcontract"}
_VALID_APPROVAL_METHODS = {"biometric", "digital_signature", "manual"}
_VALID_STATUSES = {"draft", "approved", "active", "retired"}

_PROGRAM_UPDATE_FIELDS = {
    "version_id", "cutting_strategy", "estimated_cycle_minutes",
    "press_line_id", "visi_project_ref", "file_hash_sha256", "notes",
}

# -- Helpers ---------------------------------------------------------------------

@catch_api_errors
def _get_program_or_404(db: Database, program_id: UUID, current_user: dict = None) -> dict:
    """Obtiene programa CNC activo o lanza 404 (con RLS si current_user disponible)."""
    if current_user:
        rls_sql, rls_params = rls_company_filter(current_user, "p.")
        params = [str(program_id)] + rls_params
        result = db.execute_query(
            f"SELECT p.id, p.status, p.die_id, p.machine_type, p.version_id, p.file_hash_sha256, p.company_id "
            f"FROM maintenance.cnc_programs p WHERE p.id = ? AND p.is_active = 1 AND {rls_sql}",
            params
        )
    else:
        result = db.execute_query(
            "SELECT id, status, die_id, machine_type, version_id, file_hash_sha256, company_id "
            "FROM maintenance.cnc_programs WHERE id = ? AND is_active = 1",
            [str(program_id)]
        )
    if not result:
        raise HTTPException(status_code=404, detail="Programa CNC no encontrado")
    return result[0]

# -- Endpoints: CRUD -------------------------------------------------------------

@router.get("/")
@catch_api_errors
def list_cnc_programs(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    die_id: Optional[UUID] = None,
    status_filter: Optional[str] = Query(None, alias="status"),
    machine_type: Optional[str] = None,
    press_line_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar programas CNC con filtros y paginacion (RLS por company_id)."""
    conditions = ["p.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "p.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if die_id:
        conditions.append("p.die_id = ?")
        params.append(str(die_id))
    if status_filter:
        conditions.append("p.status = ?")
        params.append(status_filter)
    if machine_type:
        conditions.append("p.machine_type = ?")
        params.append(machine_type)
    if press_line_id:
        conditions.append("p.press_line_id = ?")
        params.append(str(press_line_id))

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    count_sql = f"SELECT COUNT(*) FROM maintenance.cnc_programs p WHERE {where}"
    count_params = list(params)
    total = db.execute_scalar(count_sql, count_params) or 0

    sql = f"""
        SELECT p.id, p.program_number, p.die_id, p.version_id, p.machine_type,
               p.status, p.cutting_strategy, p.estimated_cycle_minutes,
               p.file_hash_sha256, p.press_line_id,
               p.approved_at, p.created_at, p.modified_at,
               d.die_number,
               CONCAT(s.first_name, ' ', s.last_name) AS approved_by_name
        FROM maintenance.cnc_programs p
        LEFT JOIN engineering.dies d ON d.id = p.die_id
        LEFT JOIN box00_adn.staff s ON s.id = p.approved_by
        WHERE {where}
        ORDER BY p.program_number DESC, p.version_id DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    items = db.execute_query(sql, params)

    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/{program_id}")
@catch_api_errors
def get_cnc_program(
    program_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle completo de un programa CNC."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "p.")
    sql = f"""
        SELECT p.*,
               d.die_number,
               pl.name AS press_line_name,
               dc.position_code AS component_position_code,
               CONCAT(sa.first_name, ' ', sa.last_name) AS approved_by_name,
               CONCAT(sc.first_name, ' ', sc.last_name) AS created_by_name
        FROM maintenance.cnc_programs p
        LEFT JOIN engineering.dies d ON d.id = p.die_id
        LEFT JOIN engineering.press_lines pl ON pl.id = p.press_line_id
        LEFT JOIN engineering.die_components dc ON dc.id = p.component_def_id
        LEFT JOIN box00_adn.staff sa ON sa.id = p.approved_by
        LEFT JOIN box00_adn.staff sc ON sc.id = p.created_by
        WHERE p.id = ? AND p.is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [str(program_id)])
    if not result:
        raise HTTPException(status_code=404, detail="Programa CNC no encontrado")
    return result[0]

@router.post("/", status_code=201)
@catch_api_errors
def create_cnc_program(
    data: CNCProgramCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Crear nuevo programa CNC. Requiere nivel tecnico (2+)."""
    if data.machine_type not in _VALID_MACHINE_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de maquina invalido: '{data.machine_type}'. "
                   f"Validos: {', '.join(sorted(_VALID_MACHINE_TYPES))}"
        )

    # Verificar que el troquel existe
    die = db.execute_query(
        "SELECT id, company_id FROM engineering.dies WHERE id = ? AND is_active = 1",
        [str(data.die_id)]
    )
    if not die:
        raise HTTPException(status_code=404, detail="Troquel no encontrado")

    sql = """
        DECLARE @new_row TABLE (id UNIQUEIDENTIFIER, program_number NVARCHAR(50));
        INSERT INTO maintenance.cnc_programs
            (company_id, program_number, die_id, version_id, machine_type,
             component_def_id, visi_project_ref, cutting_strategy,
             estimated_cycle_minutes, press_line_id, file_hash_sha256,
             status, created_by)
        OUTPUT INSERTED.id, INSERTED.program_number INTO @new_row
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'draft', ?);
        SELECT id, program_number FROM @new_row;
    """
    params = [
        die[0]["company_id"], data.program_number, str(data.die_id),
        data.version_id, data.machine_type,
        str(data.component_def_id) if data.component_def_id else None,
        data.visi_project_ref, data.cutting_strategy,
        data.estimated_cycle_minutes,
        str(data.press_line_id) if data.press_line_id else None,
        data.file_hash_sha256,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(status_code=500, detail="Error al crear programa CNC")

    logger.info(
        "Programa CNC %s creado (die: %s, maquina: %s) por %s",
        data.program_number, data.die_id, data.machine_type, current_user["email"]
    )
    return {"id": result[0]["id"], "program_number": result[0]["program_number"], "status": "draft"}

@router.put("/{program_id}")
@catch_api_errors
def update_cnc_program(
    program_id: UUID,
    data: CNCProgramUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar programa CNC. Solo permitido en estados draft o approved."""
    program = _get_program_or_404(db, program_id, current_user)

    if program["status"] not in ("draft", "approved"):
        raise HTTPException(
            status_code=400,
            detail=f"Solo se pueden modificar programas en estado draft o approved. Estado actual: '{program['status']}'"
        )

    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _PROGRAM_UPDATE_FIELDS:
            continue
        updates.append(f"{field} = ?")
        if isinstance(value, UUID):
            params.append(str(value))
        else:
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(program_id))

    sql = f"UPDATE maintenance.cnc_programs SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    return {"message": "Programa CNC actualizado"}

# -- Endpoints: Flujo de aprobacion (Ley de la Firma de Version) ------------------

@router.post("/{program_id}/approve")
@catch_api_errors
def approve_cnc_program(
    program_id: UUID,
    data: CNCProgramApproveRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Aprobar programa CNC (Ley de la Firma de Version).
    Requiere Token de Vida: nivel gerente (4+) para aprobacion experta."""
    program = _get_program_or_404(db, program_id, current_user)

    if program["status"] != "draft":
        raise HTTPException(
            status_code=400,
            detail=f"Solo se pueden aprobar programas en estado draft. Estado actual: '{program['status']}'"
        )

    if data.approval_method not in _VALID_APPROVAL_METHODS:
        raise HTTPException(
            status_code=400,
            detail=f"Metodo de aprobacion invalido: '{data.approval_method}'. "
                   f"Validos: {', '.join(sorted(_VALID_APPROVAL_METHODS))}"
        )

    sql = """
        UPDATE maintenance.cnc_programs
        SET status = 'approved', approved_by = ?, approved_at = SYSDATETIME(),
            approval_method = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        current_user["staff_id"], data.approval_method,
        current_user["staff_id"], str(program_id),
    ])

    logger.info(
        "Programa CNC %s aprobado (metodo: %s) por %s",
        program_id, data.approval_method, current_user["email"]
    )
    return {
        "message": "Programa CNC aprobado",
        "status": "approved",
        "approved_by": current_user["full_name"],
        "approval_method": data.approval_method,
    }

@router.post("/{program_id}/activate")
@catch_api_errors
def activate_cnc_program(
    program_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Activar programa CNC aprobado. Supersede cualquier otro programa activo
    para el mismo die_id + machine_type."""
    program = _get_program_or_404(db, program_id, current_user)

    if program["status"] != "approved":
        raise HTTPException(
            status_code=400,
            detail=f"Solo se pueden activar programas aprobados. Estado actual: '{program['status']}'"
        )

    # Retirar cualquier programa activo existente para misma combinacion die_id + machine_type
    supersede_sql = """
        UPDATE maintenance.cnc_programs
        SET status = 'retired', modified_at = SYSDATETIME(), modified_by = ?
        WHERE die_id = ? AND machine_type = ? AND status = 'active' AND is_active = 1 AND id != ?
    """
    db.execute_non_query(supersede_sql, [
        current_user["staff_id"],
        str(program["die_id"]), program["machine_type"], str(program_id),
    ])

    # Activar el programa
    activate_sql = """
        UPDATE maintenance.cnc_programs
        SET status = 'active', activated_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(activate_sql, [current_user["staff_id"], str(program_id)])

    logger.info(
        "Programa CNC %s activado (die: %s, maquina: %s) por %s",
        program_id, program["die_id"], program["machine_type"], current_user["email"]
    )
    return {"message": "Programa CNC activado", "status": "active"}

@router.post("/{program_id}/retire")
@catch_api_errors
def retire_cnc_program(
    program_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Retirar programa CNC. Requiere nivel supervisor (3+)."""
    program = _get_program_or_404(db, program_id, current_user)

    if program["status"] == "retired":
        raise HTTPException(status_code=400, detail="El programa ya esta retirado")

    sql = """
        UPDATE maintenance.cnc_programs
        SET status = 'retired', modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(program_id)])

    logger.info("Programa CNC %s retirado por %s", program_id, current_user["email"])
    return {"message": "Programa CNC retirado", "status": "retired"}

# -- Endpoints: Validacion de integridad ------------------------------------------

@router.get("/{program_id}/validate")
@catch_api_errors
def validate_cnc_program(
    program_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Validar integridad de un programa CNC.
    Comprueba: estado aprobado/activo, version_id presente, hash de archivo."""
    program = _get_program_or_404(db, program_id, current_user)

    warnings = []
    errors = []
    is_valid = True

    # Check 1: estado debe ser approved o active
    if program["status"] not in ("approved", "active"):
        errors.append(f"Estado invalido para produccion: '{program['status']}'. Debe ser 'approved' o 'active'.")
        is_valid = False

    # Check 2: version_id debe estar presente
    if not program.get("version_id"):
        errors.append("Falta version_id. El programa no tiene version asignada.")
        is_valid = False

    # Check 3: file_hash_sha256 debe estar presente
    if not program.get("file_hash_sha256"):
        warnings.append("Falta file_hash_sha256. No se puede verificar la integridad del archivo.")

    # Check 4: verificar que el troquel asociado sigue activo
    die_check = db.execute_query(
        "SELECT id, status FROM engineering.dies WHERE id = ? AND is_active = 1",
        [str(program["die_id"])]
    )
    if not die_check:
        errors.append("El troquel asociado no existe o esta desactivado.")
        is_valid = False
    elif die_check[0].get("status") == "scrapped":
        warnings.append("El troquel asociado esta en estado 'scrapped'.")

    return {
        "program_id": str(program_id),
        "is_valid": is_valid,
        "status": program["status"],
        "version_id": program.get("version_id"),
        "has_file_hash": bool(program.get("file_hash_sha256")),
        "errors": errors,
        "warnings": warnings,
    }
