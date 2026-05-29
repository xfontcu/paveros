"""Rutas API para Fases de Fabricacion - PaverBD v27
Gestion de plantillas de fases por componente y ejecucion de fases en OFs.
Estructura tipo Gesin: cada componente tiene fases con tiempos estimados
que se copian a la OF y se actualizan con produccion real.
Migración 14: fichaje corrido por operario, costes MO/máquina/consumibles.
Migración 23: quality flags automáticos al completar fase."""
import logging
from typing import Optional, List
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, Body
from app.database import Database, get_db
from app.schemas.production import (
    PhaseTypeCreate, PhaseTypeUpdate, PhaseTemplateCreate, PhaseTemplateUpdate,
    PhaseReorderItem, OFPhaseUpdate, OFPhaseCreate, OFPhaseComplete,
    CheckinRequest, CheckoutRequest, ConsumableCreate, ConsumableUpdate,
    PhaseDisputeRequest,
)
from app.config import settings
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.routes.quality_flags import generate_quality_flags
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ── Pydantic models ──────────────────────────────────────────────



# ── Phase Types (master data) ────────────────────────────────────

@router.get("/phases/types")
@catch_api_errors
def list_phase_types(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar tipos de fase de fabricacion."""
    return db.execute_query(
        "SELECT id, code, name, description, default_sequence, is_subcontractable, "
        "       machine_rate_eur_hour, can_overlap, machine_time_pct "
        "FROM master.manufacturing_phase_types WHERE is_active = 1 "
        "ORDER BY default_sequence"
    )


@router.post("/phases/types", status_code=201)
@catch_api_errors
def create_phase_type(
    data: PhaseTypeCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear tipo de fase."""
    existing = db.execute_query(
        "SELECT id FROM master.manufacturing_phase_types WHERE code = ? AND is_active = 1",
        [data.code]
    )
    if existing:
        raise HTTPException(400, f"Ya existe un tipo de fase con codigo '{data.code}'")

    db.execute_non_query(
        """INSERT INTO master.manufacturing_phase_types
           (code, name, description, default_sequence, is_subcontractable,
            machine_rate_eur_hour, can_overlap, machine_time_pct)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
        [data.code, data.name, data.description, data.default_sequence,
         1 if data.is_subcontractable else 0, data.machine_rate_eur_hour,
         1 if data.can_overlap else 0, data.machine_time_pct]
    )
    created = db.execute_query(
        "SELECT TOP 1 id, code, name, machine_rate_eur_hour, can_overlap, machine_time_pct "
        "FROM master.manufacturing_phase_types WHERE code = ? AND is_active = 1", [data.code]
    )
    return created[0] if created else {"message": "Tipo de fase creado"}


@router.put("/phases/types/{type_id}")
@catch_api_errors
def update_phase_type(
    type_id: UUID,
    data: PhaseTypeUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualizar un tipo de fase existente."""
    existing = db.execute_query(
        "SELECT id FROM master.manufacturing_phase_types WHERE id = ? AND is_active = 1",
        [str(type_id)]
    )
    if not existing:
        raise HTTPException(404, "Tipo de fase no encontrado")

    updates = []
    params = []
    if data.code is not None:
        new_code = data.code.strip().lower().replace(" ", "_")
        if not new_code:
            raise HTTPException(400, "El codigo no puede estar vacio")
        conflict = db.execute_query(
            "SELECT id FROM master.manufacturing_phase_types WHERE code = ? AND id <> ? AND is_active = 1",
            [new_code, str(type_id)]
        )
        if conflict:
            raise HTTPException(400, f"Ya existe un tipo de fase con codigo '{new_code}'")
        updates.append("code = ?"); params.append(new_code)
    if data.name is not None:
        updates.append("name = ?"); params.append(data.name)
    if data.description is not None:
        updates.append("description = ?"); params.append(data.description)
    if data.default_sequence is not None:
        updates.append("default_sequence = ?"); params.append(data.default_sequence)
    if data.is_subcontractable is not None:
        updates.append("is_subcontractable = ?"); params.append(1 if data.is_subcontractable else 0)
    if data.machine_rate_eur_hour is not None:
        updates.append("machine_rate_eur_hour = ?"); params.append(data.machine_rate_eur_hour)
    if data.can_overlap is not None:
        updates.append("can_overlap = ?"); params.append(1 if data.can_overlap else 0)
    if data.machine_time_pct is not None:
        updates.append("machine_time_pct = ?"); params.append(data.machine_time_pct)

    if not updates:
        raise HTTPException(400, "No hay campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    params.append(str(type_id))

    db.execute_non_query(
        f"UPDATE master.manufacturing_phase_types SET {', '.join(updates)} WHERE id = ?",
        params
    )
    logger.info("Phase type %s updated", type_id)
    return {"message": "Tipo de fase actualizado"}


@router.delete("/phases/types/{type_id}")
@catch_api_errors
def delete_phase_type(
    type_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Eliminar tipo de fase (soft-delete). Falla si hay plantillas o fases activas usándolo."""
    existing = db.execute_query(
        "SELECT id, code FROM master.manufacturing_phase_types WHERE id = ? AND is_active = 1",
        [str(type_id)]
    )
    if not existing:
        raise HTTPException(404, "Tipo de fase no encontrado")

    # Verificar que no hay plantillas ni fases activas usando este tipo
    in_use = db.execute_query(
        """SELECT COUNT(*) AS cnt FROM (
               SELECT id FROM engineering.component_phase_templates WHERE phase_type_id = ? AND is_active = 1
               UNION ALL
               SELECT id FROM maintenance.of_component_phases WHERE phase_type_id = ? AND is_active = 1
           ) x""",
        [str(type_id), str(type_id)]
    )
    if in_use and in_use[0]["cnt"] > 0:
        raise HTTPException(
            400,
            f"No se puede eliminar '{existing[0]['code']}': hay {in_use[0]['cnt']} plantillas/fases activas usándolo"
        )

    db.execute_non_query(
        "UPDATE master.manufacturing_phase_types SET is_active = 0, modified_at = SYSDATETIME() WHERE id = ?",
        [str(type_id)]
    )
    logger.info("Phase type %s (code=%s) soft-deleted", type_id, existing[0]["code"])
    return {"message": f"Tipo de fase '{existing[0]['code']}' eliminado"}


# ── Component Phase Templates ────────────────────────────────────

@router.get("/components/{component_id}/phases")
@catch_api_errors
def list_component_phases(
    component_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar plantilla de fases para una definicion de componente."""
    # Verify component exists
    comp = db.execute_query(
        "SELECT id FROM engineering.die_components WHERE id = ? AND is_active = 1",
        [str(component_id)]
    )
    if not comp:
        raise HTTPException(404, "Componente no encontrado")

    return db.execute_query(
        """SELECT cpt.id, cpt.component_def_id, cpt.phase_type_id,
                  pt.code AS phase_code, pt.name AS phase_name,
                  cpt.sequence_order, cpt.estimated_minutes, cpt.notes,
                  cpt.is_subcontracted,
                  cpt.default_supplier_id, s.name AS supplier_name,
                  cpt.material_provided_by_paver,
                  cpt.created_at, cpt.modified_at
           FROM engineering.component_phase_templates cpt
           JOIN master.manufacturing_phase_types pt ON pt.id = cpt.phase_type_id
           LEFT JOIN master.suppliers s ON s.id = cpt.default_supplier_id
           WHERE cpt.component_def_id = ? AND cpt.is_active = 1
           ORDER BY cpt.sequence_order""",
        [str(component_id)]
    )


@router.post("/components/{component_id}/phases", status_code=201)
@catch_api_errors
def add_component_phase(
    component_id: UUID,
    data: PhaseTemplateCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Anadir fase a la plantilla de un componente."""
    # Verify component
    comp = db.execute_query(
        "SELECT id FROM engineering.die_components WHERE id = ? AND is_active = 1",
        [str(component_id)]
    )
    if not comp:
        raise HTTPException(404, "Componente no encontrado")

    # Verify phase type
    pt = db.execute_query(
        "SELECT id, name FROM master.manufacturing_phase_types WHERE id = ? AND is_active = 1",
        [str(data.phase_type_id)]
    )
    if not pt:
        raise HTTPException(404, "Tipo de fase no encontrado")

    # Check sequence conflict
    existing = db.execute_query(
        "SELECT id FROM engineering.component_phase_templates "
        "WHERE component_def_id = ? AND sequence_order = ? AND is_active = 1",
        [str(component_id), data.sequence_order]
    )
    if existing:
        raise HTTPException(400, f"Ya existe una fase con sequence_order={data.sequence_order}")

    db.execute_non_query(
        """INSERT INTO engineering.component_phase_templates
           (component_def_id, phase_type_id, sequence_order, estimated_minutes,
            notes, is_subcontracted, default_supplier_id, material_provided_by_paver, created_by)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        [str(component_id), str(data.phase_type_id), data.sequence_order,
         data.estimated_minutes, data.notes,
         1 if data.is_subcontracted else 0,
         str(data.default_supplier_id) if data.default_supplier_id else None,
         1 if data.material_provided_by_paver else 0,
         current_user["staff_id"]]
    )

    created = db.execute_query(
        """SELECT TOP 1 cpt.id, cpt.sequence_order, pt.name AS phase_name, cpt.estimated_minutes
           FROM engineering.component_phase_templates cpt
           JOIN master.manufacturing_phase_types pt ON pt.id = cpt.phase_type_id
           WHERE cpt.component_def_id = ? AND cpt.sequence_order = ? AND cpt.is_active = 1""",
        [str(component_id), data.sequence_order]
    )
    logger.info("Phase template added: component=%s, phase=%s, seq=%d",
                component_id, pt[0]["name"], data.sequence_order)
    return created[0] if created else {"message": "Fase anadida a plantilla"}


@router.put("/components/{component_id}/phases/{template_id}")
@catch_api_errors
def update_component_phase(
    component_id: UUID,
    template_id: UUID,
    data: PhaseTemplateUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar fase de plantilla de componente."""
    existing = db.execute_query(
        "SELECT id FROM engineering.component_phase_templates "
        "WHERE id = ? AND component_def_id = ? AND is_active = 1",
        [str(template_id), str(component_id)]
    )
    if not existing:
        raise HTTPException(404, "Fase de plantilla no encontrada")

    updates = []
    params = []
    field_map = {
        "sequence_order": data.sequence_order,
        "estimated_minutes": data.estimated_minutes,
        "notes": data.notes,
        "is_subcontracted": (1 if data.is_subcontracted else 0) if data.is_subcontracted is not None else None,
        "material_provided_by_paver": (1 if data.material_provided_by_paver else 0) if data.material_provided_by_paver is not None else None,
    }
    for field, value in field_map.items():
        if value is not None:
            updates.append(f"{field} = ?")
            params.append(value)

    if data.default_supplier_id is not None:
        updates.append("default_supplier_id = ?")
        params.append(str(data.default_supplier_id))

    if not updates:
        raise HTTPException(400, "No hay campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.extend([str(template_id), str(component_id)])

    db.execute_non_query(
        f"UPDATE engineering.component_phase_templates SET {', '.join(updates)} "
        f"WHERE id = ? AND component_def_id = ? AND is_active = 1",
        params
    )
    return {"message": "Fase de plantilla actualizada"}


@router.delete("/components/{component_id}/phases/{template_id}")
@catch_api_errors
def delete_component_phase(
    component_id: UUID,
    template_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Eliminar fase de plantilla (soft-delete)."""
    existing = db.execute_query(
        "SELECT id FROM engineering.component_phase_templates "
        "WHERE id = ? AND component_def_id = ? AND is_active = 1",
        [str(template_id), str(component_id)]
    )
    if not existing:
        raise HTTPException(404, "Fase de plantilla no encontrada")

    db.execute_non_query(
        "UPDATE engineering.component_phase_templates SET is_active = 0, "
        "modified_at = SYSDATETIME(), modified_by = ? WHERE id = ?",
        [current_user["staff_id"], str(template_id)]
    )
    return {"message": "Fase eliminada de plantilla"}


@router.post("/components/{component_id}/phases/reorder")
@catch_api_errors
def reorder_component_phases(
    component_id: UUID,
    items: List[PhaseReorderItem],
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Reordenar fases de plantilla de componente.
    All updates run in a single transaction to ensure atomicity."""
    with db.transaction() as tx:
        for item in items:
            tx.execute(
                "UPDATE engineering.component_phase_templates SET sequence_order = ?, "
                "modified_at = SYSDATETIME(), modified_by = ? "
                "WHERE id = ? AND component_def_id = ? AND is_active = 1",
                [item.sequence_order, current_user["staff_id"],
                 str(item.id), str(component_id)]
            )
    return {"message": f"{len(items)} fases reordenadas"}


@router.get("/components/{component_id}/phases/averages")
@catch_api_errors
def get_phase_averages(
    component_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener tiempos medios historicos por fase para este componente."""
    return db.execute_query(
        """SELECT component_def_id, phase_type_id, phase_code, phase_name,
                  completed_count, avg_minutes, min_minutes, max_minutes
           FROM engineering.vw_component_phase_averages
           WHERE component_def_id = ?""",
        [str(component_id)]
    )


# ── OF Component Phases (execution) ─────────────────────────────

@router.get("/manufacturing-orders/{of_id}/components/{line_id}/phases")
@catch_api_errors
def list_of_component_phases(
    of_id: UUID,
    line_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar fases de una linea de componente en una OF."""
    # RLS + Verify the line belongs to the OF
    rls_sql, rls_params = rls_company_filter(current_user, "")
    line = db.execute_query(
        f"SELECT id FROM maintenance.of_components WHERE id = ? AND of_id = ? AND is_active = 1 AND {rls_sql}",
        [str(line_id), str(of_id)] + rls_params,
    )
    if not line:
        raise HTTPException(404, "Linea de componente no encontrada en esta OF")

    return db.execute_query(
        """SELECT ocp.id, ocp.of_component_id, ocp.phase_type_id,
                  pt.code AS phase_code, pt.name AS phase_name,
                  ocp.sequence_order, ocp.status,
                  ocp.estimated_minutes, ocp.actual_minutes,
                  ocp.started_at, ocp.completed_at,
                  ocp.operator_id,
                  ISNULL(st.first_name, '') + ' ' + ISNULL(st.last_name, '') AS operator_name,
                  ocp.press_line_id, pl.name AS press_line_name,
                  ocp.is_subcontracted,
                  ocp.supplier_id, sup.name AS supplier_name,
                  ocp.subcontract_cost, ocp.subcontract_po_number,
                  ocp.material_provided_by_paver,
                  ocp.supplier_delivery_date, ocp.supplier_actual_delivery,
                  ocp.notes,
                  mtm.standard_minutes AS mtm_standard_minutes,
                  mtm.tolerance_pct AS mtm_tolerance_pct
           FROM maintenance.of_component_phases ocp
           JOIN master.manufacturing_phase_types pt ON pt.id = ocp.phase_type_id
           LEFT JOIN box00_adn.staff st ON st.id = ocp.operator_id
           LEFT JOIN engineering.press_lines pl ON pl.id = ocp.press_line_id
           LEFT JOIN master.suppliers sup ON sup.id = ocp.supplier_id
           LEFT JOIN master.mtm_standard_times mtm
               ON mtm.phase_type_id = ocp.phase_type_id
               AND mtm.complexity_level = 'medium'
               AND mtm.material_category IS NULL
               AND mtm.is_active = 1
           WHERE ocp.of_component_id = ? AND ocp.is_active = 1
           AND {rls_sql}
           ORDER BY ocp.sequence_order""",
        [str(line_id)]
    )


@router.put("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}")
@catch_api_errors
def update_of_phase(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    data: OFPhaseUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar una fase de OF (operario, subcontratacion, notas, etc.)."""
    phase = db.execute_query(
        """SELECT ocp.id FROM maintenance.of_component_phases ocp
           JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
           WHERE ocp.id = ? AND oc.id = ? AND oc.of_id = ? AND ocp.is_active = 1""",
        [str(phase_id), str(line_id), str(of_id)]
    )
    if not phase:
        raise HTTPException(404, "Fase no encontrada")

    updates = []
    params = []

    field_map = {
        "estimated_minutes": data.estimated_minutes,
        "notes": data.notes,
        "subcontract_po_number": data.subcontract_po_number,
        "supplier_delivery_date": data.supplier_delivery_date,
        "supplier_actual_delivery": data.supplier_actual_delivery,
    }
    for field, value in field_map.items():
        if value is not None:
            updates.append(f"{field} = ?")
            params.append(value)

    if data.operator_id is not None:
        updates.append("operator_id = ?")
        params.append(str(data.operator_id))
    if data.press_line_id is not None:
        updates.append("press_line_id = ?")
        params.append(str(data.press_line_id))
    if data.supplier_id is not None:
        updates.append("supplier_id = ?")
        params.append(str(data.supplier_id))
    if data.is_subcontracted is not None:
        updates.append("is_subcontracted = ?")
        params.append(1 if data.is_subcontracted else 0)
    if data.subcontract_cost is not None:
        updates.append("subcontract_cost = ?")
        params.append(data.subcontract_cost)
    if data.material_provided_by_paver is not None:
        updates.append("material_provided_by_paver = ?")
        params.append(1 if data.material_provided_by_paver else 0)

    if not updates:
        raise HTTPException(400, "No hay campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(phase_id))

    db.execute_non_query(
        f"UPDATE maintenance.of_component_phases SET {', '.join(updates)} WHERE id = ?",
        params
    )
    return {"message": "Fase actualizada"}


@router.post("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/start")
@catch_api_errors
def start_of_phase(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Iniciar una fase (pending -> in_progress)."""
    phase = db.execute_query(
        """SELECT ocp.id, ocp.status FROM maintenance.of_component_phases ocp
           JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
           WHERE ocp.id = ? AND oc.id = ? AND oc.of_id = ? AND ocp.is_active = 1""",
        [str(phase_id), str(line_id), str(of_id)]
    )
    if not phase:
        raise HTTPException(404, "Fase no encontrada")
    if phase[0]["status"] not in ("pending", "on_hold"):
        raise HTTPException(400, f"Solo se puede iniciar una fase en estado pending/on_hold. Estado actual: '{phase[0]['status']}'")

    db.execute_non_query(
        """UPDATE maintenance.of_component_phases
           SET status = 'in_progress', started_at = SYSDATETIME(),
               operator_id = ?, modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ?""",
        [current_user["staff_id"], current_user["staff_id"], str(phase_id)]
    )
    logger.info("Phase %s started for OF component %s", phase_id, line_id)
    return {"message": "Fase iniciada", "status": "in_progress"}


@router.post("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/complete")
@catch_api_errors
def complete_of_phase(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    data: OFPhaseComplete,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Completar una fase con tiempo real. Auto-actualiza estimados en plantilla."""
    phase = db.execute_query(
        """SELECT ocp.id, ocp.status, ocp.phase_type_id, oc.component_def_id
           FROM maintenance.of_component_phases ocp
           JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
           WHERE ocp.id = ? AND oc.id = ? AND oc.of_id = ? AND ocp.is_active = 1""",
        [str(phase_id), str(line_id), str(of_id)]
    )
    if not phase:
        raise HTTPException(404, "Fase no encontrada")
    if phase[0]["status"] != "in_progress":
        raise HTTPException(400, f"Solo se puede completar una fase en estado in_progress. Estado actual: '{phase[0]['status']}'")

    # Complete the phase
    db.execute_non_query(
        """UPDATE maintenance.of_component_phases
           SET status = 'completed', actual_minutes = ?, completed_at = SYSDATETIME(),
               notes = ISNULL(?, notes),
               modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ?""",
        [data.actual_minutes, data.notes, current_user["staff_id"], str(phase_id)]
    )

    # Auto-update template estimated_minutes from historical averages
    component_def_id = str(phase[0]["component_def_id"])
    phase_type_id = str(phase[0]["phase_type_id"])
    avg_row = db.execute_query(
        """SELECT avg_minutes, completed_count
           FROM engineering.vw_component_phase_averages
           WHERE component_def_id = ? AND phase_type_id = ?""",
        [component_def_id, phase_type_id]
    )
    if avg_row and avg_row[0]["avg_minutes"] is not None:
        new_estimate = int(round(avg_row[0]["avg_minutes"]))
        db.execute_non_query(
            """UPDATE engineering.component_phase_templates
               SET estimated_minutes = ?, modified_at = SYSDATETIME()
               WHERE component_def_id = ? AND phase_type_id = ? AND is_active = 1""",
            [new_estimate, component_def_id, phase_type_id]
        )
        logger.info("Template estimate updated: component=%s, phase=%s, new_est=%d min (from %d completions)",
                     component_def_id, phase_type_id, new_estimate, avg_row[0]["completed_count"])

    logger.info("Phase %s completed: %d min actual", phase_id, data.actual_minutes)
    return {
        "message": "Fase completada",
        "status": "completed",
        "actual_minutes": data.actual_minutes,
        "template_updated": bool(avg_row and avg_row[0]["avg_minutes"] is not None),
    }


@router.post("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/skip")
@catch_api_errors
def skip_of_phase(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Saltar una fase (requiere nivel 3). Registra motivo en notes."""
    phase = db.execute_query(
        """SELECT ocp.id, ocp.status FROM maintenance.of_component_phases ocp
           JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
           WHERE ocp.id = ? AND oc.id = ? AND oc.of_id = ? AND ocp.is_active = 1""",
        [str(phase_id), str(line_id), str(of_id)]
    )
    if not phase:
        raise HTTPException(404, "Fase no encontrada")
    if phase[0]["status"] in ("completed", "skipped"):
        raise HTTPException(400, f"No se puede saltar una fase en estado '{phase[0]['status']}'")

    db.execute_non_query(
        """UPDATE maintenance.of_component_phases
           SET status = 'skipped', modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ?""",
        [current_user["staff_id"], str(phase_id)]
    )
    return {"message": "Fase saltada", "status": "skipped"}


@router.post("/manufacturing-orders/{of_id}/components/{line_id}/phases")
@catch_api_errors
def add_of_phase(
    of_id: UUID,
    line_id: UUID,
    data: OFPhaseCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Añadir una nueva fase a una linea de componente en una OF."""
    line = db.execute_query(
        "SELECT id FROM maintenance.of_components WHERE id = ? AND of_id = ? AND is_active = 1",
        [str(line_id), str(of_id)]
    )
    if not line:
        raise HTTPException(404, "Linea de componente no encontrada en esta OF")

    # Verify phase type exists
    pt = db.execute_query(
        "SELECT id, name FROM master.manufacturing_phase_types WHERE id = ? AND is_active = 1",
        [str(data.phase_type_id)]
    )
    if not pt:
        raise HTTPException(404, "Tipo de fase no encontrado")

    db.execute_non_query(
        """INSERT INTO maintenance.of_component_phases
           (id, of_component_id, phase_type_id, sequence_order, status,
            estimated_minutes, is_subcontracted, supplier_id, is_active,
            created_by, modified_by)
           VALUES (NEWID(), ?, ?, ?, 'pending', ?, ?, ?, 1, ?, ?)""",
        [
            str(line_id), str(data.phase_type_id), data.sequence_order,
            data.estimated_minutes,
            1 if data.is_subcontracted else 0,
            str(data.default_supplier_id) if data.default_supplier_id else None,
            current_user["staff_id"], current_user["staff_id"],
        ]
    )
    logger.info("Fase %s añadida a OF %s linea %s", pt[0]["name"], of_id, line_id)
    return {"message": f"Fase '{pt[0]['name']}' añadida"}


@router.delete("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}")
@catch_api_errors
def delete_of_phase(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Eliminar una fase pendiente de una OF. Solo fases en estado 'pending'."""
    phase = db.execute_query(
        """SELECT ocp.id, ocp.status FROM maintenance.of_component_phases ocp
           JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
           WHERE ocp.id = ? AND oc.id = ? AND oc.of_id = ? AND ocp.is_active = 1""",
        [str(phase_id), str(line_id), str(of_id)]
    )
    if not phase:
        raise HTTPException(404, "Fase no encontrada")
    if phase[0]["status"] != "pending":
        raise HTTPException(400, f"Solo se pueden eliminar fases pendientes (estado actual: {phase[0]['status']})")

    db.execute_non_query(
        "UPDATE maintenance.of_component_phases SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ? WHERE id = ?",
        [current_user["staff_id"], str(phase_id)]
    )
    logger.info("Fase %s eliminada de OF %s por %s", phase_id, of_id, current_user["staff_id"])
    return {"message": "Fase eliminada"}


# ── Fichaje corrido (Migración 14 + 22) ──────────────────────────────────────

# Motivos de cierre de sesión (checkout_reason) — sincronizados con ck_ptl_checkout_reason
CHECKOUT_REASONS = frozenset({
    'normal',           # Trabajo completado / salida prevista
    'end_of_shift',     # Fin de turno sin completar la fase
    'maintenance_pause',# Pausa por mantenimiento preventivo/correctivo
    'machine_issue',    # Parada por incidencia máquina
    'other',            # Otros (detallar en notes)
})


@catch_api_errors
def _get_of_phase_or_404(db: Database, phase_id: UUID, line_id: UUID, of_id: UUID) -> dict:
    """Helper: obtiene fase activa verificando pertenencia a la OF o lanza 404.
    V362: incluye instruction_id para resolver work_instruction_version current al fichar."""
    result = db.execute_query(
        """SELECT ocp.id, ocp.status, ocp.of_component_id, ocp.phase_type_id,
                  ocp.instruction_id,
                  oc.of_id, oc.company_id
           FROM maintenance.of_component_phases ocp
           JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
           WHERE ocp.id = ? AND oc.id = ? AND oc.of_id = ? AND ocp.is_active = 1""",
        [str(phase_id), str(line_id), str(of_id)]
    )
    if not result:
        raise HTTPException(404, "Fase no encontrada en esta OF")
    return result[0]


def _get_current_work_instruction_version(db: Database, instruction_id) -> Optional[str]:
    """V362 (GAP-C5 / VDA 6.3 P6.1): resuelve la version current de una instruccion de trabajo.
    Devuelve None si la instruction_id es None o no tiene version current activa."""
    if not instruction_id:
        return None
    rows = db.execute_query(
        """SELECT TOP 1 id FROM engineering.work_instruction_versions
           WHERE instruction_id = ? AND is_current = 1 AND obsoleted_at IS NULL""",
        [str(instruction_id)]
    )
    return str(rows[0]["id"]) if rows else None


@catch_api_errors
def _get_chr_for_operator(db: Database, staff_id: str) -> float:
    """Obtiene chr_individual del operario desde v_cet_por_empleado.
    Si el operario no tiene registro GCT, usa LABOR_RATE_EUR_HOUR global."""
    row = db.execute_query(
        "SELECT TOP 1 chr_individual FROM rrhh.v_cet_por_empleado WHERE staff_id = ?",
        [staff_id]
    )
    if row and row[0]["chr_individual"] is not None:
        val = float(row[0]["chr_individual"])
        return val if val > 0 else settings.LABOR_RATE_EUR_HOUR
    return settings.LABOR_RATE_EUR_HOUR


@catch_api_errors
def _get_machine_rate_for_phase(db: Database, phase_type_id: str) -> tuple[float, float]:
    """Obtiene tarifa de máquina y % imputación del tipo de fase en el momento del check-in.
    Retorna (machine_rate_eur_hour, machine_time_pct).
    Snapshot inmutable: los cambios futuros en la tarifa no afectan sesiones ya abiertas."""
    row = db.execute_query(
        "SELECT TOP 1 machine_rate_eur_hour, machine_time_pct "
        "FROM master.manufacturing_phase_types WHERE id = ? AND is_active = 1",
        [phase_type_id]
    )
    if row:
        return float(row[0]["machine_rate_eur_hour"]), float(row[0]["machine_time_pct"])
    return 0.0, 100.0


@router.post("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/checkin",
             status_code=201)
@catch_api_errors
def checkin_phase(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    data: Optional[CheckinRequest] = Body(default=None),   # Migración 22: contexto formación
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Fichar entrada en una fase.
    Fichaje corrido: si el operario tiene una sesión activa en OTRA fase,
    se cierra automáticamente con 1 segundo de desfase antes de abrir la nueva.
    Body opcional: { is_training_session: bool } para marcar sesiones formativas."""
    phase = _get_of_phase_or_404(db, phase_id, line_id, of_id)
    if phase["status"] in ("completed", "skipped", "cancelled"):
        raise HTTPException(400, f"No se puede fichar en una fase con estado '{phase['status']}'")

    operator_id = current_user["staff_id"]
    company_id = phase["company_id"]
    is_training = data.is_training_session if data else False

    # V362 (cierre GAP-C5 + GAP-H1):
    # - work_instruction_version_id: si no se pasa, resolver la version current via instruction_id de la fase.
    # - phase_segment_type: default 'production'.
    wiv_id = None
    if data and data.work_instruction_version_id:
        wiv_id = str(data.work_instruction_version_id)
    else:
        wiv_id = _get_current_work_instruction_version(db, phase.get("instruction_id"))
    phase_segment_type = (data.phase_segment_type if (data and data.phase_segment_type) else 'production')

    # Buscar sesión activa del operario en cualquier fase
    active = db.execute_query(
        """SELECT id, of_component_phase_id
           FROM maintenance.phase_time_logs
           WHERE operator_id = ? AND ended_at IS NULL AND is_active = 1""",
        [operator_id]
    )

    chr_rate = _get_chr_for_operator(db, operator_id)
    # Snapshot tarifa máquina: capturado en check-in para inmutabilidad financiera (Migración 21)
    machine_rate, machine_pct = _get_machine_rate_for_phase(db, str(phase["phase_type_id"]))

    with db.transaction() as tx:
        # Cerrar sesión activa previa (fichaje corrido) con 1 segundo de desfase
        if active:
            prev_id = active[0]["id"]
            tx.execute(
                """UPDATE maintenance.phase_time_logs
                   SET ended_at = DATEADD(SECOND, -1, SYSDATETIME()),
                       duration_minutes = CAST(
                           DATEDIFF(SECOND, started_at, DATEADD(SECOND, -1, SYSDATETIME())) / 60.0
                       AS DECIMAL(10,4)),
                       labor_cost_eur = CAST(
                           DATEDIFF(SECOND, started_at, DATEADD(SECOND, -1, SYSDATETIME()))
                           / 3600.0 * chr_snapshot_eur_hour
                       AS DECIMAL(18,4)),
                       checkout_reason = 'normal',
                       modified_at = SYSDATETIME(), modified_by = ?
                   WHERE id = ?""",
                [operator_id, prev_id]
            )

        # Insertar nueva sesión con snapshots de CHR, tarifa máquina, formación, version instruccion (V362) y phase_segment_type (V362)
        tx.execute(
            """INSERT INTO maintenance.phase_time_logs
               (of_component_phase_id, operator_id, chr_snapshot_eur_hour,
                machine_rate_snapshot_eur_hour, machine_time_pct_snapshot,
                is_training_session,
                work_instruction_version_id,
                phase_segment_type,
                company_id, created_by)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
            [str(phase_id), operator_id, chr_rate,
             machine_rate, machine_pct,
             1 if is_training else 0,
             wiv_id,
             phase_segment_type,
             company_id, operator_id]
        )

        # Si la fase estaba pending → in_progress
        if phase["status"] == "pending":
            tx.execute(
                """UPDATE maintenance.of_component_phases
                   SET status = 'in_progress', started_at = SYSDATETIME(),
                       operator_id = ?, modified_at = SYSDATETIME(), modified_by = ?
                   WHERE id = ?""",
                [operator_id, operator_id, str(phase_id)]
            )

    logger.info("Checkin: operator=%s phase=%s chr=%.4f machine_rate=%.4f pct=%.1f training=%s",
                operator_id, phase_id, chr_rate, machine_rate, machine_pct, is_training)
    return {
        "message": "Fichaje de entrada registrado",
        "phase_id": str(phase_id),
        "chr_rate": chr_rate,
        "machine_rate_snapshot": machine_rate,
        "machine_time_pct_snapshot": machine_pct,
        "closed_previous": bool(active),
        "work_instruction_version_id": wiv_id,
        "phase_segment_type": phase_segment_type,
    }


@router.post("/phases/time-logs/{log_id}/dispute")
@catch_api_errors
def dispute_phase_time_log(
    log_id: UUID,
    data: PhaseDisputeRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """V362 (GAP-H6 / Exp.32): operario disputa los datos registrados de su sesion.
    Marca is_disputed=1 + dispute_reason + disputed_at + disputed_by.
    El CHECK constraint CK_ptl_dispute_coherence garantiza coherencia.
    Solo el operario propietario o un supervisor (security_level >=3) puede disputar."""
    operator_id = current_user["staff_id"]
    log = db.execute_query(
        """SELECT id, operator_id, ended_at, is_disputed
           FROM maintenance.phase_time_logs WHERE id = ? AND is_active = 1""",
        [str(log_id)]
    )
    if not log:
        raise HTTPException(404, "phase_time_log no encontrado")
    row = log[0]
    if str(row["operator_id"]) != str(operator_id) and current_user.get("security_level", 0) < 3:
        raise HTTPException(403, "Solo el operario propietario o un supervisor puede disputar")
    if row["is_disputed"]:
        raise HTTPException(409, "Esta sesion ya esta disputada. Para modificar la disputa, contacta supervisor.")

    if str(log_id) != str(data.log_id):
        raise HTTPException(400, "log_id de la URL no coincide con el del body")

    with db.transaction() as tx:
        tx.execute(
            """UPDATE maintenance.phase_time_logs
               SET is_disputed = 1,
                   dispute_reason = ?,
                   disputed_at = SYSDATETIME(),
                   disputed_by = ?,
                   modified_at = SYSDATETIME(),
                   modified_by = ?
               WHERE id = ? AND is_disputed = 0""",
            [data.dispute_reason, operator_id, operator_id, str(log_id)]
        )
        if tx.rowcount != 1:
            raise HTTPException(409, "No se pudo registrar la disputa (race condition o estado inesperado)")

    logger.info("Phase time log disputed: log=%s by operator=%s reason=%r", log_id, operator_id, data.dispute_reason)
    return {"message": "Disputa registrada", "log_id": str(log_id), "disputed_by": operator_id}


@router.post("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/checkout")
@catch_api_errors
def checkout_phase(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    data: CheckoutRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Fichar salida de una fase.
    Si phase_completed=true: calcula y persiste todos los costes en of_component_phases.
    checkout_reason: motivo de cierre (normal/end_of_shift/maintenance_pause/machine_issue/other)."""
    phase = _get_of_phase_or_404(db, phase_id, line_id, of_id)
    operator_id = current_user["staff_id"]
    phase_id_str = str(phase_id)

    # Validar checkout_reason contra valores permitidos
    reason = data.checkout_reason or 'normal'
    if reason not in CHECKOUT_REASONS:
        raise HTTPException(
            400,
            f"checkout_reason inválido: '{reason}'. "
            f"Valores permitidos: {sorted(CHECKOUT_REASONS)}"
        )

    # V362 (cierre GAP-H5): si la razon implica interrupcion no normal, exigir interruption_type estructurado.
    requires_interruption = reason in ('machine_issue', 'maintenance_pause')
    if requires_interruption and not data.interruption_type:
        raise HTTPException(
            400,
            f"checkout_reason='{reason}' requiere interruption_type estructurado. "
            f"Valores: maintenance_unplanned, maintenance_planned, tooling_change, "
            f"material_shortage, quality_issue, machine_breakdown, operator_break, "
            f"shift_change, meeting, training, safety_incident, changeover, other."
        )

    # Buscar sesión activa del operario EN ESTA FASE
    active = db.execute_query(
        """SELECT id, started_at, chr_snapshot_eur_hour
           FROM maintenance.phase_time_logs
           WHERE operator_id = ? AND of_component_phase_id = ?
             AND ended_at IS NULL AND is_active = 1""",
        [operator_id, phase_id_str]
    )
    if not active:
        raise HTTPException(400, "No hay fichaje de entrada activo en esta fase para este operario")

    session_id = active[0]["id"]

    with db.transaction() as tx:
        # Cerrar sesión con motivo de checkout + V362 (parts_produced, parts_scrap, interruption_type).
        tx.execute(
            """UPDATE maintenance.phase_time_logs
               SET ended_at = SYSDATETIME(),
                   duration_minutes = CAST(
                       DATEDIFF(SECOND, started_at, SYSDATETIME()) / 60.0
                   AS DECIMAL(10,4)),
                   labor_cost_eur = CAST(
                       DATEDIFF(SECOND, started_at, SYSDATETIME())
                       / 3600.0 * chr_snapshot_eur_hour
                   AS DECIMAL(18,4)),
                   checkout_reason = ?,
                   notes = ISNULL(?, notes),
                   parts_produced_count = ISNULL(?, parts_produced_count),
                   parts_scrap_count    = ISNULL(?, parts_scrap_count),
                   interruption_type    = ISNULL(?, interruption_type),
                   modified_at = SYSDATETIME(), modified_by = ?
               WHERE id = ? AND ended_at IS NULL""",
            [reason, data.notes,
             data.parts_produced_count, data.parts_scrap_count, data.interruption_type,
             operator_id, session_id]
        )
        # Verificar que el UPDATE afectó exactamente 1 fila.
        # Si rowcount=0, la sesión fue cerrada concurrentemente (race condition o
        # job de limpieza). Lanzar 409 para que el cliente reintente o informe.
        if tx.rowcount == 0:
            raise HTTPException(
                409,
                "La sesión ya fue cerrada por otro proceso. Recarga y verifica el estado de la fase."
            )

        if data.phase_completed:
            # Suma total MO de todos los time_logs de esta fase
            tx.execute(
                """SELECT ISNULL(SUM(labor_cost_eur), 0) AS total_labor
                   FROM maintenance.phase_time_logs
                   WHERE of_component_phase_id = ? AND is_active = 1""",
                [phase_id_str]
            )
            row = tx.fetchone()
            total_labor = float(row[0]) if row else 0.0

            # Calcular total minutos trabajados (para machine_cost)
            tx.execute(
                """SELECT ISNULL(SUM(duration_minutes), 0) AS total_minutes
                   FROM maintenance.phase_time_logs
                   WHERE of_component_phase_id = ? AND is_active = 1""",
                [phase_id_str]
            )
            row2 = tx.fetchone()
            total_minutes = float(row2[0]) if row2 else 0.0

            # Coste máquina usando snapshots inmutables de cada sesión (Migración 21).
            # Calcula SUM(duración_sesión_h × tarifa_snapshot × pct_snapshot/100)
            # para garantizar que cambios futuros en tarifas no afecten OFs ya cerradas.
            tx.execute(
                """SELECT ISNULL(SUM(
                       (duration_minutes / 60.0)
                       * machine_rate_snapshot_eur_hour
                       * (machine_time_pct_snapshot / 100.0)
                   ), 0) AS machine_cost
                   FROM maintenance.phase_time_logs
                   WHERE of_component_phase_id = ? AND is_active = 1
                     AND duration_minutes IS NOT NULL""",
                [phase_id_str]
            )
            row3 = tx.fetchone()
            machine_cost = float(row3[0]) if row3 else 0.0

            # Suma consumibles
            tx.execute(
                """SELECT ISNULL(SUM(total_cost_eur), 0) AS total_cons
                   FROM maintenance.phase_consumables
                   WHERE of_component_phase_id = ? AND is_active = 1""",
                [phase_id_str]
            )
            row4 = tx.fetchone()
            consumables_cost = float(row4[0]) if row4 else 0.0

            total_cost = total_labor + machine_cost + consumables_cost

            # Persistir costes + completar fase
            tx.execute(
                """UPDATE maintenance.of_component_phases
                   SET status = 'completed',
                       actual_minutes = ?,
                       completed_at = SYSDATETIME(),
                       labor_cost_eur = ?,
                       machine_cost_eur = ?,
                       consumables_cost_eur = ?,
                       total_cost_eur = ?,
                       notes = ISNULL(?, notes),
                       modified_at = SYSDATETIME(), modified_by = ?
                   WHERE id = ?""",
                [int(total_minutes), total_labor, machine_cost, consumables_cost,
                 total_cost, data.notes, operator_id, phase_id_str]
            )

            # Quality flag generation (Migración 23)
            qf_created = []
            try:
                qf_created = generate_quality_flags(tx, phase_id_str, operator_id)
                if qf_created:
                    logger.info("Quality flags generated for phase=%s: %s", phase_id_str, qf_created)
            except Exception as qf_err:
                logger.warning("Error generating quality flags (non-blocking): %s", qf_err)

            logger.info(
                "Checkout+complete: phase=%s labor=%.2f machine=%.2f consumables=%.2f total=%.2f",
                phase_id_str, total_labor, machine_cost, consumables_cost, total_cost
            )
            return {
                "message": "Fichaje de salida y fase completada",
                "phase_completed": True,
                "labor_cost_eur": round(total_labor, 4),
                "machine_cost_eur": round(machine_cost, 4),
                "consumables_cost_eur": round(consumables_cost, 4),
                "total_cost_eur": round(total_cost, 4),
                "quality_flags": qf_created,
            }

    logger.info("Checkout: operator=%s phase=%s reason=%s", operator_id, phase_id_str, reason)
    return {"message": "Fichaje de salida registrado", "phase_completed": False, "checkout_reason": reason}


@router.get("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/time-logs")
@catch_api_errors
def list_phase_time_logs(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar fichajes (time logs) de una fase."""
    _get_of_phase_or_404(db, phase_id, line_id, of_id)
    return db.execute_query(
        """SELECT ptl.id, ptl.operator_id,
                  ISNULL(s.first_name, '') + ' ' + ISNULL(s.last_name, '') AS operator_name,
                  ptl.started_at, ptl.ended_at,
                  ptl.duration_minutes, ptl.chr_snapshot_eur_hour, ptl.labor_cost_eur,
                  ptl.machine_rate_snapshot_eur_hour, ptl.machine_time_pct_snapshot,
                  ptl.checkout_reason, ptl.is_training_session,
                  ptl.notes,
                  CASE WHEN ptl.ended_at IS NULL THEN 1 ELSE 0 END AS is_active_session
           FROM maintenance.phase_time_logs ptl
           JOIN box00_adn.staff s ON s.id = ptl.operator_id
           WHERE ptl.of_component_phase_id = ? AND ptl.is_active = 1
           ORDER BY ptl.started_at DESC""",
        [str(phase_id)]
    )


# ── Consumibles ──────────────────────────────────────────────────────────────

@router.post("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/consumables",
             status_code=201)
@catch_api_errors
def add_consumable(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    data: ConsumableCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Añadir consumible a una fase."""
    phase = _get_of_phase_or_404(db, phase_id, line_id, of_id)
    if phase["status"] in ("completed", "skipped"):
        raise HTTPException(400, f"No se pueden añadir consumibles a una fase '{phase['status']}'")

    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, total_cost_eur DECIMAL(18,2));
           INSERT INTO maintenance.phase_consumables
           (of_component_phase_id, description, quantity, unit_cost_eur, company_id, created_by)
           OUTPUT INSERTED.id, INSERTED.total_cost_eur INTO @tmp
           VALUES (?, ?, ?, ?, ?, ?);
           SELECT id, total_cost_eur FROM @tmp;""",
        [str(phase_id), data.description, data.quantity, data.unit_cost_eur,
         phase["company_id"], current_user["staff_id"]]
    )
    return {"id": result[0]["id"], "total_cost_eur": float(result[0]["total_cost_eur"])}


@router.put("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/consumables/{consumable_id}")
@catch_api_errors
def update_consumable(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    consumable_id: UUID,
    data: ConsumableUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar consumible."""
    _get_of_phase_or_404(db, phase_id, line_id, of_id)
    existing = db.execute_query(
        "SELECT id FROM maintenance.phase_consumables WHERE id = ? AND of_component_phase_id = ? AND is_active = 1",
        [str(consumable_id), str(phase_id)]
    )
    if not existing:
        raise HTTPException(404, "Consumible no encontrado")

    updates = []
    params = []
    if data.description is not None:
        updates.append("description = ?"); params.append(data.description)
    if data.quantity is not None:
        updates.append("quantity = ?"); params.append(data.quantity)
    if data.unit_cost_eur is not None:
        updates.append("unit_cost_eur = ?"); params.append(data.unit_cost_eur)
    if not updates:
        raise HTTPException(400, "Sin campos para actualizar")

    params.append(str(consumable_id))
    db.execute_non_query(
        f"UPDATE maintenance.phase_consumables SET {', '.join(updates)} WHERE id = ?",
        params
    )
    return {"message": "Consumible actualizado"}


@router.delete("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/consumables/{consumable_id}")
@catch_api_errors
def delete_consumable(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    consumable_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Eliminar consumible (soft-delete)."""
    _get_of_phase_or_404(db, phase_id, line_id, of_id)
    db.execute_non_query(
        "UPDATE maintenance.phase_consumables SET is_active = 0 WHERE id = ? AND of_component_phase_id = ?",
        [str(consumable_id), str(phase_id)]
    )
    return {"message": "Consumible eliminado"}


@router.get("/manufacturing-orders/{of_id}/components/{line_id}/phases/{phase_id}/consumables")
@catch_api_errors
def list_consumables(
    of_id: UUID,
    line_id: UUID,
    phase_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar consumibles de una fase."""
    _get_of_phase_or_404(db, phase_id, line_id, of_id)
    return db.execute_query(
        """SELECT id, description, quantity, unit_cost_eur, total_cost_eur, created_at
           FROM maintenance.phase_consumables
           WHERE of_component_phase_id = ? AND is_active = 1
           ORDER BY created_at""",
        [str(phase_id)]
    )


# ── Desglose de costes por OF ─────────────────────────────────────────────────

@router.get("/manufacturing-orders/{of_id}/cost-breakdown")
@catch_api_errors
def get_cost_breakdown(
    of_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Desglose completo de costes por fase para una OF.
    Incluye costes persistidos (fases completadas) y costes en curso
    (sesiones y consumibles aún abiertos)."""
    # Verificar OF existe + RLS
    rls_sql, rls_params = rls_company_filter(current_user, "")
    of_row = db.execute_query(
        f"SELECT id, of_number, company_id FROM maintenance.manufacturing_orders WHERE id = ? AND is_active = 1 AND {rls_sql}",
        [str(of_id)] + rls_params,
    )
    if not of_row:
        raise HTTPException(404, "OF no encontrada")

    phases_data = db.execute_query(
        """SELECT v.*
           FROM maintenance.v_phase_cost_summary v
           WHERE v.of_id = ?
           AND {rls_sql}
           ORDER BY v.position_code, v.revision_code, v.sequence_order""",
        [str(of_id)]
    )

    # Totales globales
    total_labor = sum(float(p.get("labor_cost_eur") or 0) for p in phases_data)
    total_machine = sum(float(p.get("machine_cost_eur") or 0) for p in phases_data)
    total_consumables = sum(float(p.get("consumables_cost_eur") or 0) for p in phases_data)
    total_subcontract = sum(float(p.get("subcontract_cost") or 0) for p in phases_data)
    # Costes en curso (sesiones abiertas)
    total_labor_live = sum(float(p.get("labor_cost_logged_eur") or 0) for p in phases_data)
    total_consumables_live = sum(float(p.get("consumables_logged_eur") or 0) for p in phases_data)

    return {
        "of_id": str(of_id),
        "of_number": of_row[0]["of_number"],
        "phases": phases_data,
        "totals": {
            "labor_cost_eur": round(total_labor, 2),
            "machine_cost_eur": round(total_machine, 2),
            "consumables_cost_eur": round(total_consumables, 2),
            "subcontract_cost_eur": round(total_subcontract, 2),
            "total_cost_eur": round(total_labor + total_machine + total_consumables + total_subcontract, 2),
            # En curso (sesiones abiertas, no cerradas aún)
            "labor_in_progress_eur": round(total_labor_live, 2),
            "consumables_in_progress_eur": round(total_consumables_live, 2),
        },
    }
