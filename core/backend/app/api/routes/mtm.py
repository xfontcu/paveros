"""Rutas API para Tiempos Estándar MTM — PaverBD v27
Gestión de tiempos de referencia por tipo de fase y nivel de complejidad.
Migración 23: master.mtm_standard_times."""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

COMPLEXITY_LEVELS = frozenset({'simple', 'medium', 'complex'})


# ── Pydantic models ──────────────────────────────────────────────

class MTMCreate(BaseModel):
    phase_type_id: UUID
    complexity_level: str = Field('medium', description="simple | medium | complex")
    standard_minutes: float = Field(..., gt=0)
    tolerance_pct: float = Field(15.0, ge=0, le=100)
    material_category: Optional[str] = None
    notes: Optional[str] = None


class MTMUpdate(BaseModel):
    standard_minutes: Optional[float] = Field(None, gt=0)
    tolerance_pct: Optional[float] = Field(None, ge=0, le=100)
    material_category: Optional[str] = None
    notes: Optional[str] = None


# ── Endpoints ──────────────────────────────────────────────────────


@router.get("/mtm-standards")
@catch_api_errors
def list_mtm_standards(
    phase_type_id: Optional[UUID] = Query(None, description="Filtrar por tipo de fase"),
    complexity: Optional[str] = Query(None, description="simple | medium | complex"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar tiempos estándar MTM con filtros opcionales."""
    rls_sql, rls_params = rls_company_filter(current_user, "m.")
    sql = f"""
        SELECT m.id, m.phase_type_id, pt.code AS phase_code, pt.name AS phase_name,
               m.complexity_level, m.standard_minutes, m.tolerance_pct,
               m.material_category, m.notes, m.created_at
        FROM master.mtm_standard_times m
        INNER JOIN master.manufacturing_phase_types pt ON pt.id = m.phase_type_id
        WHERE m.is_active = 1 AND {rls_sql}
    """
    params = list(rls_params)

    if phase_type_id:
        sql += " AND m.phase_type_id = ?"
        params.append(str(phase_type_id))
    if complexity:
        if complexity not in COMPLEXITY_LEVELS:
            raise HTTPException(422, f"complexity debe ser: {', '.join(sorted(COMPLEXITY_LEVELS))}")
        sql += " AND m.complexity_level = ?"
        params.append(complexity)

    sql += " ORDER BY pt.default_sequence, m.complexity_level"
    return db.execute_query(sql, params)


@router.post("/mtm-standards", status_code=201)
@catch_api_errors
def create_mtm_standard(
    data: MTMCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear un nuevo tiempo estándar MTM."""
    if data.complexity_level not in COMPLEXITY_LEVELS:
        raise HTTPException(422, f"complexity_level debe ser: {', '.join(sorted(COMPLEXITY_LEVELS))}")

    # Verificar que el phase_type existe
    pt = db.execute_query(
        "SELECT id FROM master.manufacturing_phase_types WHERE id = ? AND is_active = 1",
        [str(data.phase_type_id)]
    )
    if not pt:
        raise HTTPException(404, "Tipo de fase no encontrado")

    # Verificar duplicado
    existing = db.execute_query(
        """SELECT id FROM master.mtm_standard_times
           WHERE phase_type_id = ? AND complexity_level = ?
             AND (material_category = ? OR (material_category IS NULL AND ? IS NULL))
             AND is_active = 1""",
        [str(data.phase_type_id), data.complexity_level,
         data.material_category, data.material_category]
    )
    if existing:
        raise HTTPException(409, "Ya existe un estándar MTM para esta combinación de fase + complejidad + material")

    new_id = db.execute_insert_returning_id(
        """INSERT INTO master.mtm_standard_times
           (phase_type_id, complexity_level, standard_minutes, tolerance_pct,
            material_category, notes, company_id, created_by)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
        [str(data.phase_type_id), data.complexity_level, data.standard_minutes,
         data.tolerance_pct, data.material_category, data.notes,
         current_user["company_id"], current_user["staff_id"]]
    )
    logger.info("MTM standard created: %s (phase=%s, complexity=%s)",
                new_id, data.phase_type_id, data.complexity_level)
    return {"id": new_id, "message": "Estándar MTM creado"}


@router.put("/mtm-standards/{mtm_id}")
@catch_api_errors
def update_mtm_standard(
    mtm_id: UUID,
    data: MTMUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualizar un tiempo estándar MTM."""
    fields = []
    params = []
    if data.standard_minutes is not None:
        fields.append("standard_minutes = ?")
        params.append(data.standard_minutes)
    if data.tolerance_pct is not None:
        fields.append("tolerance_pct = ?")
        params.append(data.tolerance_pct)
    if data.material_category is not None:
        fields.append("material_category = ?")
        params.append(data.material_category if data.material_category else None)
    if data.notes is not None:
        fields.append("notes = ?")
        params.append(data.notes if data.notes else None)

    if not fields:
        raise HTTPException(422, "No hay campos para actualizar")

    fields.append("modified_at = SYSDATETIME()")
    fields.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(mtm_id))

    affected = db.execute_non_query(
        f"UPDATE master.mtm_standard_times SET {', '.join(fields)} WHERE id = ? AND is_active = 1",
        params
    )
    if affected == 0:
        raise HTTPException(404, "Estándar MTM no encontrado")

    return {"message": "Estándar MTM actualizado"}


@router.delete("/mtm-standards/{mtm_id}")
@catch_api_errors
def delete_mtm_standard(
    mtm_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Soft-delete un estándar MTM."""
    affected = db.execute_non_query(
        """UPDATE master.mtm_standard_times
           SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ? AND is_active = 1""",
        [current_user["staff_id"], str(mtm_id)]
    )
    if affected == 0:
        raise HTTPException(404, "Estándar MTM no encontrado")
    return {"message": "Estándar MTM eliminado"}


@router.get("/mtm-standards/compare/{phase_id}")
@catch_api_errors
def compare_mtm(
    phase_id: UUID,
    complexity: str = Query('medium', description="simple | medium | complex"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Comparar tiempo real de una fase vs su estándar MTM.
    Devuelve: actual_minutes, standard_minutes, tolerance_pct, deviation_pct, status (ok/warning/overrun/underrun)."""
    if complexity not in COMPLEXITY_LEVELS:
        raise HTTPException(422, f"complexity debe ser: {', '.join(sorted(COMPLEXITY_LEVELS))}")

    row = db.execute_query(
        """SELECT ocp.actual_minutes, ocp.status AS phase_status,
                  ocp.phase_type_id, pt.code AS phase_code, pt.name AS phase_name,
                  mtm.standard_minutes, mtm.tolerance_pct
           FROM maintenance.of_component_phases ocp
           INNER JOIN master.manufacturing_phase_types pt ON pt.id = ocp.phase_type_id
           LEFT JOIN master.mtm_standard_times mtm
               ON mtm.phase_type_id = ocp.phase_type_id
               AND mtm.complexity_level = ?
               AND mtm.material_category IS NULL
               AND mtm.is_active = 1
           WHERE ocp.id = ? AND ocp.is_active = 1""",
        [complexity, str(phase_id)]
    )
    if not row:
        raise HTTPException(404, "Fase no encontrada")

    phase = row[0]
    actual = phase.get("actual_minutes")
    standard = phase.get("standard_minutes")
    tolerance = phase.get("tolerance_pct")

    result = {
        "phase_id": str(phase_id),
        "phase_code": phase["phase_code"],
        "phase_name": phase["phase_name"],
        "phase_status": phase["phase_status"],
        "actual_minutes": actual,
        "standard_minutes": standard,
        "tolerance_pct": tolerance,
        "deviation_pct": None,
        "deviation_minutes": None,
        "status": "no_data",
    }

    if standard and actual:
        deviation_pct = ((actual - standard) / standard) * 100
        result["deviation_pct"] = round(deviation_pct, 2)
        result["deviation_minutes"] = round(actual - standard, 2)

        if abs(deviation_pct) <= tolerance:
            result["status"] = "ok"
        elif deviation_pct > tolerance:
            result["status"] = "overrun"
        else:
            result["status"] = "underrun"
    elif standard and not actual:
        result["status"] = "pending"
    elif not standard:
        result["status"] = "no_standard"

    return result
