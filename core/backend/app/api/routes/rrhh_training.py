"""
RRHH Training Router - PaverBD
Onboarding Kits, Knowledge Transfer, Onboarding Tasks, Safety Trainings.
Separado de rrhh.py para mantener modularidad.
"""
import logging
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from typing import Optional, List
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


@catch_api_errors
def _require_rrhh(current_user: dict = Depends(get_current_user)):
    """Solo nivel 4+ puede acceder a RRHH."""
    if current_user.get("security_level", 0) < 4:
        raise HTTPException(403, "Acceso restringido a nivel 4+")
    return current_user


@catch_api_errors
def _require_l5(current_user: dict = Depends(get_current_user)):
    """Solo nivel 5 puede acceder a datos sensibles."""
    if current_user.get("security_level", 0) < 5:
        raise HTTPException(403, "Acceso restringido a nivel 5 (datos sensibles)")
    return current_user


# ======================================================================
# ONBOARDING KITS
# ======================================================================

_VALID_ONBOARDING_STATUS = {"pending", "preparing", "ready", "delivered", "cancelled"}


class OnboardingCreate(BaseModel):
    staff_id: str
    target_arrival_date: str  # YYYY-MM-DD
    preparation_deadline: str  # ISO datetime
    locker_assigned: Optional[str] = None
    mentor_staff_id: Optional[str] = None
    notes: Optional[str] = None


class OnboardingUpdate(BaseModel):
    status: Optional[str] = None
    locker_assigned: Optional[str] = None
    epi_assigned: Optional[bool] = None
    locker_prepared: Optional[bool] = None
    badge_access_ready: Optional[bool] = None
    system_account_ready: Optional[bool] = None
    mentor_assigned: Optional[bool] = None
    mentor_staff_id: Optional[str] = None
    notes: Optional[str] = None


@router.get("/onboarding")
@catch_api_errors
def list_onboarding(
    status_filter: Optional[str] = Query(None, alias="status"),
    db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)
):
    """Lista kits de onboarding."""
    rls_sql, rls_params = rls_company_filter(user, "ok.")
    conditions = [f"ok.is_active = 1 AND {rls_sql}"]
    params = list(rls_params)

    if status_filter:
        conditions.append("ok.status = ?")
        params.append(status_filter)

    where = " AND ".join(conditions)
    return db.execute_query(f"""
        SELECT ok.id, ok.status, ok.target_arrival_date, ok.preparation_deadline,
               ok.locker_assigned,
               ok.epi_assigned, ok.locker_prepared, ok.badge_access_ready,
               ok.system_account_ready, ok.mentor_assigned,
               ok.prepared_at, ok.delivered_at,
               CONCAT(s.first_name, ' ', s.last_name) as staff_name,
               s.employee_code,
               CONCAT(m.first_name, ' ', m.last_name) as mentor_name
        FROM rrhh.onboarding_kits ok
        JOIN box00_adn.staff s ON s.id = ok.staff_id
        LEFT JOIN box00_adn.staff m ON m.id = ok.mentor_staff_id
        WHERE {where}
        ORDER BY ok.target_arrival_date
    """, params)


