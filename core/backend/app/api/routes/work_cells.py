"""Rutas API para Celulas de Trabajo - PaverBD v27
Gestion de celulas multi-maquina con control de saturacion de operarios
y reparto de costes entre lineas de prensa."""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, status
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.error_handler_fixed import catch_api_errors
from app.api.dependencies import (
    get_current_user, require_security_level, require_permission, rls_company_filter,
)

logger = logging.getLogger(__name__)

router = APIRouter()

# -- Schemas ----------------------------------------------------------------

class WorkCellCreate(BaseModel):
    """Datos para crear una celula de trabajo."""
    cell_code: str = Field(..., min_length=1, max_length=20, description="Codigo unico de la celula")
    cell_name: str = Field(..., min_length=1, max_length=100)
    cell_type: Optional[str] = Field(None, max_length=50, description="Tipo: stamping, assembly, mixed, etc.")
    max_operators: Optional[int] = Field(None, ge=1, le=50)

class WorkCellUpdate(BaseModel):
    """Datos para actualizar una celula de trabajo."""
    cell_name: Optional[str] = Field(None, min_length=1, max_length=100)
    cell_type: Optional[str] = Field(None, max_length=50)
    max_operators: Optional[int] = Field(None, ge=1, le=50)

class OperatorAssignment(BaseModel):
    """Datos para asignar un operario a una linea de prensa dentro de la celula."""
    press_line_id: UUID
    operator_id: UUID
    of_id: Optional[UUID] = Field(None, description="Orden de fabricacion asociada")
    saturation_ratio: float = Field(
        1.0, ge=0.0, le=1.0,
        description="Ratio de saturacion del operario en esta asignacion (0.0 a 1.0)"
    )
    cost_split_ratio: float = Field(
        1.0, ge=0.0, le=1.0,
        description="Ratio de reparto de coste del operario a esta linea (0.0 a 1.0)"
    )

# Campos permitidos para UPDATE (evitar inyeccion SQL)
_CELL_UPDATE_FIELDS = {"cell_name", "cell_type", "max_operators"}

# -- Endpoints --------------------------------------------------------------

