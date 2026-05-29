"""
RRHH Assignments Router - PaverBD
Asignaciones cross-company de personal (box00_adn.staff_assignments).
Separado de rrhh.py para mantener modularidad.
"""
import logging
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from pydantic import BaseModel
from typing import Any, Optional
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for

logger = logging.getLogger(__name__)
router = APIRouter()


@catch_api_errors
def _require_rrhh(current_user: dict = Depends(get_current_user)):
    """Solo nivel 4+ puede acceder a RRHH."""
    if current_user.get("security_level", 0) < 4:
        raise HTTPException(403, "Acceso restringido a nivel 4+")
    return current_user


# ======================================================================
# STAFF ASSIGNMENTS - CROSS-COMPANY
# ======================================================================

VALID_ASSIGN_TYPES = ("permanent", "temporary_pgo", "training", "emergency")


class StaffAssignmentCreate(BaseModel):
    staff_id: str
    home_company_id: Optional[Any] = None
    working_company_id: Optional[Any] = None
    start_date: str
    end_date: Optional[str] = None
    assignment_type: str = "temporary_pgo"
    approved_by: Optional[str] = None
    notes: Optional[str] = None


@router.get("/staff-assignments")
@catch_api_errors
def list_staff_assignments(
    active_only: bool = Query(True),
    company_id: Optional[int] = Query(None),
    staff_id: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Lista asignaciones cross-company. L5 ve todas; L4 solo su empresa."""
    rls_sql, rls_params = rls_company_filter(user, "sa.")

    if rls_sql != "1=1":
        # L4: solo ve asignaciones donde su empresa esta involucrada
        base_filter = """
            AND (sa.home_company_id = ? OR sa.working_company_id = ?)
        """
        params = [user.get("company_id"), user.get("company_id")]
    else:
        base_filter = ""
        params = []

    if active_only:
        base_filter += " AND (sa.end_date IS NULL OR sa.end_date >= CAST(SYSDATETIME() AS DATE))"

    if company_id:
        base_filter += " AND (sa.home_company_id=? OR sa.working_company_id=?)"
        params += [company_id, company_id]

    if staff_id:
        base_filter += " AND sa.staff_id = ?"
        params.append(staff_id)

    rows = db.execute_query(f"""
        SELECT sa.id, sa.staff_id,
               s.first_name+' '+s.last_name AS staff_name,
               s.employee_code,
               sa.home_company_id, hc.name AS home_company_name,
               sa.working_company_id, wc.name AS working_company_name,
               sa.assignment_type, sa.start_date, sa.end_date,
               DATEDIFF(DAY, sa.start_date,
                        ISNULL(sa.end_date, CAST(SYSDATETIME() AS DATE))) AS days_assigned,
               sa.notes, sa.is_active, sa.created_at
        FROM box00_adn.staff_assignments sa
        INNER JOIN box00_adn.staff s ON s.id=sa.staff_id
        INNER JOIN box00_adn.companies hc ON hc.company_id=sa.home_company_id
        INNER JOIN box00_adn.companies wc ON wc.company_id=sa.working_company_id
        WHERE sa.is_active=1 {base_filter}
        ORDER BY sa.start_date DESC
    """, params if params else None)
    return rows


@router.get("/staff-assignments/{assignment_id}")
@catch_api_errors
def get_staff_assignment(
    assignment_id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Detalle de asignacion cross-company con ETag para optimistic locking."""
    result = db.execute_query(
        "SELECT * FROM box00_adn.staff_assignments WHERE id = ? AND is_active = 1",
        [str(assignment_id)],
    )
    if not result:
        raise HTTPException(404, "Asignacion no encontrada")
    return set_etag_from_row(response, result[0], lock_column="row_version")


@router.post("/staff-assignments", status_code=201)
@catch_api_errors
def create_staff_assignment(
    data: StaffAssignmentCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Crea una asignacion cross-company para un operario."""
    if data.assignment_type not in VALID_ASSIGN_TYPES:
        raise HTTPException(422, f"assignment_type invalido: {', '.join(VALID_ASSIGN_TYPES)}")
    if data.home_company_id == data.working_company_id:
        raise HTTPException(422, "home_company_id y working_company_id deben ser distintas")

    # Verificar que no hay asignacion activa (end_date IS NULL)
    active = db.execute_query("""
        SELECT id FROM box00_adn.staff_assignments
        WHERE staff_id=? AND end_date IS NULL AND is_active=1
    """, [data.staff_id])
    if active:
        raise HTTPException(409,
            "El operario ya tiene una asignacion activa sin fecha fin. "
            "Cierrala primero con PUT /rrhh/staff-assignments/{id}/end")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO box00_adn.staff_assignments
            (staff_id, home_company_id, working_company_id,
             start_date, end_date, assignment_type, approved_by, notes,
             company_id, created_by, is_active)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, 10, ?, 1)
                SELECT id FROM @tmp;
    """, [data.staff_id, data.home_company_id, data.working_company_id,
          data.start_date, data.end_date, data.assignment_type,
          data.approved_by, data.notes, user.get("staff_id")])

    logger.info("Staff assignment creada: staff=%s home=%s working=%s type=%s",
                data.staff_id, data.home_company_id, data.working_company_id, data.assignment_type)
    return {"created": True, "id": str(result[0]["id"])}


@router.put("/staff-assignments/{assignment_id}/end", status_code=200)
@catch_api_errors
def end_staff_assignment(
    assignment_id: UUID,
    request: Request,
    end_date: Optional[str] = Query(None, description="ISO date YYYY-MM-DD. Default: hoy"),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Finaliza una asignacion cross-company estableciendo end_date."""
    validate_if_match_for(request, db, "box00_adn.staff_assignments", str(assignment_id))
    affected = db.execute_non_query("""
        UPDATE box00_adn.staff_assignments
        SET end_date = ISNULL(?, CAST(SYSDATETIME() AS DATE)),
            modified_at = SYSDATETIME()
        WHERE id=? AND is_active=1 AND end_date IS NULL
    """, [end_date, str(assignment_id)])
    if not affected:
        raise HTTPException(404, "Asignacion no encontrada o ya tiene fecha fin")
    logger.info("Staff assignment %s finalizada por %s", assignment_id, user.get("email"))
    return {"ended": True, "id": str(assignment_id)}


@router.put("/staff-assignments/{assignment_id}/deactivate")
@catch_api_errors
def deactivate_staff_assignment(
    assignment_id: UUID,
    request: Request,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Cerrar (desactivar) una asignacion cross-company."""
    validate_if_match_for(request, db, "box00_adn.staff_assignments", str(assignment_id))
    existing = db.execute_query(
        "SELECT is_active FROM box00_adn.staff_assignments WHERE id = ?",
        [str(assignment_id)],
    )
    if not existing:
        raise HTTPException(404, "Asignacion no encontrada")
    if not existing[0]["is_active"]:
        raise HTTPException(400, "La asignacion ya esta desactivada")
    db.execute_non_query(
        "UPDATE box00_adn.staff_assignments SET is_active=0, end_date=CAST(GETUTCDATE() AS DATE) WHERE id=?",
        [str(assignment_id)],
    )
    logger.info("Asignacion %s desactivada por %s", assignment_id, user.get("staff_id"))
    return {"deactivated": True}