@router.get("/onboarding/{staff_id}")
@catch_api_errors
def get_staff_onboarding(staff_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Kit de onboarding de un empleado (UNIQUE por staff)."""
    rls_sql, rls_params = rls_company_filter(user, "ok.")
    result = db.execute_query(f"""
        SELECT ok.*, CONCAT(s.first_name, ' ', s.last_name) as staff_name,
               CONCAT(m.first_name, ' ', m.last_name) as mentor_name
        FROM rrhh.onboarding_kits ok
        JOIN box00_adn.staff s ON s.id = ok.staff_id
        LEFT JOIN box00_adn.staff m ON m.id = ok.mentor_staff_id
        WHERE ok.staff_id = ? AND ok.is_active = 1 AND {rls_sql}
    """, [staff_id] + rls_params)
    if not result:
        raise HTTPException(404, "Kit de onboarding no encontrado")
    return result[0]


@router.post("/onboarding", status_code=201)
@catch_api_errors
def create_onboarding(data: OnboardingCreate, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Crear kit de onboarding para nuevo empleado."""
    staff = db.execute_query(
        "SELECT id, company_id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [data.staff_id]
    )
    if not staff:
        raise HTTPException(404, "Empleado no encontrado")

    existing = db.execute_query(
        "SELECT id FROM rrhh.onboarding_kits WHERE staff_id = ? AND is_active = 1",
        [data.staff_id]
    )
    if existing:
        raise HTTPException(400, "Ya existe un kit de onboarding para este empleado")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.onboarding_kits
            (staff_id, target_arrival_date, preparation_deadline, locker_assigned,
             mentor_staff_id, notes, company_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [data.staff_id, data.target_arrival_date, data.preparation_deadline,
          data.locker_assigned, data.mentor_staff_id, data.notes,
          staff[0]["company_id"], user["staff_id"]])

    logger.info("Onboarding kit creado para staff %s por %s", data.staff_id, user["email"])
    return {"id": result[0]["id"]}


@router.put("/onboarding/{kit_id}")
@catch_api_errors
def update_onboarding(kit_id: str, data: OnboardingUpdate, db: Database = Depends(get_db),
                      user: dict = Depends(_require_rrhh)):
    """Actualizar checklist del kit de onboarding."""
    existing = db.execute_query(
        "SELECT id, status FROM rrhh.onboarding_kits WHERE id = ? AND is_active = 1",
        [kit_id]
    )
    if not existing:
        raise HTTPException(404, "Kit no encontrado")

    dump = data.model_dump(exclude_unset=True)
    if "status" in dump and dump["status"] not in _VALID_ONBOARDING_STATUS:
        raise HTTPException(400, f"Status invalido. Validos: {', '.join(sorted(_VALID_ONBOARDING_STATUS))}")

    updates = []
    params = []
    for field, value in dump.items():
        if field == "mentor_staff_id":
            updates.append("mentor_staff_id = ?")
            params.append(value)
        else:
            updates.append(f"{field} = ?")
            if isinstance(value, bool):
                params.append(1 if value else 0)
            else:
                params.append(value)

    if not updates:
        raise HTTPException(400, "Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(user["staff_id"])
    params.append(kit_id)

    db.execute_non_query(
        f"UPDATE rrhh.onboarding_kits SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params
    )
    return {"message": "Kit actualizado"}


@router.post("/onboarding/{kit_id}/deliver")
@catch_api_errors
def deliver_onboarding(kit_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Marcar kit como entregado."""
    existing = db.execute_query(
        "SELECT id, status FROM rrhh.onboarding_kits WHERE id = ? AND is_active = 1",
        [kit_id]
    )
    if not existing:
        raise HTTPException(404, "Kit no encontrado")
    if existing[0]["status"] == "delivered":
        raise HTTPException(400, "El kit ya fue entregado")

    db.execute_non_query("""
        UPDATE rrhh.onboarding_kits
        SET status = 'delivered', delivered_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [user["staff_id"], kit_id])

    logger.info("Onboarding kit %s entregado por %s", kit_id, user["email"])
    return {"message": "Kit entregado", "status": "delivered"}


# ======================================================================
# KNOWLEDGE TRANSFER (KT)
# ======================================================================

_VALID_KT_STATUS = {"pending", "successor_assigned", "in_progress", "validated", "waived"}


class KTCreate(BaseModel):
    departing_staff_id: str
    skill_id: str
    iluo_level_to_transfer: str  # U o O
    successor_staff_id: Optional[str] = None
    target_date: Optional[str] = None
    notes: Optional[str] = None


class KTUpdate(BaseModel):
    successor_staff_id: Optional[str] = None
    status: Optional[str] = None
    target_date: Optional[str] = None
    notes: Optional[str] = None


@router.get("/knowledge-transfer")
@catch_api_errors
def list_kt(
    status_filter: Optional[str] = Query(None, alias="status"),
    db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)
):
    """Lista requisitos de transferencia de conocimiento."""
    rls_sql, rls_params = rls_company_filter(user, "kt.")
    conditions = [f"kt.is_active = 1 AND {rls_sql}"]
    params = list(rls_params)

    if status_filter:
        conditions.append("kt.status = ?")
        params.append(status_filter)

    where = " AND ".join(conditions)
    return db.execute_query(f"""
        SELECT kt.id, kt.status, kt.iluo_level_to_transfer,
               kt.target_date, kt.validated_at, kt.waiver_reason, kt.notes,
               CONCAT(ds.first_name, ' ', ds.last_name) as departing_name,
               ds.employee_code as departing_code,
               sc.code as skill_code, sc.name as skill_name,
               CONCAT(ss.first_name, ' ', ss.last_name) as successor_name,
               CONCAT(vb.first_name, ' ', vb.last_name) as validated_by_name,
               CONCAT(wb.first_name, ' ', wb.last_name) as waived_by_name
        FROM rrhh.knowledge_transfer_requirements kt
        JOIN box00_adn.staff ds ON ds.id = kt.departing_staff_id
        JOIN rrhh.skill_categories sc ON sc.id = kt.skill_id
        LEFT JOIN box00_adn.staff ss ON ss.id = kt.successor_staff_id
        LEFT JOIN box00_adn.staff vb ON vb.id = kt.validated_by
        LEFT JOIN box00_adn.staff wb ON wb.id = kt.waived_by
        WHERE {where}
        ORDER BY CASE kt.status WHEN 'pending' THEN 1 WHEN 'successor_assigned' THEN 2
                 WHEN 'in_progress' THEN 3 WHEN 'validated' THEN 4 ELSE 5 END
    """, params)


@router.get("/knowledge-transfer/{staff_id}")
@catch_api_errors
def get_staff_kt(staff_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """KT del empleado que sale."""
    rls_sql, rls_params = rls_company_filter(user, "kt.")
    return db.execute_query(f"""
        SELECT kt.id, kt.status, kt.iluo_level_to_transfer,
               kt.target_date, kt.validated_at, kt.waiver_reason, kt.notes,
               sc.code as skill_code, sc.name as skill_name,
               CONCAT(ss.first_name, ' ', ss.last_name) as successor_name
        FROM rrhh.knowledge_transfer_requirements kt
        JOIN rrhh.skill_categories sc ON sc.id = kt.skill_id
        LEFT JOIN box00_adn.staff ss ON ss.id = kt.successor_staff_id
        WHERE kt.departing_staff_id = ? AND kt.is_active = 1 AND {rls_sql}
        ORDER BY kt.status
    """, [staff_id] + rls_params)


@router.post("/knowledge-transfer", status_code=201)
@catch_api_errors
def create_kt(data: KTCreate, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Crear requisito de transferencia de conocimiento."""
    if data.iluo_level_to_transfer not in ("U", "O"):
        raise HTTPException(400, "Solo se transfieren niveles U u O")

    staff = db.execute_query(
        "SELECT id, company_id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [data.departing_staff_id]
    )
    if not staff:
        raise HTTPException(404, "Empleado saliente no encontrado")

    initial_status = "successor_assigned" if data.successor_staff_id else "pending"

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.knowledge_transfer_requirements
            (departing_staff_id, skill_id, iluo_level_to_transfer,
             successor_staff_id, status, target_date, notes, company_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [data.departing_staff_id, data.skill_id, data.iluo_level_to_transfer,
          data.successor_staff_id, initial_status, data.target_date, data.notes,
          staff[0]["company_id"], user["staff_id"]])

    logger.info("KT creado para staff %s, skill %s, por %s",
                data.departing_staff_id, data.skill_id, user["email"])
    return {"id": result[0]["id"], "status": initial_status}


@router.put("/knowledge-transfer/{kt_id}")
@catch_api_errors
def update_kt(kt_id: str, data: KTUpdate, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Actualizar requisito KT (asignar sucesor, cambiar fecha, notas)."""
    existing = db.execute_query(
        "SELECT id, status FROM rrhh.knowledge_transfer_requirements WHERE id = ? AND is_active = 1",
        [kt_id]
    )
    if not existing:
        raise HTTPException(404, "Requisito KT no encontrado")

    if existing[0]["status"] in ("validated", "waived"):
        raise HTTPException(400, "No se puede modificar un requisito ya validado o dispensado")

    dump = data.model_dump(exclude_unset=True)
    if "status" in dump and dump["status"] not in _VALID_KT_STATUS:
        raise HTTPException(400, f"Status invalido. Validos: {', '.join(sorted(_VALID_KT_STATUS))}")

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
    params.append(kt_id)

    db.execute_non_query(
        f"UPDATE rrhh.knowledge_transfer_requirements SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params
    )
    return {"message": "KT actualizado"}


@router.post("/knowledge-transfer/{kt_id}/validate")
@catch_api_errors
def validate_kt(kt_id: str, db: Database = Depends(get_db), user: dict = Depends(_require_rrhh)):
    """Validar transferencia de conocimiento completada (L4+)."""
    existing = db.execute_query(
        "SELECT id, status FROM rrhh.knowledge_transfer_requirements WHERE id = ? AND is_active = 1",
        [kt_id]
    )
    if not existing:
        raise HTTPException(404, "Requisito KT no encontrado")

    if existing[0]["status"] != "in_progress":
        raise HTTPException(400, f"Solo se puede validar un KT en progreso. Estado actual: '{existing[0]['status']}'")

    db.execute_non_query("""
        UPDATE rrhh.knowledge_transfer_requirements
        SET status = 'validated', validated_by = ?, validated_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [user["staff_id"], user["staff_id"], kt_id])

    logger.info("KT %s validado por %s", kt_id, user["email"])
    return {"message": "Transferencia validada", "status": "validated"}


@router.post("/knowledge-transfer/{kt_id}/waive")
@catch_api_errors
def waive_kt(kt_id: str, reason: str = Query(..., min_length=10),
             db: Database = Depends(get_db), user: dict = Depends(_require_l5)):
    """Dispensar requisito KT (solo L5). Permite offboarding sin transferencia."""
    existing = db.execute_query(
        "SELECT id, status FROM rrhh.knowledge_transfer_requirements WHERE id = ? AND is_active = 1",
        [kt_id]
    )
    if not existing:
        raise HTTPException(404, "Requisito KT no encontrado")

    if existing[0]["status"] in ("validated", "waived"):
        raise HTTPException(400, "Este requisito ya fue completado o dispensado")

    db.execute_non_query("""
        UPDATE rrhh.knowledge_transfer_requirements
        SET status = 'waived', waiver_reason = ?, waived_by = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [reason, user["staff_id"], user["staff_id"], kt_id])

    logger.info("KT %s dispensado por L5 %s. Razon: %s", kt_id, user["email"], reason[:50])
    return {"message": "Requisito dispensado", "status": "waived"}


# ======================================================================
# ONBOARDING TASKS (Migracion 27)
# ======================================================================

ONBOARDING_TASK_TYPES = (
    "alta_ss", "contrato_firmado", "epi_asignados", "formacion_seguridad",
    "presentacion_equipo", "acceso_sistemas", "primera_maquina_asignada",
)


@router.get("/staff/{staff_id}/onboarding")
@catch_api_errors
def get_onboarding_tasks(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict   = Depends(_require_rrhh),
):
    """Lista las 7 tareas de onboarding de un staff (con estado completado/pendiente)."""
    staff_check = db.execute_query(
        "SELECT id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [str(staff_id)]
    )
    if not staff_check:
        raise HTTPException(status_code=404, detail="Operario no encontrado")

    rows = db.execute_query("""
        SELECT ot.id, ot.task_type, ot.completed_at, ot.notes,
               v.first_name+' '+v.last_name AS verified_by_name,
               ot.modified_at
        FROM rrhh.onboarding_tasks ot
        LEFT JOIN box00_adn.staff v ON v.id=ot.verified_by
        WHERE ot.staff_id=? AND ot.is_active=1
        ORDER BY ot.task_type
    """, [str(staff_id)])

    completed_types = {r["task_type"] for r in rows}
    result = {t: None for t in ONBOARDING_TASK_TYPES}
    for r in rows:
        result[r["task_type"]] = r

    completion_pct = round(len(completed_types.intersection(
        {t for t in ONBOARDING_TASK_TYPES}
    )) / len(ONBOARDING_TASK_TYPES) * 100)

    return {
        "staff_id": str(staff_id),
        "tasks":    result,
        "completion_pct": completion_pct,
        "pending":  [t for t in ONBOARDING_TASK_TYPES if t not in completed_types],
    }


@router.post("/staff/{staff_id}/onboarding/{task_type}/complete", status_code=200)
@catch_api_errors
def complete_onboarding_task(
    staff_id:  UUID,
    task_type: str,
    notes:     Optional[str] = None,
    db: Database = Depends(get_db),
    user: dict   = Depends(_require_rrhh),
):
    """Marca una tarea de onboarding como completada y verificada."""
    if task_type not in ONBOARDING_TASK_TYPES:
        raise HTTPException(422, f"task_type invalido. Valores: {', '.join(ONBOARDING_TASK_TYPES)}")

    staff = db.execute_query(
        "SELECT company_id FROM box00_adn.staff WHERE id=? AND is_active=1",
        [str(staff_id)]
    )
    if not staff:
        raise HTTPException(404, "Operario no encontrado")

    verified_by = user.get("staff_id")
    company_id  = staff[0]["company_id"]

    existing = db.execute_query(
        "SELECT id, completed_at FROM rrhh.onboarding_tasks WHERE staff_id=? AND task_type=?",
        [str(staff_id), task_type]
    )

    if existing:
        if existing[0]["completed_at"]:
            return {"message": f"Tarea '{task_type}' ya estaba completada", "already_done": True}
        db.execute_non_query("""
            UPDATE rrhh.onboarding_tasks
            SET completed_at=SYSDATETIME(), verified_by=?, notes=ISNULL(?,notes), modified_at=SYSDATETIME()
            WHERE staff_id=? AND task_type=?
        """, [verified_by, notes, str(staff_id), task_type])
    else:
        db.execute_non_query("""
            INSERT INTO rrhh.onboarding_tasks
                (staff_id, task_type, completed_at, verified_by, notes, company_id, is_active)
            VALUES (?, ?, SYSDATETIME(), ?, ?, ?, 1)
        """, [str(staff_id), task_type, verified_by, notes, company_id])

    logger.info("Onboarding task '%s' completada para staff %s por %s",
                task_type, staff_id, user.get("email"))
    return {"completed": True, "task_type": task_type}


# ======================================================================
# SAFETY TRAININGS (ISO 45001)
# ======================================================================

class SafetyTrainingCreate(BaseModel):
    training_type: str
    title: str = Field(..., max_length=200)
    description: Optional[str] = None
    scheduled_date: str
    duration_hours: float = Field(..., gt=0)
    trainer_name: Optional[str] = None
    trainer_external: bool = False
    location: Optional[str] = None
    max_participants: Optional[int] = None
    is_mandatory: bool = True
    recurrence_months: Optional[int] = None


@router.get("/safety/trainings")
@catch_api_errors
def safety_trainings_list(
    status: Optional[str] = Query(None),
    training_type: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Lista formaciones de seguridad."""
    rls_sql, rls_params = rls_company_filter(user, "st.")
    sql = f"SELECT st.* FROM rrhh.safety_trainings st WHERE st.is_active=1 AND {rls_sql}"
    params = list(rls_params)
    if status:
        sql += " AND st.status = ?"
        params.append(status)
    if training_type:
        sql += " AND st.training_type = ?"
        params.append(training_type)
    sql += " ORDER BY st.scheduled_date DESC"
    return db.execute_query(sql, params)


@router.post("/safety/trainings", status_code=201)
@catch_api_errors
def safety_training_create(
    data: SafetyTrainingCreate,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Crear formacion de seguridad."""
    code = f"ST-{__import__('datetime').datetime.now().strftime('%y%m%d%H%M')}"
    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO rrhh.safety_trainings (id, company_id, training_code, training_type,
            title, description, scheduled_date, duration_hours, trainer_name,
            trainer_external, location, max_participants, is_mandatory,
            recurrence_months, created_by, status)
        OUTPUT inserted.id INTO @tmp
        VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'planned')
                SELECT id FROM @tmp;
    """, [user.get("company_id", 1), code, data.training_type, data.title,
          data.description, data.scheduled_date, data.duration_hours,
          data.trainer_name, data.trainer_external, data.location,
          data.max_participants, data.is_mandatory, data.recurrence_months,
          user.get("staff_id")])
    return {"created": True, "id": str(result[0]["id"]), "code": code}


@router.post("/safety/trainings/{training_id}/attendees", status_code=201)
@catch_api_errors
def safety_training_add_attendee(
    training_id: UUID,
    staff_ids: List[str],
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Anadir asistentes a una formacion (bulk INSERT con validacion FK)."""
    if not staff_ids:
        return {"added": 0, "training_id": str(training_id)}

    import json as _json
    payload = _json.dumps([{"staff_id": str(sid)} for sid in staff_ids])
    try:
        rows = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO rrhh.safety_training_attendees (id, training_id, staff_id)
            OUTPUT INSERTED.id INTO @tmp
            SELECT NEWID(), ?, CAST(j.staff_id AS UNIQUEIDENTIFIER)
                    SELECT id FROM @tmp;
            FROM OPENJSON(?) WITH (staff_id NVARCHAR(50) '$.staff_id') j
            INNER JOIN box00_adn.staff s ON s.id = CAST(j.staff_id AS UNIQUEIDENTIFIER)
                AND s.is_active = 1
        """, [str(training_id), payload])
        added = len(rows) if rows else 0
    except Exception as _e:
        logger.exception("Bulk add attendees failed for training %s", training_id)
        return {"added": 0, "training_id": str(training_id), "error": "Bulk insert failed"}

    return {"added": added, "training_id": str(training_id), "submitted": len(staff_ids)}


@router.get("/safety/trainings/{training_id}/attendees")
@catch_api_errors
def safety_training_attendees(
    training_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Lista asistentes de una formacion."""
    return db.execute_query("""
        SELECT a.*, s.first_name + ' ' + s.last_name as staff_name
        FROM rrhh.safety_training_attendees a
        JOIN box00_adn.staff s ON s.id = a.staff_id
        WHERE a.training_id = ?
        ORDER BY s.last_name
    """, [str(training_id)])


# ---- Formaciones por operario (staff-specific) ----

@router.get("/staff/{staff_id}/trainings")
@catch_api_errors
def get_staff_trainings(
    staff_id: UUID,
    db: Database = Depends(get_db),
    user: dict = Depends(_require_rrhh),
):
    """Formaciones de seguridad en las que participa un operario."""
    staff_check = db.execute_query(
        "SELECT id FROM box00_adn.staff WHERE id = ? AND is_active = 1",
        [str(staff_id)]
    )
    if not staff_check:
        raise HTTPException(status_code=404, detail="Operario no encontrado")

    rows = db.execute_query("""
        SELECT st.id, st.training_code, st.training_type, st.title,
               st.status, st.scheduled_date, st.duration_hours,
               st.trainer_name, st.is_mandatory,
               sta.attended, sta.passed, sta.score,
               sta.certificate_expiry
        FROM rrhh.safety_training_attendees sta
        JOIN rrhh.safety_trainings st ON st.id = sta.training_id
        WHERE sta.staff_id = ?
          AND st.is_active = 1
        ORDER BY st.scheduled_date DESC
    """, [str(staff_id)])
    result = []
    for r in rows:
        result.append({
            "id": r.get("id"),
            "training_code": r.get("training_code"),
            "training_type": r.get("training_type"),
            "title": r.get("title"),
            "status": "completed" if r.get("passed") else r.get("status", "planned"),
            "scheduled_date": str(r["scheduled_date"]) if r.get("scheduled_date") else None,
            "attended": bool(r.get("attended")) if r.get("attended") is not None else None,
            "passed": bool(r.get("passed")) if r.get("passed") is not None else None,
            "score": r.get("score"),
            "certificate_expiry": str(r["certificate_expiry"]) if r.get("certificate_expiry") else None,
            "hours": r.get("duration_hours"),
            "is_mandatory": r.get("is_mandatory"),
        })
    return result