@router.get("/")
@catch_api_errors
def list_work_cells(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    cell_type: Optional[str] = None,
    search: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar celulas de trabajo con conteo de lineas y operarios activos (RLS por company_id)."""
    conditions = ["wc.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ca.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    # RLS

    if cell_type:
        conditions.append("wc.cell_type = ?")
        params.append(cell_type)
    if search:
        conditions.append("(wc.cell_code LIKE ? OR wc.cell_name LIKE ?)")
        params.extend([f"%{search}%", f"%{search}%"])

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT wc.id, wc.cell_code, wc.cell_name, wc.cell_type,
               wc.max_operators, wc.created_at,
               (SELECT COUNT(DISTINCT ca.press_line_id)
                FROM maintenance.cell_assignments ca
                WHERE ca.cell_id = wc.id AND ca.released_at IS NULL
               ) AS active_press_lines,
               (SELECT COUNT(DISTINCT ca.operator_id)
                FROM maintenance.cell_assignments ca
                WHERE ca.cell_id = wc.id AND ca.released_at IS NULL
               ) AS active_operators
        FROM maintenance.work_cells wc
        WHERE {where}
        ORDER BY wc.cell_code
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.get("/operator/{operator_id}/workload")
@catch_api_errors
def get_operator_workload(
    operator_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ca.")
    f"""Carga de trabajo de un operario en todas las celulas.

    Muestra todas las asignaciones activas, saturacion total y reparto de costes.
    Marca sobrecarga si la saturacion total supera 1.0 (100%).
    """
    operator_id_str = str(operator_id)

    # Verificar que el operario existe
    operator = db.execute_query(
        "SELECT id, CONCAT(first_name, ' ', last_name) AS full_name FROM box00_adn.staff WHERE id = ?",
        [operator_id_str]
    )
    if not operator:
        raise HTTPException(status_code=404, detail="Operario no encontrado")

    # Obtener todas las asignaciones activas
    assignments = db.execute_query(f"""
        SELECT ca.id AS assignment_id, ca.cell_id, ca.press_line_id, ca.of_id,
               ca.saturation_ratio, ca.cost_split_ratio, ca.assigned_at,
               wc.cell_code, wc.cell_name,
               pl.name AS press_line_name
        FROM maintenance.cell_assignments ca
        JOIN maintenance.work_cells wc ON wc.id = ca.cell_id
        JOIN engineering.press_lines pl ON pl.id = ca.press_line_id
        WHERE ca.operator_id = ? AND ca.released_at IS NULL
        AND {rls_sql}
        ORDER BY wc.cell_code, pl.name
    """, [operator_id_str] + rls_params)

    total_saturation = sum(a.get("saturation_ratio", 0) or 0 for a in assignments)
    total_cost_split = sum(a.get("cost_split_ratio", 0) or 0 for a in assignments)
    is_overloaded = total_saturation > 1.0

    if is_overloaded:
        logger.warning(
            "Operario %s sobrecargado: saturacion total %.2f (>1.0)",
            operator_id_str, total_saturation,
        )

    return {
        "operator_id": operator_id_str,
        "operator_name": operator[0]["full_name"],
        "assignments": assignments,
        "total_saturation": round(total_saturation, 4),
        "total_cost_split": round(total_cost_split, 4),
        "is_overloaded": is_overloaded,
        "active_assignments_count": len(assignments),
    }

@router.get("/{cell_id}")
@catch_api_errors
def get_work_cell(
    cell_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "wc.")
    f"""Detalle de una celula de trabajo: lineas, operarios, OFs y saturacion."""
    cell_id_str = str(cell_id)

    # Datos de la celula
    cell = db.execute_query(f"""
        SELECT wc.id, wc.cell_code, wc.cell_name, wc.cell_type,
               wc.max_operators, wc.created_at
        FROM maintenance.work_cells wc
        WHERE wc.id = ? AND wc.is_active = 1
        AND {rls_sql}
    """, [cell_id_str] + rls_params)
    if not cell:
        raise HTTPException(status_code=404, detail="Celula de trabajo no encontrada")

    # Asignaciones activas (operarios en lineas)
    assignments = db.execute_query(f"""
        SELECT ca.id AS assignment_id, ca.press_line_id, ca.operator_id, ca.of_id,
               ca.saturation_ratio, ca.cost_split_ratio, ca.assigned_at,
               pl.name AS press_line_name,
               CONCAT(s.first_name, ' ', s.last_name) AS operator_name
        FROM maintenance.cell_assignments ca
        JOIN engineering.press_lines pl ON pl.id = ca.press_line_id
        JOIN box00_adn.staff s ON s.id = ca.operator_id
        WHERE ca.cell_id = ? AND ca.released_at IS NULL
        AND {rls_sql}
        ORDER BY pl.name, s.last_name
    """, [cell_id_str] + rls_params)

    # Calcular saturacion por operario dentro de esta celula
    operator_saturation = {}
    for a in assignments:
        op_id = a["operator_id"]
        if op_id not in operator_saturation:
            operator_saturation[op_id] = {
                "operator_id": op_id,
                "operator_name": a["operator_name"],
                "total_saturation_in_cell": 0.0,
                "machines": [],
            }
        operator_saturation[op_id]["total_saturation_in_cell"] += a.get("saturation_ratio", 0) or 0
        operator_saturation[op_id]["machines"].append({
            "press_line_id": a["press_line_id"],
            "press_line_name": a["press_line_name"],
            "saturation_ratio": a["saturation_ratio"],
        })

    result = cell[0]
    result["assignments"] = assignments
    result["operator_saturation"] = list(operator_saturation.values())
    return result

@router.post("/", status_code=201)
@catch_api_errors
def create_work_cell(
    data: WorkCellCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear una nueva celula de trabajo.

    Requiere nivel de seguridad 3 (supervisor).
    """
    # Verificar unicidad del codigo
    existing = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.work_cells WHERE cell_code = ? AND is_active = 1",
        [data.cell_code]
    )
    if existing and existing > 0:
        raise HTTPException(
            status_code=409,
            detail=f"Ya existe una celula con codigo '{data.cell_code}'"
        )

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.work_cells
            (company_id, cell_code, cell_name, cell_type, max_operators, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        current_user["company_id"],
        data.cell_code,
        data.cell_name,
        data.cell_type,
        data.max_operators,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Celula de trabajo creada: %s (%s) por %s",
        data.cell_code, data.cell_name, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "cell_code": data.cell_code, "message": "Celula creada"}

