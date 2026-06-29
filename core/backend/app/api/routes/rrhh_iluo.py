"""
RRHH ILUO Router - PaverBD
ILUO Matrix, Machine ILUO Requirements, ILUO Qualifications, IFC.
Separado de rrhh.py para mantener modularidad.
"""
import logging
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from typing import Optional
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


@catch_api_errors
def _require_rrhh(current_user: dict = Depends(get_current_user)):
    """Solo nivel 4+ puede acceder a RRHH."""
    if current_user.get("security_level", 0) < 4:
        raise HTTPException(403, "Acceso restringido a nivel 4+")
    return current_user


# ======================================================================
# ILUO MATRIX
# ======================================================================

@router.get("/iluo/{staff_id}")
@catch_api_errors
def get_staff_iluo(staff_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Matriz ILUO completa de un empleado."""
    # Verify staff exists before querying ILUO matrix
    staff_exists = db.execute_query(
        "SELECT id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [staff_id]
    )
    if not staff_exists:
        raise HTTPException(status_code=404, detail="Empleado no encontrado")
    rls_sql, rls_params = rls_company_filter(user, "s.")
    return db.execute_query(f"""
        SELECT im.id, im.staff_id, im.iluo_level, im.certified_date, im.notes,
               sc.code as skill_code, sc.name as skill_name, sc.category,
               CONCAT(s.first_name, ' ', s.last_name) as staff_name
        FROM rrhh.iluo_matrix im
        JOIN rrhh.skill_categories sc ON sc.id = im.skill_id
        JOIN box00_adn.staff s ON s.id = im.staff_id
        WHERE im.staff_id = ? AND im.is_active = 1 AND {rls_sql}
        ORDER BY sc.category, sc.code
    """, [staff_id] + rls_params)


class ILUOUpdate(BaseModel):
    iluo_level: str  # I, L, U, O
    notes: Optional[str] = None


@router.put("/iluo/{entry_id}")
@catch_api_errors
def update_iluo(entry_id: str, data: ILUOUpdate, db: Database = Depends(get_db),
                user: dict = Depends(_require_rrhh)):
    """Actualizar nivel ILUO de un empleado."""
    if data.iluo_level not in ("I", "L", "U", "O"):
        raise HTTPException(400, "Nivel ILUO invalido. Debe ser I, L, U u O")
    existing = db.execute_query(
        "SELECT id FROM rrhh.iluo_matrix WHERE id = ? AND is_active = 1",
        [entry_id]
    )
    if not existing:
        raise HTTPException(404, "Registro ILUO no encontrado")
    db.execute_non_query(
        "UPDATE rrhh.iluo_matrix SET iluo_level=?, notes=?, certified_date=CAST(SYSDATETIME() AS DATE), "
        "modified_at=SYSDATETIME(), modified_by=? WHERE id=?",
        [data.iluo_level, data.notes, user["staff_id"], entry_id]
    )
    return {"message": "Nivel ILUO actualizado"}


@router.get("/skill-categories")
@catch_api_errors
def list_skill_categories(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Catalogo de categorias de habilidades."""
    return db.execute_query(
        "SELECT id, code, name, category, description FROM rrhh.skill_categories WHERE is_active=1 ORDER BY category, code"
    )


# ======================================================================
# MACHINE ILUO REQUIREMENTS
# ======================================================================

_VALID_ILUO_LEVELS = {"I", "L", "U", "O"}


class MachineIluoCreate(BaseModel):
    press_line_id: str
    skill_id: str
    required_iluo_level: str  # I, L, U, O
    die_id: Optional[str] = None
    restriction_reason: Optional[str] = None
    valid_from: Optional[str] = None
    valid_to: Optional[str] = None


class MachineIluoUpdate(BaseModel):
    required_iluo_level: Optional[str] = None
    restriction_reason: Optional[str] = None
    valid_to: Optional[str] = None


@router.get("/machine-iluo")
@catch_api_errors
def list_machine_iluo(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Lista requisitos ILUO por maquina/troquel."""
    rls_sql, rls_params = rls_company_filter(user, "mir.")
    return db.execute_query(f"""
        SELECT mir.id, mir.required_iluo_level, mir.restriction_reason,
               mir.valid_from, mir.valid_to,
               pl.name as press_line_name,
               sc.code as skill_code, sc.name as skill_name,
               d.die_number
        FROM rrhh.machine_iluo_requirements mir
        JOIN engineering.press_lines pl ON pl.id = mir.press_line_id
        JOIN rrhh.skill_categories sc ON sc.id = mir.skill_id
        LEFT JOIN engineering.dies d ON d.id = mir.die_id
        WHERE mir.is_active = 1 AND {rls_sql}
        ORDER BY pl.name, sc.code
    """, rls_params)


@router.post("/machine-iluo", status_code=201)
@catch_api_errors
def create_machine_iluo(data: MachineIluoCreate, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Crear requisito ILUO para maquina/troquel."""
    if data.required_iluo_level not in _VALID_ILUO_LEVELS:
        raise HTTPException(400, f"Nivel invalido. Validos: {', '.join(sorted(_VALID_ILUO_LEVELS))}")

    pl = db.execute_query(
        "SELECT id, company_id FROM engineering.press_lines WHERE id = ? AND is_active = 1",
        [data.press_line_id]
    )
    if not pl:
        raise HTTPException(404, "Linea de prensa no encontrada")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.machine_iluo_requirements
            (press_line_id, skill_id, required_iluo_level, die_id,
             restriction_reason, valid_from, valid_to, company_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ISNULL(?, CAST(SYSDATETIME() AS DATE)), ?, ?, ?)
                SELECT id FROM @tmp;
    """, [data.press_line_id, data.skill_id, data.required_iluo_level,
          data.die_id, data.restriction_reason, data.valid_from, data.valid_to,
          pl[0]["company_id"], user["staff_id"]])

    logger.info("Machine ILUO requirement creado para press_line %s por %s",
                data.press_line_id, user["email"])
    return {"id": result[0]["id"]}


@router.put("/machine-iluo/{req_id}")
@catch_api_errors
def update_machine_iluo(req_id: str, data: MachineIluoUpdate, db: Database = Depends(get_db),
                        user: dict = Depends(_require_rrhh)):
    """Actualizar requisito ILUO."""
    existing = db.execute_query(
        "SELECT id FROM rrhh.machine_iluo_requirements WHERE id = ? AND is_active = 1",
        [req_id]
    )
    if not existing:
        raise HTTPException(404, "Requisito no encontrado")

    dump = data.model_dump(exclude_unset=True)
    if "required_iluo_level" in dump and dump["required_iluo_level"] not in _VALID_ILUO_LEVELS:
        raise HTTPException(400, f"Nivel invalido. Validos: {', '.join(sorted(_VALID_ILUO_LEVELS))}")

    updates = []
    params = []
    for field, value in dump.items():
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(400, "Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(user["staff_id"])
    params.append(req_id)

    db.execute_non_query(
        f"UPDATE rrhh.machine_iluo_requirements SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params
    )
    return {"message": "Requisito actualizado"}


# ======================================================================
# IFC - INDICE DE FATIGA COGNITIVA (vista v_ifc_completo)
# ======================================================================

@router.get("/ifc")
@catch_api_errors
def list_ifc(
    days: int = Query(30, ge=1, le=365),
    db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)
):
    """Vista IFC completa con score y nivel de riesgo."""
    return db.execute_query("""
        SELECT * FROM rrhh.v_ifc_completo
        WHERE record_date >= DATEADD(DAY, -?, CAST(SYSDATETIME() AS DATE))
        ORDER BY ifc_score DESC
    """, [days])


@router.get("/ifc/alerts")
@catch_api_errors
def ifc_alerts(db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Alertas IFC: empleados con riesgo alto o critico."""
    return db.execute_query("""
        SELECT * FROM rrhh.v_ifc_completo
        WHERE ifc_risk_level IN ('high', 'critical')
          AND record_date >= DATEADD(DAY, -7, CAST(SYSDATETIME() AS DATE))
        ORDER BY ifc_score DESC
    """)


@router.get("/ifc/{staff_id}")
@catch_api_errors
def get_staff_ifc(staff_id: str, days: int = Query(90, ge=1, le=365),
                  db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Historial IFC de un empleado."""
    return db.execute_query("""
        SELECT * FROM rrhh.v_ifc_completo
        WHERE staff_id = ?
          AND record_date >= DATEADD(DAY, -?, CAST(SYSDATETIME() AS DATE))
        ORDER BY record_date DESC
    """, [staff_id, days])


# ======================================================================
# ILUO QUALIFICATIONS (Migracion 27)
# ======================================================================

class ILUOQualificationCreate(BaseModel):
    staff_id:       str
    phase_type_id:  str
    level:          str  # I | L | U | O
    required_level: Optional[str] = None
    certified_at:   Optional[str] = None
    expiry_date:    Optional[str] = None
    notes:          Optional[str] = None


class ILUOQualificationUpdate(BaseModel):
    level:          str
    required_level: Optional[str] = None
    expiry_date:    Optional[str] = None
    notes:          Optional[str] = None


@router.get("/staff/{staff_id}/iluo-qualifications")
@catch_api_errors
def get_staff_iluo_qualifications(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict   = Depends(_require_rrhh),
):
    """Lista todas las calificaciones ILUO por tipo de fase de un operario."""
    rows = db.execute_query("""
        SELECT iq.id, iq.phase_type_id, pt.name AS phase_name, pt.code AS phase_code,
               iq.level AS iluo_level, iq.required_level,
               CASE
                   WHEN iq.required_level IS NULL THEN 1
                   WHEN iq.level='O' THEN 1
                   WHEN iq.level='U' AND iq.required_level IN ('I','L','U') THEN 1
                   WHEN iq.level='L' AND iq.required_level IN ('I','L') THEN 1
                   WHEN iq.level='I' AND iq.required_level='I' THEN 1
                   ELSE 0
               END AS is_sufficient,
               iq.certified_at, iq.expiry_date,
               CASE WHEN iq.expiry_date IS NOT NULL
                         AND iq.expiry_date < CAST(SYSDATETIME() AS DATE)
                    THEN 1 ELSE 0 END AS is_expired,
               iq.notes, iq.is_active, iq.modified_at
        FROM rrhh.iluo_qualifications iq
        INNER JOIN master.manufacturing_phase_types pt ON pt.id = iq.phase_type_id
        WHERE iq.staff_id = ? AND iq.is_active = 1
        ORDER BY pt.name
    """, [str(staff_id)])
    return rows


@router.post("/staff/{staff_id}/iluo-qualifications", status_code=201)
@catch_api_errors
def create_iluo_qualification(
    staff_id: UUID,
    data: ILUOQualificationCreate,
    db: Database = Depends(get_db),
    user: dict   = Depends(_require_rrhh),
):
    """Certifica (o upsert) nivel ILUO de un operario para un tipo de fase."""
    if data.level not in ("I", "L", "U", "O"):
        raise HTTPException(422, "level debe ser I, L, U o O")
    if data.required_level and data.required_level not in ("I", "L", "U", "O"):
        raise HTTPException(422, "required_level debe ser I, L, U o O")

    staff = db.execute_query(
        "SELECT company_id FROM box00_adn.staff WHERE id=? AND is_active=1",
        [str(staff_id)]
    )
    if not staff:
        raise HTTPException(404, "Operario no encontrado")
    company_id = staff[0]["company_id"]

    existing = db.execute_query(
        "SELECT id FROM rrhh.iluo_qualifications WHERE staff_id=? AND phase_type_id=?",
        [str(staff_id), data.phase_type_id]
    )

    certified_at  = data.certified_at or None
    certified_by  = user.get("staff_id")
    expiry_date   = data.expiry_date or None

    if existing:
        db.execute_non_query("""
            UPDATE rrhh.iluo_qualifications
            SET level=?, required_level=?, certified_at=ISNULL(?,certified_at),
                expiry_date=?, notes=?, modified_at=SYSDATETIME(),
                certified_by=?
            WHERE staff_id=? AND phase_type_id=?
        """, [data.level, data.required_level, certified_at,
              expiry_date, data.notes, certified_by,
              str(staff_id), data.phase_type_id])
        logger.info("ILUO qualification actualizada staff=%s phase=%s level=%s",
                    staff_id, data.phase_type_id, data.level)
        return {"updated": True, "id": str(existing[0]["id"])}
    else:
        result = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO rrhh.iluo_qualifications
                (staff_id, phase_type_id, level, required_level,
                 certified_at, expiry_date, notes, company_id, certified_by, is_active)
            OUTPUT INSERTED.id INTO @tmp
            VALUES (?, ?, ?, ?, ISNULL(?,CAST(SYSDATETIME() AS DATE)), ?, ?, ?, ?, 1)
                    SELECT id FROM @tmp;
        """, [str(staff_id), data.phase_type_id, data.level, data.required_level,
              certified_at, expiry_date, data.notes, company_id, certified_by])
        logger.info("ILUO qualification creada staff=%s phase=%s level=%s",
                    staff_id, data.phase_type_id, data.level)
        return {"created": True, "id": str(result[0]["id"])}


@router.delete("/staff/{staff_id}/iluo-qualifications/{phase_type_id}", status_code=200)
@catch_api_errors
def delete_iluo_qualification(
    staff_id:      UUID,
    phase_type_id: UUID,
    db: Database = Depends(get_db),
    user: dict   = Depends(_require_rrhh),
):
    """Soft-delete (is_active=0) de una calificacion ILUO."""
    affected = db.execute_non_query("""
        UPDATE rrhh.iluo_qualifications SET is_active=0, modified_at=SYSDATETIME()
        WHERE staff_id=? AND phase_type_id=? AND is_active=1
    """, [str(staff_id), str(phase_type_id)])
    if not affected:
        raise HTTPException(404, "Calificacion no encontrada")
    return {"deleted": True}
