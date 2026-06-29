"""Rutas API para Plantillas de Mecanizado - PaverBD
Migration 104 REDESIGN: 2-table structure (header + phases) by component CATEGORY.
17 templates: 12 fabrication + 5 repair/sharpening.
Metrology always mandatory + non-deletable.
"""
import logging
from typing import Optional, List
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Pydantic models ──────────────────────────────────────────────

class PhaseCreate(BaseModel):
    phase_name: str = Field(..., max_length=200)
    phase_type: str = Field(..., max_length=30)
    phase_order: int
    machine_category: Optional[str] = None
    estimated_minutes: int = 0
    is_subcontracted: bool = False
    is_mandatory: bool = False
    is_non_deletable: bool = False
    notes: Optional[str] = None

class PhaseUpdate(BaseModel):
    phase_name: Optional[str] = None
    phase_type: Optional[str] = None
    phase_order: Optional[int] = None
    machine_category: Optional[str] = None
    estimated_minutes: Optional[int] = None
    is_subcontracted: Optional[bool] = None
    is_mandatory: Optional[bool] = None
    is_non_deletable: Optional[bool] = None
    notes: Optional[str] = None

class TemplateCreate(BaseModel):
    template_code: str = Field(..., max_length=30)
    template_name: str = Field(..., max_length=200)
    component_category: str = Field(..., max_length=50)
    description: Optional[str] = None
    phases: Optional[List[PhaseCreate]] = None

class TemplateUpdate(BaseModel):
    template_name: Optional[str] = None
    component_category: Optional[str] = None
    description: Optional[str] = None

# ── GET /templates ──────────────────────────────────────────────

@router.get("/templates")
@catch_api_errors
def list_templates(
    category: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "t.")
    f"""Lista todas las plantillas de mecanizado con resumen de fases."""
    sql = f"""
        SELECT t.id, t.template_code, t.template_name, t.component_category,
               t.description, t.is_active,
               COUNT(p.id) AS total_phases,
               ISNULL(SUM(p.estimated_minutes), 0) AS total_minutes,
               ISNULL(SUM(CASE WHEN p.is_mandatory = 1 THEN 1 ELSE 0 END), 0) AS mandatory_phases,
               ISNULL(SUM(CASE WHEN p.is_subcontracted = 1 THEN 1 ELSE 0 END), 0) AS subcontracted_phases
        FROM engineering.machining_templates t
        LEFT JOIN engineering.machining_template_phases p ON p.template_id = t.id AND p.is_active = 1
        WHERE t.is_active = 1
    AND {rls_sql}
    """
    params = []
    if category:
        sql += " AND t.component_category = ?"
        params.append(category)
    sql += " GROUP BY t.id, t.template_code, t.template_name, t.component_category, t.description, t.is_active"
    sql += " ORDER BY t.template_name"
    return db.execute_query(sql, params)

# ── GET /templates/{id} ────────────────────────────────────────

@router.get("/templates/{template_id}")
@catch_api_errors
def get_template(
    template_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Obtiene una plantilla con todas sus fases."""
    tmpl = db.execute_query(
        """SELECT id, template_code, template_name, component_category, description,
               is_active, created_at, modified_at, company_id
        FROM engineering.machining_templates WHERE id = ? AND is_active = 1""",
        [str(template_id)],
    )
    if not tmpl:
        raise HTTPException(status_code=404, detail="Plantilla no encontrada")
    phases = db.execute_query("""
        SELECT id, phase_order, phase_name, phase_type, machine_category,
               estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable,
               notes, is_active
        FROM engineering.machining_template_phases
        WHERE template_id = ? AND is_active = 1
        AND """ + rls_sql + """
        ORDER BY phase_order
    """, [str(template_id)] + rls_params)
    result = dict(tmpl[0])
    result["phases"] = phases
    return result

# ── POST /templates ─────────────────────────────────────────────

@router.post("/templates", status_code=201)
@catch_api_errors
def create_template(
    data: TemplateCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crea una nueva plantilla de mecanizado."""
    existing = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.machining_templates WHERE template_code = ? AND is_active = 1",
        [data.template_code],
    )
    if existing and existing > 0:
        raise HTTPException(status_code=409, detail=f"Ya existe plantilla con código {data.template_code}")

    db.execute_non_query("""
        INSERT INTO engineering.machining_templates (template_code, template_name, component_category, description)
        VALUES (?, ?, ?, ?)
    """, [data.template_code, data.template_name, data.component_category, data.description])

    new_id = db.execute_scalar(
        "SELECT id FROM engineering.machining_templates WHERE template_code = ?",
        [data.template_code],
    )

    if data.phases:
        import json as _json
        phases_payload = _json.dumps([
            {
                "template_id": str(new_id),
                "phase_order": ph.phase_order,
                "phase_name": ph.phase_name,
                "phase_type": ph.phase_type,
                "machine_category": ph.machine_category,
                "estimated_minutes": ph.estimated_minutes,
                "is_subcontracted": ph.is_subcontracted,
                "is_mandatory": ph.is_mandatory,
                "is_non_deletable": ph.is_non_deletable,
                "notes": ph.notes,
            }
            for ph in data.phases
        ])
        db.execute_non_query("""
            INSERT INTO engineering.machining_template_phases
              (template_id, phase_order, phase_name, phase_type, machine_category,
               estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable, notes)
            SELECT
                CAST(j.template_id AS UNIQUEIDENTIFIER),
                j.phase_order, j.phase_name, j.phase_type, j.machine_category,
                j.estimated_minutes, j.is_subcontracted, j.is_mandatory,
                j.is_non_deletable, j.notes
            FROM OPENJSON(?) WITH (
                template_id     NVARCHAR(50)  '$.template_id',
                phase_order     INT           '$.phase_order',
                phase_name      NVARCHAR(200) '$.phase_name',
                phase_type      NVARCHAR(30)  '$.phase_type',
                machine_category NVARCHAR(50) '$.machine_category',
                estimated_minutes INT         '$.estimated_minutes',
                is_subcontracted BIT          '$.is_subcontracted',
                is_mandatory    BIT           '$.is_mandatory',
                is_non_deletable BIT          '$.is_non_deletable',
                notes           NVARCHAR(MAX) '$.notes'
            ) j
        """, [phases_payload])

    return {"created": True, "id": str(new_id), "phases": len(data.phases or [])}