@router.put("/{cell_id}")
@catch_api_errors
def update_work_cell(
    cell_id: UUID,
    data: WorkCellUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar una celula de trabajo existente."""
    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _CELL_UPDATE_FIELDS:
            continue
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(cell_id))

    sql = f"UPDATE maintenance.work_cells SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    rows = db.execute_non_query(sql, params)
    if rows == 0:
        raise HTTPException(status_code=404, detail="Celula no encontrada")

    return {"message": "Celula actualizada"}

@router.post("/{cell_id}/assign", status_code=201)
@catch_api_errors
def assign_operator(
    cell_id: UUID,
    data: OperatorAssignment,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Asignar operario a una linea de prensa dentro de la celula.

    Valida que la saturacion total del operario en todas las celulas no supere 1.0.
    Requiere nivel de seguridad 2 (tecnico).
    """
    cell_id_str = str(cell_id)
    operator_id_str = str(data.operator_id)
    press_line_id_str = str(data.press_line_id)

    # Verificar que la celula existe
    cell = db.execute_query(
        "SELECT id, max_operators FROM maintenance.work_cells WHERE id = ? AND is_active = 1",
        [cell_id_str]
    )
    if not cell:
        raise HTTPException(status_code=404, detail="Celula de trabajo no encontrada")

    # Verificar que la linea de prensa existe
    pl = db.execute_query(
        "SELECT id FROM engineering.press_lines WHERE id = ?",
        [press_line_id_str]
    )
    if not pl:
        raise HTTPException(status_code=404, detail="Linea de prensa no encontrada")

    # Verificar que el operario existe
    operator = db.execute_query(
        "SELECT id FROM box00_adn.staff WHERE id = ?",
        [operator_id_str]
    )
    if not operator:
        raise HTTPException(status_code=404, detail="Operario no encontrado")

    # Verificar max_operators de la celula
    max_ops = cell[0].get("max_operators")
    if max_ops:
        current_ops = db.execute_scalar("""
            SELECT COUNT(DISTINCT operator_id)
            FROM maintenance.cell_assignments
            WHERE cell_id = ? AND released_at IS NULL
        """, [cell_id_str])
        if current_ops and current_ops >= max_ops:
            # Verificar si este operario ya esta en la celula (puede tener otra linea)
            already_in_cell = db.execute_scalar("""
                SELECT COUNT(*)
                FROM maintenance.cell_assignments
                WHERE cell_id = ? AND operator_id = ? AND released_at IS NULL
            """, [cell_id_str, operator_id_str])
            if not already_in_cell or already_in_cell == 0:
                raise HTTPException(
                    status_code=400,
                    detail=f"La celula ha alcanzado el maximo de operarios ({max_ops})"
                )

    # Validar saturacion total del operario (no puede superar 1.0)
    current_saturation = db.execute_scalar("""
        SELECT ISNULL(SUM(saturation_ratio), 0)
        FROM maintenance.cell_assignments
        WHERE operator_id = ? AND released_at IS NULL
    """, [operator_id_str])
    current_saturation = float(current_saturation or 0)

    if current_saturation + data.saturation_ratio > 1.0:
        raise HTTPException(
            status_code=400,
            detail=f"Saturacion excedida: el operario tiene {current_saturation:.2f} asignado, "
                   f"no se puede agregar {data.saturation_ratio:.2f} "
                   f"(total seria {current_saturation + data.saturation_ratio:.2f} > 1.0)"
        )

    # Crear asignacion
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.cell_assignments
            (cell_id, press_line_id, operator_id, of_id,
             saturation_ratio, cost_split_ratio, assigned_at, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, SYSDATETIME(), ?)
                SELECT id FROM @tmp;
    """
    params = [
        cell_id_str,
        press_line_id_str,
        operator_id_str,
        str(data.of_id) if data.of_id else None,
        data.saturation_ratio,
        data.cost_split_ratio,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)

    new_total = current_saturation + data.saturation_ratio
    logger.info(
        "Operario %s asignado a celula %s / linea %s (saturacion: %.2f, total: %.2f)",
        operator_id_str, cell_id_str, press_line_id_str,
        data.saturation_ratio, new_total,
    )

    return {
        "id": result[0]["id"],
        "message": "Operario asignado",
        "operator_total_saturation": round(new_total, 4),
    }

@router.post("/{cell_id}/release/{assignment_id}")
@catch_api_errors
def release_operator(
    cell_id: UUID,
    assignment_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Liberar operario de una asignacion en la celula.

    Registra released_at = now para finalizar la asignacion.
    """
    sql = """
        UPDATE maintenance.cell_assignments
        SET released_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND cell_id = ? AND released_at IS NULL
    """
    rows = db.execute_non_query(sql, [
        current_user["staff_id"],
        str(assignment_id),
        str(cell_id),
    ])
    if rows == 0:
        raise HTTPException(
            status_code=404,
            detail="Asignacion no encontrada o ya liberada"
        )

    logger.info("Asignacion %s liberada de celula %s", assignment_id, cell_id)
    return {"message": "Operario liberado de la asignacion"}

@router.get("/{cell_id}/saturation")
@catch_api_errors
def get_cell_saturation(
    cell_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ca.")
    f"""Reporte de saturacion de una celula de trabajo.

    Por cada operario: lista de maquinas, saturacion por maquina, saturacion total.
    Marca si algun operario supera el 100% de saturacion.
    """
    cell_id_str = str(cell_id)

    # Verificar que la celula existe
    cell = db.execute_query(
        "SELECT id, cell_code, cell_name FROM maintenance.work_cells WHERE id = ? AND is_active = 1",
        [cell_id_str]
    )
    if not cell:
        raise HTTPException(status_code=404, detail="Celula de trabajo no encontrada")

    # Obtener asignaciones activas agrupadas por operario
    assignments = db.execute_query(f"""
        SELECT ca.operator_id, ca.press_line_id, ca.saturation_ratio,
               ca.cost_split_ratio, ca.of_id,
               CONCAT(s.first_name, ' ', s.last_name) AS operator_name,
               s.employee_code,
               pl.name AS press_line_name
        FROM maintenance.cell_assignments ca
        JOIN box00_adn.staff s ON s.id = ca.operator_id
        JOIN engineering.press_lines pl ON pl.id = ca.press_line_id
        WHERE ca.cell_id = ? AND ca.released_at IS NULL
        AND {rls_sql}
        ORDER BY s.last_name, pl.name
    """, [cell_id_str] + rls_params)

    # Agrupar por operario
    operators = {}
    any_overloaded = False
    for a in assignments:
        op_id = a["operator_id"]
        if op_id not in operators:
            operators[op_id] = {
                "operator_id": op_id,
                "operator_name": a["operator_name"],
                "employee_code": a.get("employee_code"),
                "machines": [],
                "total_saturation": 0.0,
                "total_cost_split": 0.0,
                "is_overloaded": False,
            }
        sat = a.get("saturation_ratio", 0) or 0
        cost = a.get("cost_split_ratio", 0) or 0
        operators[op_id]["machines"].append({
            "press_line_id": a["press_line_id"],
            "press_line_name": a["press_line_name"],
            "saturation_ratio": sat,
            "cost_split_ratio": cost,
            "of_id": a.get("of_id"),
        })
        operators[op_id]["total_saturation"] += sat
        operators[op_id]["total_cost_split"] += cost

    # Marcar operarios sobrecargados (incluyendo asignaciones en OTRAS celulas)
    for op_id, op_data in operators.items():
        # Consultar saturacion total global del operario
        global_sat = db.execute_scalar(f"""
            SELECT ISNULL(SUM(saturation_ratio), 0)
            FROM maintenance.cell_assignments
            WHERE operator_id = ? AND released_at IS NULL
            AND {rls_sql}
        """, [op_id] + rls_params)
        global_sat = float(global_sat or 0)
        op_data["global_saturation"] = round(global_sat, 4)
        op_data["total_saturation"] = round(op_data["total_saturation"], 4)
        op_data["total_cost_split"] = round(op_data["total_cost_split"], 4)

        if global_sat > 1.0:
            op_data["is_overloaded"] = True
            any_overloaded = True

    operator_list = list(operators.values())

    return {
        "cell": cell[0],
        "operators": operator_list,
        "total_operators": len(operator_list),
        "any_overloaded": any_overloaded,
    }