# ── PUT /templates/{id} ────────────────────────────────────────

@router.put("/templates/{template_id}")
@catch_api_errors
def update_template(
    template_id: UUID,
    data: TemplateUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualiza una plantilla (cabecera)."""
    updates = []
    params = []
    for field in ["template_name", "component_category", "description"]:
        val = getattr(data, field)
        if val is not None:
            updates.append(f"{field} = ?")
            params.append(val)
    if not updates:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")
    updates.append("modified_at = SYSUTCDATETIME()")
    params.append(str(template_id))
    db.execute_non_query(
        f"UPDATE engineering.machining_templates SET {', '.join(updates)} WHERE id = ?",
        params,
    )
    return {"updated": True}

# ── POST /templates/{id}/phases ─────────────────────────────────

@router.post("/templates/{template_id}/phases", status_code=201)
@catch_api_errors
def add_phase(
    template_id: UUID,
    data: PhaseCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Añade una fase a una plantilla."""
    tmpl = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.machining_templates WHERE id = ? AND is_active = 1",
        [str(template_id)],
    )
    if not tmpl:
        raise HTTPException(status_code=404, detail="Plantilla no encontrada")

    db.execute_non_query("""
        INSERT INTO engineering.machining_template_phases
          (template_id, phase_order, phase_name, phase_type, machine_category,
           estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable, notes)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, [
        str(template_id), data.phase_order, data.phase_name, data.phase_type,
        data.machine_category, data.estimated_minutes, data.is_subcontracted,
        data.is_mandatory, data.is_non_deletable, data.notes,
    ])
    return {"created": True}

# ── PUT /templates/phases/{phase_id} ───────────────────────────

@router.put("/templates/phases/{phase_id}")
@catch_api_errors
def update_phase(
    phase_id: UUID,
    data: PhaseUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualiza una fase de plantilla."""
    updates = []
    params = []
    for field in ["phase_name", "phase_type", "phase_order", "machine_category",
                   "estimated_minutes", "is_subcontracted", "is_mandatory",
                   "is_non_deletable", "notes"]:
        val = getattr(data, field)
        if val is not None:
            updates.append(f"{field} = ?")
            params.append(val)
    if not updates:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")
    params.append(str(phase_id))
    db.execute_non_query(
        f"UPDATE engineering.machining_template_phases SET {', '.join(updates)} WHERE id = ?",
        params,
    )
    return {"updated": True}

# ── DELETE /templates/phases/{phase_id} ─────────────────────────

@router.delete("/templates/phases/{phase_id}")
@catch_api_errors
def delete_phase(
    phase_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Soft-delete de una fase. No permite eliminar fases is_non_deletable."""
    phase = db.execute_query(
        "SELECT is_non_deletable, is_mandatory FROM engineering.machining_template_phases WHERE id = ?",
        [str(phase_id)],
    )
    if not phase:
        raise HTTPException(status_code=404, detail="Fase no encontrada")
    if phase[0].get("is_non_deletable"):
        raise HTTPException(status_code=403, detail="Esta fase no se puede eliminar (metrología obligatoria)")
    db.execute_non_query(
        "UPDATE engineering.machining_template_phases SET is_active = 0 WHERE id = ?",
        [str(phase_id)],
    )
    return {"deleted": True}

# ── POST /templates/{id}/duplicate ──────────────────────────────

@router.post("/templates/{template_id}/duplicate", status_code=201)
@catch_api_errors
def duplicate_template(
    template_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Duplica una plantilla completa con todas sus fases."""
    tmpl = db.execute_query(
        """SELECT id, template_code, template_name, component_category, description,
               is_active, created_at, modified_at, company_id
        FROM engineering.machining_templates WHERE id = ? AND is_active = 1""",
        [str(template_id)],
    )
    if not tmpl:
        raise HTTPException(status_code=404, detail="Plantilla no encontrada")
    t = tmpl[0]
    new_code = f"{t['template_code']}-COPY"
    # Ensure unique code
    counter = 1
    while True:
        existing = db.execute_scalar(
            "SELECT COUNT(*) FROM engineering.machining_templates WHERE template_code = ?",
            [new_code],
        )
        if not existing or existing == 0:
            break
        counter += 1
        new_code = f"{t['template_code']}-COPY{counter}"

    db.execute_non_query("""
        INSERT INTO engineering.machining_templates (template_code, template_name, component_category, description)
        VALUES (?, ?, ?, ?)
    """, [new_code, f"{t['template_name']} (copia)", t["component_category"], t.get("description")])

    new_id = db.execute_scalar(
        "SELECT id FROM engineering.machining_templates WHERE template_code = ?",
        [new_code],
    )

    phases = db.execute_query("""
        SELECT phase_order, phase_name, phase_type, machine_category,
               estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable, notes
        FROM engineering.machining_template_phases
        WHERE template_id = ? AND is_active = 1
        ORDER BY phase_order
    """, [str(template_id)])

    if phases:
        import json as _json
        dup_payload = _json.dumps([
            {
                "template_id": str(new_id),
                "phase_order": ph["phase_order"],
                "phase_name": ph["phase_name"],
                "phase_type": ph["phase_type"],
                "machine_category": ph.get("machine_category"),
                "estimated_minutes": ph["estimated_minutes"],
                "is_subcontracted": ph["is_subcontracted"],
                "is_mandatory": ph["is_mandatory"],
                "is_non_deletable": ph["is_non_deletable"],
                "notes": ph.get("notes"),
            }
            for ph in phases
        ])
        db.execute_non_query("""
            INSERT INTO engineering.machining_template_phases
              (template_id, phase_order, phase_name, phase_type, machine_category,
               estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable, notes)
            SELECT
                CAST(j.template_id AS UNIQUEIDENTIFIER),
                j.phase_order, j.phase_name, j.phase_type, j.machine_category,
                j.estimated_minutes, j.is_subcontracted, j.is_mandatory,
                j.is_non_deletable, j.notes
            FROM OPENJSON(?) WITH (
                template_id     NVARCHAR(50)  '$.template_id',
                phase_order     INT           '$.phase_order',
                phase_name      NVARCHAR(200) '$.phase_name',
                phase_type      NVARCHAR(30)  '$.phase_type',
                machine_category NVARCHAR(50) '$.machine_category',
                estimated_minutes INT         '$.estimated_minutes',
                is_subcontracted BIT          '$.is_subcontracted',
                is_mandatory    BIT           '$.is_mandatory',
                is_non_deletable BIT          '$.is_non_deletable',
                notes           NVARCHAR(MAX) '$.notes'
            ) j
        """, [dup_payload])

    return {"created": True, "id": str(new_id), "template_code": new_code, "phases": len(phases)}

# ── GET /templates/by-category/{category} ───────────────────────

@router.get("/templates/by-category/{category}")
@catch_api_errors
def get_by_category(
    category: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Obtiene la plantilla + fases para una categoría de componente."""
    tmpl = db.execute_query(
        """SELECT id, template_code, template_name, component_category, description,
               is_active, created_at, modified_at, company_id
        FROM engineering.machining_templates WHERE component_category = ? AND is_active = 1""",
        [category],
    )
    if not tmpl:
        raise HTTPException(status_code=404, detail=f"No hay plantilla para categoría '{category}'")
    t = tmpl[0]
    phases = db.execute_query("""
        SELECT id, phase_order, phase_name, phase_type, machine_category,
               estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable, notes
        FROM engineering.machining_template_phases
        WHERE template_id = ? AND is_active = 1
        AND """ + rls_sql + """
        ORDER BY phase_order
    """, [str(t["id"])] + rls_params)
    result = dict(t)
    result["phases"] = phases
    return result

# ── POST /templates/apply-to-wo/{wo_id} ─────────────────────────

@router.post("/templates/apply-to-wo/{wo_id}")
@catch_api_errors
def apply_to_work_order(
    wo_id: UUID,
    template_id: Optional[UUID] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Aplica las fases de una plantilla a una orden de trabajo.
    Si no se indica template_id, busca por la categoría del componente de la OT."""
    # Get WO info
    wo = db.execute_query("""
        SELECT w.id, w.component_def_id, cd.component_category
        FROM maintenance.work_orders w
        LEFT JOIN engineering.component_definitions cd ON cd.id = w.component_def_id
        WHERE w.id = ?
    """, [str(wo_id)])
    if not wo:
        raise HTTPException(status_code=404, detail="Orden de trabajo no encontrada")

    # Find template
    if template_id:
        tmpl = db.execute_query(
            "SELECT id FROM engineering.machining_templates WHERE id = ? AND is_active = 1",
            [str(template_id)],
        )
        if not tmpl:
            raise HTTPException(status_code=404, detail="Plantilla no encontrada")
        tid = str(tmpl[0]["id"])
    else:
        cat = wo[0].get("component_category")
        if not cat:
            raise HTTPException(status_code=400, detail="La OT no tiene categoría de componente definida")
        tmpl = db.execute_query(
            "SELECT id FROM engineering.machining_templates WHERE component_category = ? AND is_active = 1",
            [cat],
        )
        if not tmpl:
            raise HTTPException(status_code=404, detail=f"No hay plantilla para categoría '{cat}'")
        tid = str(tmpl[0]["id"])

    # Get template phases
    phases = db.execute_query("""
        SELECT phase_order, phase_name, phase_type, machine_category,
               estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable, notes
        FROM engineering.machining_template_phases
        WHERE template_id = ? AND is_active = 1
        ORDER BY phase_order
    """, [tid])

    if not phases:
        raise HTTPException(status_code=400, detail="La plantilla no tiene fases activas")

    # Create work_order_operations
    created = 0
    user_id = current_user.get("staff_id") or current_user.get("user_id")
    for ph in phases:
        db.execute_non_query("""
            INSERT INTO maintenance.work_order_operations
              (work_order_id, sequence_order, operation_name, estimated_minutes,
               is_external, proposed_by_system, status, notes, created_by)
            VALUES (?, ?, ?, ?, ?, 1, 'pending', ?, ?)
        """, [
            str(wo_id), ph["phase_order"], ph["phase_name"],
            ph["estimated_minutes"], ph["is_subcontracted"],
            ph.get("notes"), str(user_id) if user_id else None,
        ])
        created += 1

    return {"applied": True, "operations_created": created, "work_order_id": str(wo_id)}

# ── GET /categories ─────────────────────────────────────────────

@router.get("/categories")
@catch_api_errors
def list_categories(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista las categorías de componente que tienen plantilla."""
    return db.execute_query("""
        SELECT DISTINCT t.component_category,
               t.template_name,
               t.template_code,
               t.id as template_id
        FROM engineering.machining_templates t
        WHERE t.is_active = 1
        ORDER BY t.template_name
    """)

# ── GET /phase-types ────────────────────────────────────────────

@router.get("/phase-types")
@catch_api_errors
def list_phase_types(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista tipos de fase válidos para el CHECK constraint."""
    return [
        {"code": "corte_material", "name": "Corte de material"},
        {"code": "desbaste_cnc", "name": "Desbaste CNC"},
        {"code": "acabado_cnc", "name": "Acabado CNC"},
        {"code": "edm_penetracion", "name": "EDM penetración"},
        {"code": "edm_hilo", "name": "EDM hilo"},
        {"code": "rectificado_plano", "name": "Rectificado plano"},
        {"code": "rectificado_perfil", "name": "Rectificado perfil"},
        {"code": "rectificado_cilindrico", "name": "Rectificado cilíndrico"},
        {"code": "tratamiento_termico", "name": "Tratamiento térmico"},
        {"code": "recubrimiento", "name": "Recubrimiento"},
        {"code": "ajuste_manual", "name": "Ajuste manual"},
        {"code": "pulido", "name": "Pulido"},
        {"code": "taladrado", "name": "Taladrado"},
        {"code": "fresado", "name": "Fresado"},
        {"code": "torneado", "name": "Torneado"},
        {"code": "soldadura", "name": "Soldadura"},
        {"code": "montaje", "name": "Montaje"},
        {"code": "metrologia", "name": "Metrología"},
        {"code": "desmontaje", "name": "Desmontaje"},
        {"code": "evaluacion", "name": "Evaluación"},
    ]
