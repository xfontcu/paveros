"""Rutas API para Integración VISI - PaverBD v27
Conexión CAD/CAM VISI: log de sincronización, plantillas CAM y ejecuciones.
Experto #33: 'Traducción CAD→BD sin errores.'
Experto #45: 'El mecanizador recibe plantilla perfecta.'"""
import hashlib
import json
import logging
import os
import shutil
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, List, Optional
from uuid import UUID, uuid4
from fastapi import APIRouter, BackgroundTasks, File, Form, HTTPException, Query, Depends, Request, UploadFile
from pydantic import BaseModel, Field
from app.config import settings
from app.database import Database, get_db
from app.api.error_handler_fixed import catch_api_errors
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.schemas.engineering import (
    SyncCreate, CamTemplateCreate, CamTemplateUpdate, CamExecuteRequest,
    PartAnalysisComponent, ImportAnalysisRequest, VisiImportAsyncRequest,
    ColorStandardCreate, ColorStandardUpdate, ColorAnalysisRequest,
    BridgeImportComponent, BridgeImportRequest, FullComponentData, FullImportRequest
)

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Constantes de validación ──────────────────────────────────────────────
_VALID_MACHINING_TYPES = {
    "acabado_preciso", "acabado_standard", "desbaste", "wire_edm",
    "rectificado", "rosca", "rosca_fina", "rosca_pulgada", "rosca_especial",
    "referencia", "libre",
}

_VALID_SYNC_TYPES = {
    "import_inicial", "cambio_detectado", "export_a_visi",
    "cam_generado", "sincronizacion_manual",
}
_VALID_SYNC_STATUSES = {"exitoso", "error", "parcial"}
_VALID_MACHINE_TYPES = {
    "cnc_fresa", "cnc_hilo", "cnc_penetracion", "rectificadora",
    "torno", "centro_mecanizado", "otro",
}
_VALID_MATERIAL_GROUPS = {
    "acero_herramienta", "acero_rapido", "carburo", "cobre",
    "aluminio", "acero_inoxidable", "fundicion", "otro",
}
_VALID_EXEC_STATUSES = {
    "pendiente", "ejecutando", "exitoso", "error", "pendiente_validacion", "validado",
}

# ── Schemas ───────────────────────────────────────────────────────────────
# All VISI schemas consolidated in app.schemas.engineering (Phase 0.6)

# ── Endpoints: Log de sincronización VISI ─────────────────────────────────

@router.get("/sync-log")
@catch_api_errors
def list_sync_log(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    die_id: Optional[UUID] = None,
    component_def_id: Optional[UUID] = None,
    sync_type: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar log de sincronizaciones VISI ↔ BD."""
    conditions = ["1=1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "vs.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if die_id:
        conditions.append("vs.die_id = ?")
        params.append(str(die_id))
    if component_def_id:
        conditions.append("vs.component_def_id = ?")
        params.append(str(component_def_id))
    if sync_type:
        if sync_type not in _VALID_SYNC_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo de sync no válido: {sync_type}")
        conditions.append("vs.sync_type = ?")
        params.append(sync_type)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT vs.id, vs.die_id, vs.component_def_id,
               vs.sync_type, vs.visi_file_path, vs.visi_file_hash,
               vs.visi_file_size, vs.version_before, vs.version_after,
               vs.changes_detected, vs.synced_by, vs.synced_at,
               vs.sync_status, vs.error_message,
               d.die_number,
               dc.position_code AS component_code
        FROM engineering.visi_sync_log vs
        LEFT JOIN engineering.dies d ON d.id = vs.die_id
        LEFT JOIN engineering.die_components dc ON dc.id = vs.component_def_id
        WHERE {where}
        ORDER BY vs.synced_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.post("/sync", status_code=201)
@catch_api_errors
def register_sync(
    data: SyncCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Registrar sincronización manual VISI → BD."""
    if data.sync_type not in _VALID_SYNC_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de sync no válido: {data.sync_type}")

    # Determinar estado según si hubo error
    sync_status = "error" if data.error_message else "exitoso"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.visi_sync_log
            (die_id, component_def_id, sync_type,
             visi_file_path, visi_file_hash, visi_file_size,
             version_before, version_after, changes_detected,
             synced_by, sync_status, error_message)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    params = [
        str(data.die_id) if data.die_id else None,
        str(data.component_def_id) if data.component_def_id else None,
        data.sync_type,
        data.visi_file_path, data.visi_file_hash, data.visi_file_size,
        data.version_before, data.version_after, data.changes_detected,
        current_user["staff_id"], sync_status, data.error_message,
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Sync VISI registrada: tipo=%s, hash=%s, status=%s por %s",
        data.sync_type, data.visi_file_hash[:16], sync_status, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "sync_status": sync_status, "message": "Sincronización registrada"}

# ── Endpoints: Plantillas CAM ─────────────────────────────────────────────

@router.get("/cam-templates")
@catch_api_errors
def list_cam_templates(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    machine_type: Optional[str] = None,
    material_group: Optional[str] = None,
    is_validated: Optional[bool] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar plantillas CAM con filtros."""
    conditions = ["ct.is_active = 1"]
    params = []

    if machine_type:
        if machine_type not in _VALID_MACHINE_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo de máquina no válido: {machine_type}")
        conditions.append("ct.machine_type = ?")
        params.append(machine_type)
    if material_group:
        if material_group not in _VALID_MATERIAL_GROUPS:
            raise HTTPException(status_code=400, detail=f"Grupo de material no válido: {material_group}")
        conditions.append("ct.material_group = ?")
        params.append(material_group)
    if is_validated is not None:
        conditions.append("ct.is_validated = ?")
        params.append(1 if is_validated else 0)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT ct.id, ct.template_code, ct.template_name, ct.description,
               ct.machine_type, ct.material_group,
               ct.visi_macro_path, ct.parameters_json,
               ct.is_validated, ct.validated_at,
               ct.created_at,
               CONCAT(sc.first_name, ' ', sc.last_name) AS creado_por,
               CONCAT(sv.first_name, ' ', sv.last_name) AS validado_por
        FROM engineering.cam_templates ct
        LEFT JOIN box00_adn.staff sc ON sc.id = ct.created_by
        LEFT JOIN box00_adn.staff sv ON sv.id = ct.validated_by
        WHERE {where}
        ORDER BY ct.template_code ASC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.post("/cam-templates", status_code=201)
@catch_api_errors
def create_cam_template(
    data: CamTemplateCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Crear nueva plantilla CAM."""
    if data.machine_type not in _VALID_MACHINE_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de máquina no válido: {data.machine_type}")
    if data.material_group not in _VALID_MATERIAL_GROUPS:
        raise HTTPException(status_code=400, detail=f"Grupo de material no válido: {data.material_group}")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.cam_templates
            (template_code, template_name, description,
             machine_type, material_group,
             visi_macro_path, parameters_json, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    params = [
        data.template_code, data.template_name, data.description,
        data.machine_type, data.material_group,
        data.visi_macro_path, data.parameters_json, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Plantilla CAM creada: %s '%s' por %s",
        data.template_code, data.template_name, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Plantilla CAM creada"}

@router.put("/cam-templates/{template_id}")
@catch_api_errors
def update_cam_template(
    template_id: UUID,
    data: CamTemplateUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Actualizar plantilla CAM."""
    # Verificar que existe
    existing = db.execute_query(
        "SELECT id FROM engineering.cam_templates WHERE id = ? AND is_active = 1",
        [str(template_id)]
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Plantilla CAM no encontrada")

    updates = []
    params = []

    if data.template_name is not None:
        updates.append("template_name = ?")
        params.append(data.template_name)
    if data.description is not None:
        updates.append("description = ?")
        params.append(data.description)
    if data.machine_type is not None:
        if data.machine_type not in _VALID_MACHINE_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo de máquina no válido: {data.machine_type}")
        updates.append("machine_type = ?")
        params.append(data.machine_type)
    if data.material_group is not None:
        if data.material_group not in _VALID_MATERIAL_GROUPS:
            raise HTTPException(status_code=400, detail=f"Grupo de material no válido: {data.material_group}")
        updates.append("material_group = ?")
        params.append(data.material_group)
    if data.visi_macro_path is not None:
        updates.append("visi_macro_path = ?")
        params.append(data.visi_macro_path)
    if data.parameters_json is not None:
        updates.append("parameters_json = ?")
        params.append(data.parameters_json)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(template_id))

    sql = f"UPDATE engineering.cam_templates SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Plantilla CAM %s actualizada por %s", template_id, current_user["staff_id"])
    return {"message": "Plantilla actualizada"}

@router.post("/cam-templates/{template_id}/validate")
@catch_api_errors
def validate_cam_template(
    template_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.approve")),
):
    """Validar plantilla CAM. Requiere permiso engineering.approve."""
    existing = db.execute_query(
        "SELECT id, is_validated FROM engineering.cam_templates WHERE id = ? AND is_active = 1",
        [str(template_id)]
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Plantilla CAM no encontrada")
    if existing[0]["is_validated"]:
        raise HTTPException(status_code=400, detail="La plantilla ya está validada")

    sql = """
        UPDATE engineering.cam_templates
        SET is_validated = 1, validated_by = ?, validated_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        current_user["staff_id"], current_user["staff_id"], str(template_id),
    ])
    logger.info("Plantilla CAM %s validada por %s", template_id, current_user["staff_id"])
    return {"message": "Plantilla validada"}

# ── Endpoints: Ejecuciones CAM ────────────────────────────────────────────

@router.post("/cam-execute", status_code=201)
@catch_api_errors
def execute_cam_template(
    data: CamExecuteRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Ejecutar plantilla CAM: genera programa CNC, vincula a OT si se proporciona."""
    # Verificar que el template existe y está validado
    template = db.execute_query(
        "SELECT id, is_validated, template_code FROM engineering.cam_templates WHERE id = ? AND is_active = 1",
        [str(data.template_id)]
    )
    if not template:
        raise HTTPException(status_code=404, detail="Plantilla CAM no encontrada")
    if not template[0]["is_validated"]:
        raise HTTPException(status_code=400, detail="La plantilla no está validada. Valídela antes de ejecutar.")

    # Determinar estado inicial
    status = "exitoso" if data.output_file_path else "pendiente"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.cam_executions
            (template_id, component_def_id, machine_id,
             output_file_path, execution_log, status,
             parameters_used, work_order_id, executed_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    params = [
        str(data.template_id), str(data.component_def_id),
        str(data.machine_id) if data.machine_id else None,
        data.output_file_path, data.execution_log, status,
        data.parameters_used,
        str(data.work_order_id) if data.work_order_id else None,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Ejecución CAM: template=%s, componente=%s, status=%s por %s",
        template[0]["template_code"], data.component_def_id, status, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "status": status, "message": "Ejecución CAM registrada"}

@router.get("/cam-executions")
@catch_api_errors
def list_cam_executions(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    template_id: Optional[UUID] = None,
    component_def_id: Optional[UUID] = None,
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar ejecuciones CAM."""
    conditions = ["1=1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ce.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if template_id:
        conditions.append("ce.template_id = ?")
        params.append(str(template_id))
    if component_def_id:
        conditions.append("ce.component_def_id = ?")
        params.append(str(component_def_id))
    if status:
        if status not in _VALID_EXEC_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no válido: {status}")
        conditions.append("ce.status = ?")
        params.append(status)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT ce.id, ce.template_id, ce.component_def_id, ce.machine_id,
               ce.output_file_path, ce.status, ce.parameters_used,
               ce.work_order_id, ce.executed_at,
               ce.validated_by, ce.validated_at,
               ct.template_code, ct.template_name,
               dc.position_code AS component_code,
               d.die_number,
               m.asset_code AS machine_code,
               CONCAT(se.first_name, ' ', se.last_name) AS ejecutado_por,
               CONCAT(sv.first_name, ' ', sv.last_name) AS validado_por_nombre
        FROM engineering.cam_executions ce
        JOIN engineering.cam_templates ct ON ct.id = ce.template_id
        JOIN engineering.die_components dc ON dc.id = ce.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN master.machines m ON m.id = ce.machine_id
        LEFT JOIN box00_adn.staff se ON se.id = ce.executed_by
        LEFT JOIN box00_adn.staff sv ON sv.id = ce.validated_by
        WHERE {where}
        ORDER BY ce.executed_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)

@router.post("/cam-executions/{exec_id}/validate")
@catch_api_errors
def validate_cam_execution(
    exec_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.approve")),
):
    """Validar programa CNC generado. Requiere permiso engineering.approve."""
    existing = db.execute_query(
        "SELECT id, status FROM engineering.cam_executions WHERE id = ?",
        [str(exec_id)]
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Ejecución CAM no encontrada")

    current_status = existing[0]["status"]
    if current_status == "validado":
        raise HTTPException(status_code=400, detail="La ejecución ya está validada")
    if current_status not in ("exitoso", "pendiente_validacion"):
        raise HTTPException(
            status_code=400,
            detail=f"Solo se pueden validar ejecuciones exitosas o pendientes de validación (actual: {current_status})",
        )

    sql = """
        UPDATE engineering.cam_executions
        SET status = 'validado', validated_by = ?, validated_at = SYSDATETIME()
        WHERE id = ?
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(exec_id)])
    logger.info("Ejecución CAM %s validada por %s", exec_id, current_user["staff_id"])
    return {"message": "Programa CNC validado", "status": "validado"}

# ── Endpoints: Import Analysis (VISI CSV + 3D → PaverBD) ─────────────────

@router.post("/import-analysis", status_code=201)
@catch_api_errors
def import_visi_analysis(
    data: ImportAnalysisRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Importa análisis de piezas desde macro VISI (CSV + 3D combinado)."""
    die_number = data.die_number
    components = data.components

    # Buscar die_id
    die = db.execute_query(
        "SELECT id FROM engineering.dies WHERE die_number = ?", [die_number]
    )
    if not die:
        raise HTTPException(status_code=404, detail=f"Troquel {die_number} no encontrado")
    die_id = str(die[0]["id"])

    import json as _json
    skipped = sum(1 for c in components if not c.position_code)
    work = [c for c in components if c.position_code]
    if not work:
        return {"imported": 0, "skipped": skipped, "die_number": die_number, "die_id": die_id, "message": "0 componentes importados"}

    positions = [c.position_code for c in work]
    ph = ",".join(["?"] * len(positions))
    existing_rows = db.execute_query(
        f"SELECT position_code, id FROM engineering.die_components WHERE die_id = ? AND position_code IN ({ph})",
        [die_id] + positions,
    )
    comp_def_by_position: dict[str, str] = {row["position_code"]: str(row["id"]) for row in existing_rows}

    new_comps = [c for c in work if c.position_code not in comp_def_by_position]
    if new_comps:
        new_payload = [
            {
                "die_id": die_id,
                "position_code": c.position_code,
                "revision_code": c.revision or "",
                "description": c.description or "",
                "nominal_length_mm": float(c.bbox_z_mm) if c.bbox_z_mm is not None else None,
                "quantity": c.quantity,
                "created_by": str(current_user["staff_id"]),
            }
            for c in new_comps
        ]
        inserted = db.execute_query(
            """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, position_code NVARCHAR(50));
               INSERT INTO engineering.die_components
                   (die_id, position_code, revision_code, component_category, description,
                    nominal_length_mm, material_id, quantity, created_by)
               OUTPUT INSERTED.id, INSERTED.position_code INTO @tmp
               SELECT
                   CAST(j.die_id AS UNIQUEIDENTIFIER),
                   j.position_code,
                   j.revision_code,
                   'otro',
                   j.description,
                   j.nominal_length_mm,
                   NULL,
                   j.quantity,
                   CAST(j.created_by AS UNIQUEIDENTIFIER)
               FROM OPENJSON(?) WITH (
                   die_id            NVARCHAR(50)  '$.die_id',
                   position_code     NVARCHAR(100) '$.position_code',
                   revision_code     NVARCHAR(50)  '$.revision_code',
                   description       NVARCHAR(MAX) '$.description',
                   nominal_length_mm DECIMAL(18,4) '$.nominal_length_mm',
                   quantity          INT           '$.quantity',
                   created_by        NVARCHAR(50)  '$.created_by'
               ) j;
               SELECT id, position_code FROM @tmp;""",
            [_json.dumps(new_payload)],
        )
        for row in inserted:
            comp_def_by_position[row["position_code"]] = str(row["id"])

    comp_def_ids = list(set(comp_def_by_position.values()))
    if comp_def_ids:
        ph_ids = ",".join(["?"] * len(comp_def_ids))
        db.execute_non_query(
            f"UPDATE engineering.part_analysis SET is_active = 0 WHERE die_id = ? AND component_def_id IN ({ph_ids})",
            [die_id] + comp_def_ids,
        )

    analysis_payload = [
        {
            "component_def_id": comp_def_by_position[c.position_code],
            "die_id": die_id,
            "bbox_x_mm": float(c.bbox_x_mm) if c.bbox_x_mm is not None else None,
            "bbox_y_mm": float(c.bbox_y_mm) if c.bbox_y_mm is not None else None,
            "bbox_z_mm": float(c.bbox_z_mm) if c.bbox_z_mm is not None else None,
            "raw_volume_cm3": float(c.raw_volume_cm3) if c.raw_volume_cm3 is not None else None,
            "finished_volume_cm3": float(c.finished_volume_cm3) if c.finished_volume_cm3 is not None else None,
            "material_to_remove_cm3": float(c.material_to_remove_cm3) if c.material_to_remove_cm3 is not None else None,
            "total_surface_area_cm2": float(c.total_surface_area_cm2) if c.total_surface_area_cm2 is not None else None,
            "grinding_area_cm2": float(c.grinding_area_cm2) if c.grinding_area_cm2 is not None else None,
            "num_holes": c.num_holes,
            "num_pockets": c.num_pockets,
            "num_slots": c.num_slots,
            "num_bosses": c.num_bosses,
            "num_complex_features": c.num_complex_features,
            "wire_cut_perimeter_mm": float(c.wire_cut_perimeter_mm) if c.wire_cut_perimeter_mm is not None else None,
            "wire_cut_thickness_mm": float(c.wire_cut_thickness_mm) if c.wire_cut_thickness_mm is not None else None,
            "material_grade": c.material_grade or "",
            "hardness_spec": c.hardness_spec or "",
            "surface_treatment": c.surface_treatment or "",
            "source_type": c.source_type,
            "analyzed_by": str(current_user["staff_id"]),
        }
        for c in work
    ]
    db.execute_non_query(
        """INSERT INTO engineering.part_analysis
               (component_def_id, die_id, bbox_x_mm, bbox_y_mm, bbox_z_mm,
                raw_volume_cm3, finished_volume_cm3, material_to_remove_cm3,
                total_surface_area_cm2, grinding_area_cm2,
                num_holes, num_pockets, num_slots, num_bosses, num_complex_features,
                wire_cut_perimeter_mm, wire_cut_thickness_mm,
                material_grade, hardness_spec, surface_treatment,
                source_type, analyzed_by)
           SELECT
               CAST(j.component_def_id AS UNIQUEIDENTIFIER),
               CAST(j.die_id AS UNIQUEIDENTIFIER),
               j.bbox_x_mm, j.bbox_y_mm, j.bbox_z_mm,
               j.raw_volume_cm3, j.finished_volume_cm3, j.material_to_remove_cm3,
               j.total_surface_area_cm2, j.grinding_area_cm2,
               j.num_holes, j.num_pockets, j.num_slots, j.num_bosses, j.num_complex_features,
               j.wire_cut_perimeter_mm, j.wire_cut_thickness_mm,
               j.material_grade, j.hardness_spec, j.surface_treatment,
               j.source_type,
               CAST(j.analyzed_by AS UNIQUEIDENTIFIER)
           FROM OPENJSON(?) WITH (
               component_def_id      NVARCHAR(50)  '$.component_def_id',
               die_id                NVARCHAR(50)  '$.die_id',
               bbox_x_mm             DECIMAL(18,4) '$.bbox_x_mm',
               bbox_y_mm             DECIMAL(18,4) '$.bbox_y_mm',
               bbox_z_mm             DECIMAL(18,4) '$.bbox_z_mm',
               raw_volume_cm3        DECIMAL(18,4) '$.raw_volume_cm3',
               finished_volume_cm3   DECIMAL(18,4) '$.finished_volume_cm3',
               material_to_remove_cm3 DECIMAL(18,4) '$.material_to_remove_cm3',
               total_surface_area_cm2 DECIMAL(18,4) '$.total_surface_area_cm2',
               grinding_area_cm2     DECIMAL(18,4) '$.grinding_area_cm2',
               num_holes             INT           '$.num_holes',
               num_pockets           INT           '$.num_pockets',
               num_slots             INT           '$.num_slots',
               num_bosses            INT           '$.num_bosses',
               num_complex_features  INT           '$.num_complex_features',
               wire_cut_perimeter_mm DECIMAL(18,4) '$.wire_cut_perimeter_mm',
               wire_cut_thickness_mm DECIMAL(18,4) '$.wire_cut_thickness_mm',
               material_grade        NVARCHAR(200) '$.material_grade',
               hardness_spec         NVARCHAR(200) '$.hardness_spec',
               surface_treatment     NVARCHAR(200) '$.surface_treatment',
               source_type           NVARCHAR(50)  '$.source_type',
               analyzed_by           NVARCHAR(50)  '$.analyzed_by'
           ) j""",
        [_json.dumps(analysis_payload)],
    )
    imported = len(work)

    logger.info(
        "Import VISI análisis: troquel=%s, importados=%d, omitidos=%d por %s",
        die_number, imported, skipped, current_user["staff_id"],
    )
    return {
        "imported": imported,
        "skipped": skipped,
        "die_number": die_number,
        "die_id": die_id,
        "message": f"{imported} componentes importados",
    }

@router.get("/machining-estimate/{die_id}")
@catch_api_errors
def get_machining_estimate(
    die_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Consulta estimación de tiempos de mecanizado para un troquel (RLS enforced)."""
    # RLS: apply company_id filter on engineering.dies (the view has no company_id column)
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    query = (
        "SELECT vme.position_code, vme.component_def_id AS component_id,"
        " vme.die_id, vme.die_number, vme.component_category,"
        " vme.material_grade, vme.hardness_spec, vme.surface_treatment,"
        " vme.est_desbaste_min, vme.est_acabado_min,"
        " vme.est_edm_hilo_min, vme.est_rectificado_min,"
        " vme.est_total_min,"
        " vme.analyzed_at AS created_at"
        " FROM costing.v_machining_time_estimate vme"
        " JOIN engineering.dies d ON d.id = vme.die_id"
        " WHERE vme.die_id = ? AND " + rls_sql +
        " ORDER BY vme.position_code"
    )
    estimates = db.execute_query(query, [str(die_id)] + list(rls_params))
    if not estimates:
        # If no estimates, check whether the die itself exists (to distinguish 404 vs empty result)
        die_rls_sql, die_rls_params = rls_company_filter(current_user, "")
        die_check_sql = "SELECT id FROM engineering.dies WHERE id = ?"
        die_check_params: list = [str(die_id)]
        if die_rls_params:
            die_check_sql += " AND company_id = ?"
            die_check_params += list(die_rls_params)
        die_exists = db.execute_query(die_check_sql, die_check_params)
        if not die_exists:
            raise HTTPException(status_code=404, detail="Troquel no encontrado")
        return {"items": [], "total_min": 0, "total_hours": 0}

    total_min = sum(float(e.get("est_total_min") or 0) for e in estimates)
    return {
        "items": estimates,
        "total_min": round(total_min, 1),
        "total_hours": round(total_min / 60, 2),
    }

@router.get("/machining-estimate")
@catch_api_errors
def list_machining_estimates(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista todos los troqueles con análisis de piezas (RLS enforced)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "pa.")
    offset = (page - 1) * page_size
    sql = """
        SELECT pa.die_id, d.die_number,
               COUNT(*) AS num_components,
               SUM(ISNULL(pa.material_to_remove_cm3, 0)) AS total_material_cm3,
               MAX(pa.analyzed_at) AS last_analyzed,
               MAX(pa.source_type) AS source_type
        FROM engineering.part_analysis pa
        JOIN engineering.dies d ON d.id = pa.die_id
        WHERE pa.is_active = 1
        AND """ + rls_sql + """
        GROUP BY pa.die_id, d.die_number
        ORDER BY MAX(pa.analyzed_at) DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    return db.execute_query(sql, [offset, page_size] + list(rls_params))

@router.get("/rate-factors")
@catch_api_errors
def list_rate_factors(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista factores de tasa de mecanizado configurables (RLS enforced)."""
    rls_sql, rls_params = rls_company_filter(current_user, "mrf.")
    query = """
        SELECT mrf.id, mrf.operation_type, mrf.material_group, mrf.machine_type,
               mrf.rate_per_unit, mrf.rate_unit, mrf.setup_time_minutes,
               mrf.description, mrf.is_active, mrf.created_at, mrf.company_id
        FROM costing.machining_rate_factors mrf
        WHERE mrf.is_active = 1 AND """ + rls_sql + """
        ORDER BY mrf.operation_type, mrf.material_group
    """
    return db.execute_query(query, list(rls_params) if rls_params else [])

# ── Import Analysis Async (background processing) ─────────────────────────

# In-memory job tracker (en producción usar Redis/BD)
_import_jobs: dict[str, dict] = {}

@catch_api_errors
def _compute_sha256_file(file_path: str) -> str:
    """Calcula SHA-256 de un archivo."""
    sha256 = hashlib.sha256()
    with open(file_path, "rb") as f:
        for chunk in iter(lambda: f.read(8192), b""):
            sha256.update(chunk)
    return sha256.hexdigest()

@catch_api_errors
def process_visi_import(job_id: str, data: dict, staff_id: str):
    """Procesa importación VISI en background: analisis + registro de imágenes."""
    from app.database import db as sync_db

    job = _import_jobs[job_id]
    job["status"] = "processing"
    job["started_at"] = datetime.utcnow().isoformat()

    die_number = data.get("die_number", "")
    components = data.get("components", [])
    image_paths = data.get("image_paths", {})

    try:
        # Buscar die_id
        die = sync_db.execute_query(
            "SELECT id FROM engineering.dies WHERE die_number = ?", [die_number]
        )
        if not die:
            job["status"] = "error"
            job["error"] = f"Troquel {die_number} no encontrado"
            return
        die_id = str(die[0]["id"])

        import json as _json
        work = [c for c in components if c.get("position_code")]
        positions = [c["position_code"] for c in work]

        if not positions:
            imported = 0
            images_registered = 0
        else:
            ph = ",".join(["?"] * len(positions))
            existing_rows = sync_db.execute_query(
                f"SELECT position_code, id FROM engineering.die_components WHERE die_id = ? AND position_code IN ({ph})",
                [die_id] + positions,
            )
            comp_def_by_position: dict[str, str] = {r["position_code"]: str(r["id"]) for r in existing_rows}

            new_comps = [c for c in work if c["position_code"] not in comp_def_by_position]
            if new_comps:
                new_payload = [
                    {
                        "die_id": die_id,
                        "position_code": c["position_code"],
                        "revision_code": c.get("revision", "") or "",
                        "description": c.get("description", "") or "",
                        "nominal_length_mm": float(c["bbox_z_mm"]) if c.get("bbox_z_mm") is not None else None,
                        "quantity": c.get("quantity", 1),
                        "created_by": str(staff_id),
                    }
                    for c in new_comps
                ]
                inserted = sync_db.execute_query(
                    """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, position_code NVARCHAR(50));
                       INSERT INTO engineering.die_components
                           (die_id, position_code, revision_code, component_category, description,
                            nominal_length_mm, material_id, quantity, created_by)
                       OUTPUT INSERTED.id, INSERTED.position_code INTO @tmp
                       SELECT
                           CAST(j.die_id AS UNIQUEIDENTIFIER),
                           j.position_code, j.revision_code, 'otro', j.description,
                           j.nominal_length_mm, NULL, j.quantity,
                           CAST(j.created_by AS UNIQUEIDENTIFIER)
                       FROM OPENJSON(?) WITH (
                           die_id            NVARCHAR(50)  '$.die_id',
                           position_code     NVARCHAR(100) '$.position_code',
                           revision_code     NVARCHAR(50)  '$.revision_code',
                           description       NVARCHAR(MAX) '$.description',
                           nominal_length_mm DECIMAL(18,4) '$.nominal_length_mm',
                           quantity          INT           '$.quantity',
                           created_by        NVARCHAR(50)  '$.created_by'
                       ) j;
                       SELECT id, position_code FROM @tmp;""",
                    [_json.dumps(new_payload)],
                )
                for r in inserted:
                    comp_def_by_position[r["position_code"]] = str(r["id"])

            comp_def_ids = list(set(comp_def_by_position.values()))
            ph_ids = ",".join(["?"] * len(comp_def_ids))
            sync_db.execute_non_query(
                f"UPDATE engineering.part_analysis SET is_active = 0 WHERE die_id = ? AND component_def_id IN ({ph_ids})",
                [die_id] + comp_def_ids,
            )

            analysis_payload = [
                {
                    "component_def_id": comp_def_by_position[c["position_code"]],
                    "die_id": die_id,
                    "bbox_x_mm": float(c["bbox_x_mm"]) if c.get("bbox_x_mm") is not None else None,
                    "bbox_y_mm": float(c["bbox_y_mm"]) if c.get("bbox_y_mm") is not None else None,
                    "bbox_z_mm": float(c["bbox_z_mm"]) if c.get("bbox_z_mm") is not None else None,
                    "raw_volume_cm3": float(c["raw_volume_cm3"]) if c.get("raw_volume_cm3") is not None else None,
                    "finished_volume_cm3": float(c["finished_volume_cm3"]) if c.get("finished_volume_cm3") is not None else None,
                    "material_to_remove_cm3": float(c["material_to_remove_cm3"]) if c.get("material_to_remove_cm3") is not None else None,
                    "total_surface_area_cm2": float(c["total_surface_area_cm2"]) if c.get("total_surface_area_cm2") is not None else None,
                    "grinding_area_cm2": float(c["grinding_area_cm2"]) if c.get("grinding_area_cm2") is not None else None,
                    "num_holes": c.get("num_holes", 0),
                    "num_pockets": c.get("num_pockets", 0),
                    "num_slots": c.get("num_slots", 0),
                    "num_bosses": c.get("num_bosses", 0),
                    "num_complex_features": c.get("num_complex_features", 0),
                    "wire_cut_perimeter_mm": float(c["wire_cut_perimeter_mm"]) if c.get("wire_cut_perimeter_mm") is not None else None,
                    "wire_cut_thickness_mm": float(c["wire_cut_thickness_mm"]) if c.get("wire_cut_thickness_mm") is not None else None,
                    "material_grade": c.get("material_grade", "") or "",
                    "hardness_spec": c.get("hardness_spec", "") or "",
                    "surface_treatment": c.get("surface_treatment", "") or "",
                    "source_type": c.get("source_type", "csv"),
                    "analyzed_by": str(staff_id),
                }
                for c in work
            ]
            sync_db.execute_non_query(
                """INSERT INTO engineering.part_analysis
                       (component_def_id, die_id, bbox_x_mm, bbox_y_mm, bbox_z_mm,
                        raw_volume_cm3, finished_volume_cm3, material_to_remove_cm3,
                        total_surface_area_cm2, grinding_area_cm2,
                        num_holes, num_pockets, num_slots, num_bosses, num_complex_features,
                        wire_cut_perimeter_mm, wire_cut_thickness_mm,
                        material_grade, hardness_spec, surface_treatment,
                        source_type, analyzed_by)
                   SELECT
                       CAST(j.component_def_id AS UNIQUEIDENTIFIER),
                       CAST(j.die_id AS UNIQUEIDENTIFIER),
                       j.bbox_x_mm, j.bbox_y_mm, j.bbox_z_mm,
                       j.raw_volume_cm3, j.finished_volume_cm3, j.material_to_remove_cm3,
                       j.total_surface_area_cm2, j.grinding_area_cm2,
                       j.num_holes, j.num_pockets, j.num_slots, j.num_bosses, j.num_complex_features,
                       j.wire_cut_perimeter_mm, j.wire_cut_thickness_mm,
                       j.material_grade, j.hardness_spec, j.surface_treatment,
                       j.source_type, CAST(j.analyzed_by AS UNIQUEIDENTIFIER)
                   FROM OPENJSON(?) WITH (
                       component_def_id      NVARCHAR(50)  '$.component_def_id',
                       die_id                NVARCHAR(50)  '$.die_id',
                       bbox_x_mm             DECIMAL(18,4) '$.bbox_x_mm',
                       bbox_y_mm             DECIMAL(18,4) '$.bbox_y_mm',
                       bbox_z_mm             DECIMAL(18,4) '$.bbox_z_mm',
                       raw_volume_cm3        DECIMAL(18,4) '$.raw_volume_cm3',
                       finished_volume_cm3   DECIMAL(18,4) '$.finished_volume_cm3',
                       material_to_remove_cm3 DECIMAL(18,4) '$.material_to_remove_cm3',
                       total_surface_area_cm2 DECIMAL(18,4) '$.total_surface_area_cm2',
                       grinding_area_cm2     DECIMAL(18,4) '$.grinding_area_cm2',
                       num_holes             INT           '$.num_holes',
                       num_pockets           INT           '$.num_pockets',
                       num_slots             INT           '$.num_slots',
                       num_bosses            INT           '$.num_bosses',
                       num_complex_features  INT           '$.num_complex_features',
                       wire_cut_perimeter_mm DECIMAL(18,4) '$.wire_cut_perimeter_mm',
                       wire_cut_thickness_mm DECIMAL(18,4) '$.wire_cut_thickness_mm',
                       material_grade        NVARCHAR(200) '$.material_grade',
                       hardness_spec         NVARCHAR(200) '$.hardness_spec',
                       surface_treatment     NVARCHAR(200) '$.surface_treatment',
                       source_type           NVARCHAR(50)  '$.source_type',
                       analyzed_by           NVARCHAR(50)  '$.analyzed_by'
                   ) j""",
                [_json.dumps(analysis_payload)],
            )
            imported = len(work)

            # Procesar imagenes en bulk: pre-fetch dup hashes + bulk INSERT
            image_payload = []
            max_bytes = settings.VISI_MAX_IMAGE_SIZE_MB * 1024 * 1024
            candidate_hashes: list[tuple[str, str, str, int, str]] = []  # (comp_def_id, sha256, rel_path, file_size, file_name)
            for c in work:
                position = c["position_code"]
                img_path = image_paths.get(position, "")
                if not img_path or not os.path.exists(img_path):
                    continue
                file_size = os.path.getsize(img_path)
                if file_size > max_bytes:
                    logger.warning("Imagen %s excede %d MB, omitida", img_path, settings.VISI_MAX_IMAGE_SIZE_MB)
                    continue
                sha256 = _compute_sha256_file(img_path)
                rel_path = img_path.replace("\\", "/")
                marker = "/storage/visi/"
                idx = rel_path.find(marker)
                if idx >= 0:
                    rel_path = "storage/visi/" + rel_path[idx + len(marker):]
                candidate_hashes.append((comp_def_by_position[position], sha256, rel_path, file_size, os.path.basename(img_path)))

            images_registered = 0
            if candidate_hashes:
                hash_keys = [(cdid, sha) for cdid, sha, _, _, _ in candidate_hashes]
                check_payload = [{"entity_id": cdid, "sha256_hash": sha} for cdid, sha in hash_keys]
                existing_imgs = sync_db.execute_query(
                    """SELECT j.entity_id, j.sha256_hash
                       FROM OPENJSON(?) WITH (
                           entity_id    NVARCHAR(50)  '$.entity_id',
                           sha256_hash  NVARCHAR(64)  '$.sha256_hash'
                       ) j
                       INNER JOIN master.entity_images ei
                          ON ei.entity_type = 'componente'
                         AND ei.entity_id = CAST(j.entity_id AS UNIQUEIDENTIFIER)
                         AND ei.sha256_hash = j.sha256_hash
                         AND ei.is_active = 1""",
                    [_json.dumps(check_payload)],
                )
                existing_set = {(str(r["entity_id"]), r["sha256_hash"]) for r in existing_imgs}

                for cdid, sha, rel_path, fsize, fname in candidate_hashes:
                    if (cdid, sha) in existing_set:
                        continue
                    image_payload.append({
                        "entity_id": cdid,
                        "file_name": fname,
                        "file_path": rel_path,
                        "file_size_bytes": fsize,
                        "sha256_hash": sha,
                        "alt_text": f"{die_number} vista 3D",
                        "created_by": str(staff_id),
                    })

                if image_payload:
                    sync_db.execute_non_query(
                        """INSERT INTO master.entity_images
                               (entity_type, entity_id, image_type, file_name, file_path,
                                file_size_bytes, mime_type, sha256_hash, is_primary,
                                alt_text, created_by)
                           SELECT 'componente',
                                  CAST(j.entity_id AS UNIQUEIDENTIFIER),
                                  'render_3d', j.file_name, j.file_path,
                                  j.file_size_bytes, 'image/png', j.sha256_hash, 0,
                                  j.alt_text,
                                  CAST(j.created_by AS UNIQUEIDENTIFIER)
                           FROM OPENJSON(?) WITH (
                               entity_id        NVARCHAR(50)  '$.entity_id',
                               file_name        NVARCHAR(400) '$.file_name',
                               file_path        NVARCHAR(800) '$.file_path',
                               file_size_bytes  BIGINT        '$.file_size_bytes',
                               sha256_hash      NVARCHAR(64)  '$.sha256_hash',
                               alt_text         NVARCHAR(400) '$.alt_text',
                               created_by       NVARCHAR(50)  '$.created_by'
                           ) j""",
                        [_json.dumps(image_payload)],
                    )
                    images_registered = len(image_payload)

        job["status"] = "completed"
        job["result"] = {
            "imported": imported,
            "images_registered": images_registered,
            "die_number": die_number,
            "die_id": die_id,
        }
        job["completed_at"] = datetime.utcnow().isoformat()
        logger.info(
            "Import async VISI completado: job=%s, troquel=%s, comp=%d, imgs=%d",
            job_id, die_number, imported, images_registered,
        )

    except (ValueError, TypeError, KeyError, IndexError):
        job["status"] = "error"
        job["error"] = "Error en formato de datos VISI"
        logger.debug("Import async VISI job=%s: data error", job_id)
    except Exception as e:
        job["status"] = "error"
        job["error"] = "Error interno en importacion VISI"
        logger.exception("Import async VISI job=%s: unexpected error", job_id)


@router.post("/import-analysis-async", status_code=202)
@catch_api_errors
async def import_analysis_async(
    data: VisiImportAsyncRequest,
    background_tasks: BackgroundTasks,
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Importa analisis VISI de forma asincrona. Las imagenes se procesan en background.

    Devuelve inmediatamente un job_id para consultar progreso con GET /visi/import-job/{job_id}.
    """
    data_dict = data.model_dump()
    job_id = str(uuid4())

    _import_jobs[job_id] = {
        "job_id": job_id,
        "status": "queued",
        "created_at": datetime.utcnow().isoformat(),
        "die_number": data.die_number,
        "num_components": len(data.components),
        "num_images": len(data.image_paths),
    }

    background_tasks.add_task(
        process_visi_import, job_id, data_dict, current_user["staff_id"]
    )

    logger.info(
        "Import async VISI encolado: job=%s, troquel=%s por %s",
        job_id, data.die_number, current_user["staff_id"],
    )
    return {
        "job_id": job_id,
        "status": "queued",
        "message": "Importación en curso. Consulta progreso con GET /visi/import-job/{job_id}",
    }

@router.get("/import-job/{job_id}")
@catch_api_errors
def get_import_job_status(
    job_id: str,
    current_user: dict = Depends(get_current_user),
):
    """Consulta el estado de un job de importación asíncrona VISI."""
    job = _import_jobs.get(job_id)
    if not job:
        raise HTTPException(status_code=404, detail=f"Job {job_id} no encontrado")
    return job

@router.put("/rate-factors/{factor_id}")
@catch_api_errors
def update_rate_factor(
    factor_id: UUID,
    rate_per_unit: Optional[float] = None,
    setup_time_minutes: Optional[int] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("costing.write")),
):
    """Actualiza un factor de tasa de mecanizado."""
    existing = db.execute_query(
        "SELECT id FROM costing.machining_rate_factors WHERE id = ? AND is_active = 1",
        [str(factor_id)],
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Factor no encontrado")

    updates = []
    params = []
    if rate_per_unit is not None:
        updates.append("rate_per_unit = ?")
        params.append(rate_per_unit)
    if setup_time_minutes is not None:
        updates.append("setup_time_minutes = ?")
        params.append(setup_time_minutes)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    params.append(str(factor_id))
    sql = f"UPDATE costing.machining_rate_factors SET {', '.join(updates)} WHERE id = ?"
    db.execute_non_query(sql, params)
    logger.info("Rate factor %s actualizado por %s", factor_id, current_user["staff_id"])
    return {"message": "Factor actualizado"}

# ── Endpoints: VISI Color Standards ────────────────────────────────────────

@router.get("/color-standards")
@catch_api_errors
def list_color_standards(
    machining_type: Optional[str] = None,
    vdwf_only: bool = False,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Devolver la tabla completa de colores VISI Paver."""
    conditions = ["is_active = 1"]
    params = []

    if machining_type:
        if machining_type not in _VALID_MACHINING_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo de mecanizado no valido: {machining_type}")
        conditions.append("machining_operation = ?")
        params.append(machining_type)

    if vdwf_only:
        conditions.append("is_vdwf = 1")

    where = " AND ".join(conditions)
    sql = f"""
        SELECT sort_order AS color_id, color_r AS r, color_g AS g, color_b AS b,
               tolerance_type,
               tolerance_lower_mm AS tolerance_inner, tolerance_upper_mm AS tolerance_outer,
               surface_finish_text AS surface_finish, machining_operation AS machining_type,
               is_vdwf AS vdwf_compatible,
               CAST(NULL AS NVARCHAR(MAX)) AS description_es,
               CAST(NULL AS NVARCHAR(MAX)) AS description_en,
               is_active
        FROM engineering.visi_color_standards
        WHERE {where}
        ORDER BY sort_order ASC
    """
    return db.execute_query(sql, params)

@router.get("/color-standards/{color_id}")
@catch_api_errors
def get_color_standard(
    color_id: int,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener un estandar de color por su ID."""
    result = db.execute_query(
        """SELECT sort_order AS color_id, color_r AS r, color_g AS g, color_b AS b,
               tolerance_type,
               tolerance_lower_mm AS tolerance_inner, tolerance_upper_mm AS tolerance_outer,
               surface_finish_text AS surface_finish, machining_operation AS machining_type,
               is_vdwf AS vdwf_compatible,
               CAST(NULL AS NVARCHAR(MAX)) AS description_es,
               CAST(NULL AS NVARCHAR(MAX)) AS description_en,
               is_active, created_at
        FROM engineering.visi_color_standards WHERE sort_order = ?""",
        [color_id],
    )
    if not result:
        raise HTTPException(status_code=404, detail=f"Color {color_id} no encontrado")
    return result[0]

@router.post("/color-standards", status_code=201)
@catch_api_errors
def create_color_standard(
    data: ColorStandardCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Crear un nuevo estandar de color VISI."""
    if data.machining_type not in _VALID_MACHINING_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de mecanizado no valido: {data.machining_type}")

    # Verificar que no exista (por sort_order)
    existing = db.execute_query(
        "SELECT sort_order FROM engineering.visi_color_standards WHERE sort_order = ?",
        [data.color_id],
    )
    if existing:
        raise HTTPException(status_code=409, detail=f"Color ID {data.color_id} ya existe")

    sql = """
        INSERT INTO engineering.visi_color_standards
            (sort_order, color_r, color_g, color_b, tolerance_type,
             tolerance_lower_mm, tolerance_upper_mm,
             surface_finish_text, machining_operation, is_vdwf)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """
    db.execute_non_query(sql, [
        data.color_id, data.r, data.g, data.b,
        data.tolerance_type, data.tolerance_inner, data.tolerance_outer,
        data.surface_finish, data.machining_type,
        1 if data.vdwf_compatible else 0,
    ])
    logger.info("Color standard %d creado por %s", data.color_id, current_user["staff_id"])
    return {"color_id": data.color_id, "message": "Estandar de color creado"}

@router.put("/color-standards/{color_id}")
@catch_api_errors
def update_color_standard(
    color_id: int,
    data: ColorStandardUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Actualizar un estandar de color VISI."""
    existing = db.execute_query(
        "SELECT sort_order FROM engineering.visi_color_standards WHERE sort_order = ?",
        [color_id],
    )
    if not existing:
        raise HTTPException(status_code=404, detail=f"Color {color_id} no encontrado")

    updates = []
    params = []

    if data.r is not None:
        updates.append("color_r = ?")
        params.append(data.r)
    if data.g is not None:
        updates.append("color_g = ?")
        params.append(data.g)
    if data.b is not None:
        updates.append("color_b = ?")
        params.append(data.b)
    if data.tolerance_type is not None:
        updates.append("tolerance_type = ?")
        params.append(data.tolerance_type)
    if data.tolerance_inner is not None:
        updates.append("tolerance_lower_mm = ?")
        params.append(data.tolerance_inner)
    if data.tolerance_outer is not None:
        updates.append("tolerance_upper_mm = ?")
        params.append(data.tolerance_outer)
    if data.surface_finish is not None:
        updates.append("surface_finish_text = ?")
        params.append(data.surface_finish)
    if data.machining_type is not None:
        if data.machining_type not in _VALID_MACHINING_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo de mecanizado no valido: {data.machining_type}")
        updates.append("machining_operation = ?")
        params.append(data.machining_type)
    if data.vdwf_compatible is not None:
        updates.append("is_vdwf = ?")
        params.append(1 if data.vdwf_compatible else 0)
    # description_es / description_en do not exist in the STAGING schema — skip silently
    if data.is_active is not None:
        updates.append("is_active = ?")
        params.append(1 if data.is_active else 0)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    params.append(color_id)
    sql = f"UPDATE engineering.visi_color_standards SET {', '.join(updates)} WHERE sort_order = ?"
    db.execute_non_query(sql, params)
    logger.info("Color standard %d actualizado por %s", color_id, current_user["staff_id"])
    return {"message": "Estandar de color actualizado"}

@router.post("/analyze-colors", status_code=201)
@catch_api_errors
def store_color_analysis(
    data: ColorAnalysisRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Recibir analisis de colores de una pieza y guardarlo en part_analysis."""
    # Verificar que existe un part_analysis activo para este componente/troquel
    existing = db.execute_query(
        """SELECT id FROM engineering.part_analysis
           WHERE die_id = ? AND component_def_id = ? AND is_active = 1""",
        [str(data.die_id), str(data.component_def_id)],
    )
    if not existing:
        raise HTTPException(
            status_code=404,
            detail="No se encontro analisis activo para este componente/troquel",
        )

    sql = """
        UPDATE engineering.part_analysis
        SET wire_edm_faces_count = ?,
            precision_faces_count = ?,
            standard_faces_count = ?,
            thread_faces_count = ?,
            color_analysis_json = ?
        WHERE die_id = ? AND component_def_id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        data.wire_edm_faces_count,
        data.precision_faces_count,
        data.standard_faces_count,
        data.thread_faces_count,
        data.color_analysis_json,
        str(data.die_id),
        str(data.component_def_id),
    ])
    logger.info(
        "Analisis colores guardado: die=%s, comp=%s, wire_edm=%d, precision=%d por %s",
        data.die_id, data.component_def_id,
        data.wire_edm_faces_count, data.precision_faces_count,
        current_user["staff_id"],
    )
    return {
        "message": "Analisis de colores guardado",
        "wire_edm_faces": data.wire_edm_faces_count,
        "precision_faces": data.precision_faces_count,
    }

@router.get("/machining-by-color")
@catch_api_errors
def list_machining_by_color(
    die_id: Optional[UUID] = None,
    wire_edm_only: bool = False,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Consultar vista de deteccion de mecanizado por color."""
    conditions = ["1=1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if die_id:
        conditions.append("die_id = ?")
        params.append(str(die_id))
    if wire_edm_only:
        conditions.append("wire_edm_faces_count > 0")

    where = " AND ".join(conditions)
    sql = f"""
        SELECT die_id, die_number, component_def_id, position_code,
               wire_cut_perimeter_mm, wire_cut_thickness_mm,
               wire_edm_faces_count, precision_faces_count,
               standard_faces_count, thread_faces_count,
               wire_edm_status, color_analysis_json
        FROM engineering.v_machining_by_color
        WHERE {where}
        ORDER BY die_number, position_code
    """
    return db.execute_query(sql, params)

# ── Endpoint: Bridge Import (from paver_visi_bridge.py in VISI) ──────────

# 8 campos obligatorios por componente VISI
_REQUIRED_COMPONENT_FIELDS = {
    "position_code":     "Posición (POS01, POS02...)",
    "component_type":    "Tipo (punch/matrix/guide/spring/plate)",
    "material":          "Material (1.2379, 1.2344...)",
    "hardness_hrc":      "Dureza HRC",
    "quantity":          "Cantidad",
    "thermal_treatment": "Tratamiento térmico",
    "coating":           "Recubrimiento (TiN, CrN, Ninguno...)",
    "revision":          "Revisión (A, B, C...)",
}

_VALID_COMPONENT_TYPES = {"punch", "matrix", "guide", "spring", "plate", "die",
                          "bushing", "ejector", "stripper", "holder", "other"}


@router.post("/bridge-validate")
@catch_api_errors
def bridge_validate(
    payload: BridgeImportRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Pre-validación ANTES de importar. Devuelve errores sin tocar la BD."""
    validation_errors = []

    # ── 1. die_number obligatorio ──
    die_number = (payload.die_number or "").strip()
    if not die_number:
        validation_errors.append({
            "field": "die_number",
            "message": "No se ha detectado número de troquel en el archivo. "
                       "El nombre del archivo debe contener el número (ej: M-2206_v3.wkf).",
        })
    else:
        die_rows = db.execute_query(
            "SELECT id, die_number FROM engineering.dies WHERE die_number = ?",
            [str(die_number)],
        )
        if not die_rows:
            validation_errors.append({
                "field": "die_number",
                "message": f"El troquel '{die_number}' NO EXISTE en la BD. "
                           f"Créalo primero en PaverBD > Troqueles > Nuevo.",
            })

    # ── 2. Validar cada componente ──
    component_errors = []
    for comp in payload.components:
        comp_issues = []
        idx = comp.index
        name = comp.body_name or f"Cuerpo {idx}"

        if not comp.position_code:
            comp_issues.append("Falta posición (position_code)")
        if not comp.component_type:
            comp_issues.append("Falta tipo de componente (punch/matrix/guide/...)")
        elif comp.component_type not in _VALID_COMPONENT_TYPES:
            comp_issues.append(
                f"Tipo '{comp.component_type}' no válido. "
                f"Valores: {', '.join(sorted(_VALID_COMPONENT_TYPES))}"
            )
        if not comp.material:
            comp_issues.append("Falta material (1.2379, 1.2344...)")
        if not comp.quantity or comp.quantity < 1:
            comp_issues.append("Cantidad debe ser >= 1")
        if not comp.revision:
            comp_issues.append("Falta revisión (A, B, C...)")

        # Geometría mínima
        geom = comp.geometry
        if not geom.get("bbox_l_mm") and not geom.get("bbox_w_mm") and not geom.get("bbox_h_mm"):
            comp_issues.append("Sin geometría (bounding box vacío)")

        if comp_issues:
            component_errors.append({
                "index": idx,
                "body_name": name,
                "issues": comp_issues,
            })

    if component_errors:
        validation_errors.append({
            "field": "components",
            "message": f"{len(component_errors)} de {len(payload.components)} componentes tienen problemas",
            "details": component_errors,
        })

    is_valid = len(validation_errors) == 0
    return {
        "valid": is_valid,
        "die_number": die_number,
        "total_components": len(payload.components),
        "components_with_issues": len(component_errors) if not is_valid else 0,
        "errors": validation_errors,
        "message": "Validación OK — listo para importar" if is_valid
                   else f"BLOQUEADO: {len(validation_errors)} problema(s) detectado(s)",
    }


@router.post("/bridge-import")
@catch_api_errors
async def bridge_import(
    payload: BridgeImportRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Importar datos desde VISI bridge. REQUIERE troquel existente en la BD."""
    from app.services.component_classifier import classify_component

    die_number = (payload.die_number or "").strip()
    version = payload.version
    file_info = payload.file_info
    components = [c.model_dump() for c in payload.components]

    # ── GATE 1: die_number obligatorio ──
    if not die_number:
        raise HTTPException(
            status_code=400,
            detail="BLOQUEADO: No se ha detectado número de troquel. "
                   "El nombre del archivo debe contener el número (ej: M-2206_v3.wkf).",
        )

    # ── GATE 2: troquel debe existir en la BD ──
    die_rows = db.execute_query(
        "SELECT id, die_number FROM engineering.dies WHERE die_number = ?",
        [str(die_number)],
    )
    if not die_rows:
        raise HTTPException(
            status_code=404,
            detail=f"BLOQUEADO: El troquel '{die_number}' NO EXISTE en la BD. "
                   f"Créalo primero en PaverBD > Troqueles > Nuevo antes de exportar desde VISI.",
        )

    die_id = str(die_rows[0]["id"])

    imported = 0
    errors = []

    for comp in components:
        try:
            body_name = comp.get("body_name", "")
            geometry = comp.get("geometry", {})
            machining = comp.get("machining_estimate", {})
            guessed_category = comp.get("guessed_category", "unknown")
            position_code = comp.get("position_code", "")

            # ── GATE 3: position_code obligatorio ──
            if not position_code:
                errors.append({"index": comp.get("index", "?"), "error": "Falta position_code"})
                continue

            # Server-side classifier
            classified_category = guessed_category
            try:
                server_cat = classify_component(
                    description=body_name,
                    bbox_x=geometry.get("bbox_l_mm"),
                    bbox_y=geometry.get("bbox_w_mm"),
                    bbox_z=geometry.get("bbox_h_mm"),
                )
                if server_cat and server_cat != "other":
                    classified_category = server_cat
            except (ValueError, TypeError, KeyError, IndexError):
                logger.debug("Classifier data error for '%s'", body_name)
            except Exception as cls_err:
                logger.debug("Classifier fallback for '%s'", body_name)

            extras_json = json.dumps({
                "layer_name": geometry.get("layer_name"),
                "color_rgb": geometry.get("color_rgb"),
                "num_holes_detected": geometry.get("num_holes", 0),
                "cam_attributes": geometry.get("cam_attributes"),
                "guessed_category": guessed_category,
                "classified_category": classified_category,
                "machining_estimate": machining,
                "bridge_version": version,
            }, ensure_ascii=False, default=str)

            # Store in engineering.geometry_analysis (SIEMPRE vinculado al troquel)
            db.execute_non_query(
                """INSERT INTO engineering.geometry_analysis
                   (id, source_file_path, source_file_name, source_file_hash,
                    file_format, file_size_bytes, die_id,
                    num_solids, num_holes,
                    bbox_length_mm, bbox_width_mm, bbox_height_mm,
                    total_volume_mm3, total_surface_area_mm2, total_perimeter_mm,
                    analysis_status, analysis_engine, analysis_duration_ms,
                    ai_description, ai_suggestions,
                    features_json, analyzed_at, is_active)
                   VALUES
                   (NEWID(), ?, ?, ?,
                    'visi_wkf', 0, ?,
                    1, ?,
                    ?, ?, ?,
                    ?, ?, ?,
                    'completed', 'visi_bridge', 0,
                    ?, ?,
                    ?, SYSDATETIME(), 1)""",
                [
                    file_info.get("filepath", ""),
                    body_name,
                    "",
                    die_id,
                    geometry.get("num_holes", 0),
                    geometry.get("bbox_l_mm", 0),
                    geometry.get("bbox_w_mm", 0),
                    geometry.get("bbox_h_mm", 0),
                    geometry.get("volume_mm3", 0),
                    geometry.get("area_mm2", 0),
                    geometry.get("perimeter_mm", 0),
                    f"[{classified_category}] {body_name}",
                    f"Est. total: {machining.get('est_total_min', 0)} min, "
                    f"Peso: {machining.get('est_weight_kg', 0)} kg",
                    extras_json,
                ],
            )

            # Upsert 8 campos obligatorios en die_components
            material_code = comp.get("material", "")
            hardness = comp.get("hardness_hrc")
            qty = comp.get("quantity", 1)
            thermal = comp.get("thermal_treatment", "")
            coating_name = comp.get("coating", "")
            revision = comp.get("revision", "A")

            eight_fields_json = json.dumps({
                "material": material_code,
                "hardness_hrc": hardness,
                "thermal_treatment": thermal,
                "coating": coating_name,
                "machining_estimate_min": machining.get("est_total_min", 0),
                "weight_kg": machining.get("est_weight_kg", 0),
            }, ensure_ascii=False, default=str)

            existing_dc = db.execute_query(
                "SELECT id FROM engineering.die_components WHERE die_id = ? AND position_code = ?",
                [die_id, position_code],
            )

            if existing_dc:
                db.execute_non_query(
                    """UPDATE engineering.die_components
                       SET component_category = ?,
                           revision_code = ?,
                           nominal_length_mm = ?,
                           dimensions_json = ?,
                           updated_at = SYSDATETIME()
                       WHERE id = ?""",
                    [
                        classified_category,
                        revision,
                        geometry.get("bbox_l_mm", 0),
                        eight_fields_json,
                        str(existing_dc[0]["id"]),
                    ],
                )
            else:
                db.execute_non_query(
                    """INSERT INTO engineering.die_components
                       (id, die_id, position_code, component_category,
                        revision_code, nominal_length_mm, min_stock_level,
                        dimensions_json, is_active)
                       VALUES (NEWID(), ?, ?, ?, ?, ?, 1, ?, 1)""",
                    [
                        die_id, position_code, classified_category,
                        revision, geometry.get("bbox_l_mm", 0),
                        eight_fields_json,
                    ],
                )

            imported += 1

        except (ValueError, TypeError, KeyError, IndexError):
            errors.append({"index": comp.get("index", "?"), "error": "Datos invalidos"})
            logger.debug("Bridge import component: data error")
        except Exception as e:
            errors.append({"index": comp.get("index", "?"), "error": "Error interno del servidor"})
            logger.exception("Bridge import component: unexpected error")

    logger.info(
        "VISI bridge-import: die=%s (id=%s), imported=%d, errors=%d, version=%s",
        die_number, die_id, imported, len(errors), version,
    )

    return {
        "success": imported > 0 and len(errors) == 0,
        "imported": imported,
        "errors": errors,
        "die_number": die_number,
        "die_id": die_id,
        "message": f"{imported} componentes importados y vinculados al troquel {die_number}"
        + (f" ({len(errors)} errores)" if errors else ""),
    }

# ── Endpoints: Informe Dimensional CMM por lote de recambio ──────────────────

_DIMENSIONAL_REPORT_DIR = Path("F:/PaverOS/Bustia/dimensional")
_VALID_REPORT_RESULTS = {"ok", "nok", "conditional"}

@router.post("/spare-parts/instances/{instance_id}/dimensional-report", status_code=201)
@catch_api_errors
def upload_dimensional_report(
    instance_id: UUID,
    report_file: UploadFile = File(...),
    measurement_date: str = Form(...),
    cmm_operator: str = Form(None),
    result: str = Form("ok"),
    notes: str = Form(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission(2)),
):
    """Vincula informe dimensional CMM (PDF/Excel) a un lote de recambio.
    Almacena el archivo en F:/PaverOS/Bustia/dimensional/ y registra
    el evento en quality.dimensional_reports vinculado a la instancia del componente.
    """
    if result not in _VALID_REPORT_RESULTS:
        raise HTTPException(
            status_code=400,
            detail=f"Resultado no válido: '{result}'. Usar: ok | nok | conditional",
        )

    # Verificar que la instancia existe
    instance = db.execute_query(
        """SELECT ci.id, ci.component_def_id, dc.die_id, dc.position_code
           FROM engineering.component_instances ci
           JOIN engineering.die_components dc ON dc.id = ci.component_def_id
           WHERE ci.id = ? AND ci.is_active = 1""",
        [str(instance_id)],
    )
    if not instance:
        raise HTTPException(status_code=404, detail=f"Instancia {instance_id} no encontrada")

    inst = instance[0]

    # Guardar archivo en disco
    _DIMENSIONAL_REPORT_DIR.mkdir(parents=True, exist_ok=True)
    safe_filename = (
        f"{instance_id}_{measurement_date.replace('/', '-')}_{report_file.filename}"
    )
    dest_path = _DIMENSIONAL_REPORT_DIR / safe_filename
    try:
        with dest_path.open("wb") as f:
            shutil.copyfileobj(report_file.file, f)
    except OSError as exc:
        logger.error("Error guardando informe dimensional: %s", exc)
        raise HTTPException(status_code=500, detail=f"Error al guardar el archivo: {exc}") from exc

    file_size = dest_path.stat().st_size
    file_path_str = str(dest_path)

    # Intentar registrar en quality.dimensional_reports (columna spare_instance_id si existe,
    # sino usar el component_def_id como of_component_id con un número de informe)
    current_year = datetime.now().year
    last_seq = db.execute_scalar(
        "SELECT ISNULL(MAX(CAST(RIGHT(report_number, 5) AS INT)), 0) "
        "FROM quality.dimensional_reports WHERE report_number LIKE ?",
        [f"CMM-{current_year}-%"],
    )
    next_seq = (last_seq or 0) + 1
    report_number = f"CMM-{current_year}-{next_seq:05d}"

    # Intentar insertar con columnas opcionales spare_instance_id / file_path
    # Usamos try/except por si la tabla no tiene aún spare_instance_id
    report_id = None
    try:
        rows = db.execute_query(
            """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
               INSERT INTO quality.dimensional_reports
                   (report_number, notes, company_id, created_by,
                    spare_instance_id, measurement_date, cmm_operator,
                    overall_result, file_path, status)
               OUTPUT INSERTED.id INTO @tmp
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'passed');
               SELECT id FROM @tmp;""",
            [
                report_number,
                notes,
                current_user.get("company_id"),
                current_user.get("staff_id"),
                str(instance_id),
                measurement_date,
                cmm_operator,
                result,
                file_path_str,
            ],
        )
        if rows:
            report_id = rows[0]["id"]
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("Dimensional report insert: data error")
    except Exception as e:
        logger.exception("Dimensional report insert: unexpected error")
        # Fallback: insertar sin columnas opcionales que puedan no existir aún
        try:
            rows = db.execute_query(
                """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
                   INSERT INTO quality.dimensional_reports
                       (report_number, notes, company_id, created_by, status)
                   OUTPUT INSERTED.id INTO @tmp
                   VALUES (?, ?, ?, ?, 'passed');
                   SELECT id FROM @tmp;""",
                [
                    report_number,
                    f"[Instancia {instance_id}] {measurement_date} op={cmm_operator} "
                    f"result={result} file={file_path_str} | {notes or ''}",
                    current_user.get("company_id"),
                    current_user.get("staff_id"),
                ],
            )
            if rows:
                report_id = rows[0]["id"]
        except (ValueError, TypeError, KeyError, IndexError):
            logger.debug("Dimensional report fallback insert: data error")
        except Exception as exc2:
            logger.error("Dimensional report fallback insert: unexpected error")

    logger.info(
        "Informe dimensional %s subido para instancia %s: resultado=%s, tamaño=%d bytes, path=%s",
        report_number, instance_id, result, file_size, file_path_str,
    )

    return {
        "id": report_id,
        "report_number": report_number,
        "instance_id": str(instance_id),
        "position_code": inst["position_code"],
        "result": result,
        "measurement_date": measurement_date,
        "file_path": file_path_str,
        "file_size_bytes": file_size,
        "message": f"Informe dimensional {report_number} registrado correctamente",
    }

@router.get("/spare-parts/instances/{instance_id}/dimensional-reports")
@catch_api_errors
def list_dimensional_reports(
    instance_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    f"""Lista los informes dimensionales CMM vinculados a un lote de recambio.
    Busca en quality.dimensional_reports por spare_instance_id si la columna existe,
    o por notas que contengan el UUID de la instancia como fallback.
    """
    # Verificar que la instancia existe
    instance = db.execute_query(
        "SELECT ci.id, dc.position_code, dc.component_category "
        "FROM engineering.component_instances ci "
        "JOIN engineering.die_components dc ON dc.id = ci.component_def_id "
        "WHERE ci.id = ? AND ci.is_active = 1",
        [str(instance_id)],
    )
    if not instance:
        raise HTTPException(status_code=404, detail=f"Instancia {instance_id} no encontrada")

    # Intentar consulta con columna spare_instance_id
    reports = []
    try:
        reports = db.execute_query(
            """SELECT dr.id, dr.report_number, dr.status, dr.overall_result,
                      dr.notes, dr.created_at, dr.file_path,
                      dr.measurement_date, dr.cmm_operator,
                      CONCAT(s.first_name, ' ', s.last_name) AS created_by_name
               FROM quality.dimensional_reports dr
               LEFT JOIN box00_adn.staff s ON s.id = dr.created_by
               WHERE dr.spare_instance_id = ? AND dr.is_active = 1
               AND {rls_sql}
               ORDER BY dr.created_at DESC""",
            [str(instance_id)],
        )
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("List dimensional reports: data error")
    except Exception as e:
        logger.exception("List dimensional reports: unexpected error")
        # Fallback: buscar por notas que contengan el UUID
        try:
            reports = db.execute_query(
                """SELECT dr.id, dr.report_number, dr.status, dr.overall_result,
                          dr.notes, dr.created_at, dr.file_path,
                          CONCAT(s.first_name, ' ', s.last_name) AS created_by_name
                   FROM quality.dimensional_reports dr
                   LEFT JOIN box00_adn.staff s ON s.id = dr.created_by
                   WHERE dr.notes LIKE ? AND dr.is_active = 1
                   AND {rls_sql}
                   ORDER BY dr.created_at DESC""",
                [f"%{instance_id}%"],
            )
        except (ValueError, TypeError, KeyError, IndexError):
            logger.debug("List dimensional reports fallback: data error")
            reports = []
        except Exception as exc2:
            logger.error("List dimensional reports fallback: unexpected error")
            reports = []

    return {
        "instance_id": str(instance_id),
        "position_code": instance[0]["position_code"],
        "component_category": instance[0]["component_category"],
        "total": len(reports),
        "reports": reports,
    }


# ═══════════════════════════════════════════════════════════════════════════
# IMPORTAR WKF DESDE FRONTEND (upload archivo + parseo + validación + import)
# ═══════════════════════════════════════════════════════════════════════════

_WKF_UPLOAD_DIR = Path("F:/PaverOS/storage/wkf_uploads")


@router.post("/upload-wkf-analyze")
@catch_api_errors
async def upload_wkf_analyze(
    wkf_file: UploadFile = File(...),
    die_number: str = Form(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission(2)),
):
    """Sube un archivo WKF, lo parsea y devuelve resumen de componentes
    encontrados SIN importar todavía. El frontend muestra el resumen
    y el usuario confirma la importación."""
    import zipfile
    import xml.etree.ElementTree as ET
    import re

    if not wkf_file.filename or not wkf_file.filename.lower().endswith(".wkf"):
        raise HTTPException(status_code=400, detail="Solo se aceptan archivos .wkf")

    # Guardar archivo temporal
    _WKF_UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    ts = datetime.now().strftime("%Y%m%d_%H%M%S")
    safe_name = re.sub(r'[^\w\-.]', '_', wkf_file.filename)
    upload_path = _WKF_UPLOAD_DIR / f"{ts}_{safe_name}"

    content = await wkf_file.read()
    with open(upload_path, "wb") as f:
        f.write(content)

    # Detectar die_number del nombre si no se proporcionó
    if not die_number:
        name = wkf_file.filename.replace(".wkf", "").replace(".WKF", "")
        m = re.search(r"([A-Z]{1,3}[-_]?\d{2,5})", name, re.IGNORECASE)
        if m:
            die_number = m.group(1).upper()

    # Verificar troquel en BD
    die_info = None
    if die_number:
        rows = db.execute_query(
            "SELECT id, die_number, description FROM engineering.dies WHERE die_number = ?",
            [die_number],
        )
        if rows:
            die_info = rows[0]

    # Parsear WKF
    components = []
    strip_data = {}
    xml_count = 0

    try:
        if not zipfile.is_zipfile(str(upload_path)):
            return {
                "success": False,
                "error": "El archivo no es un WKF válido (no es ZIP)",
                "upload_path": str(upload_path),
            }

        with zipfile.ZipFile(str(upload_path), "r") as z:
            all_files = z.namelist()
            xml_files = [f for f in all_files if f.lower().endswith(".xml")]
            xml_count = len(xml_files)

            for xml_file in xml_files:
                try:
                    with z.open(xml_file) as xf:
                        tree = ET.parse(xf)
                        root = tree.getroot()
                        _walk_wkf_bodies(root, components, xml_file)
                        _walk_wkf_strip(root, strip_data)
                except ET.ParseError:
                    continue
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("WKF parsing: data error")
        return {"success": False, "error": "Error de formato en WKF"}
    except Exception as e:
        logger.error("WKF parsing: unexpected error")
        return {"success": False, "error": "Error al parsear WKF"}

    # Enriquecer componentes
    enriched = []
    for i, comp in enumerate(components):
        enriched.append(_enrich_wkf_component(comp, i))

    # Validar cada componente
    valid_count = 0
    invalid_count = 0
    for comp in enriched:
        issues = []
        if not comp.get("material"):
            issues.append("Sin material")
        geom = comp.get("geometry", {})
        if not geom.get("bbox_l_mm") and not geom.get("bbox_w_mm"):
            issues.append("Sin geometría")
        comp["validation_issues"] = issues
        if issues:
            invalid_count += 1
        else:
            valid_count += 1

    return {
        "success": True,
        "upload_path": str(upload_path),
        "filename": wkf_file.filename,
        "die_number": die_number,
        "die_exists": die_info is not None,
        "die_info": {
            "id": str(die_info["id"]),
            "die_number": die_info["die_number"],
            "description": die_info.get("description", ""),
        } if die_info else None,
        "total_files_in_wkf": len(all_files) if 'all_files' in dir() else 0,
        "xml_files_found": xml_count,
        "components_found": len(enriched),
        "valid_components": valid_count,
        "invalid_components": invalid_count,
        "components": enriched,
        "strip_study": strip_data if strip_data else None,
        "message": f"Encontrados {len(enriched)} componentes ({valid_count} válidos, {invalid_count} con problemas)"
                   + (f" — Troquel {die_number} {'EXISTE' if die_info else 'NO EXISTE en BD'}" if die_number else ""),
    }


@router.post("/upload-wkf-import")
@catch_api_errors
async def upload_wkf_import(
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission(2)),
):
    """Confirma la importación de componentes previamente analizados con upload-wkf-analyze.
    Recibe el payload con upload_path y la lista de componentes seleccionados."""
    from app.services.component_classifier import classify_component

    body = await request.json()
    die_number = (body.get("die_number") or "").strip()
    upload_path = body.get("upload_path", "")
    components = body.get("components", [])

    if not die_number:
        raise HTTPException(status_code=400, detail="die_number es obligatorio")

    # Verificar troquel
    die_rows = db.execute_query(
        "SELECT id, die_number FROM engineering.dies WHERE die_number = ?",
        [str(die_number)],
    )
    if not die_rows:
        raise HTTPException(
            status_code=404,
            detail=f"Troquel '{die_number}' no existe en la BD. Créalo primero.",
        )

    die_id = str(die_rows[0]["id"])
    imported = 0
    skipped = 0
    errors = []
    summary = []

    for comp in components:
        try:
            name = comp.get("body_name", f"Component_{comp.get('index', '?')}")
            pos = comp.get("position_code", "")
            material = comp.get("material", "")
            comp_type = comp.get("component_type", "other")
            geom = comp.get("geometry", {})

            # Saltar si tiene problemas de validación
            if comp.get("validation_issues"):
                skipped += 1
                summary.append({
                    "name": name, "status": "saltado",
                    "reason": ", ".join(comp["validation_issues"]),
                })
                continue

            if not pos:
                skipped += 1
                summary.append({"name": name, "status": "saltado", "reason": "Sin posición"})
                continue

            # Insertar en geometry_analysis
            ga_id = str(uuid4())
            db.execute_query(
                """INSERT INTO engineering.geometry_analysis
                   (id, die_id, source_file, analysis_date, component_name,
                    bbox_length_mm, bbox_width_mm, bbox_height_mm,
                    volume_mm3, surface_area_mm2, cutting_perimeter_mm,
                    material_code, component_category, position_code,
                    revision, hardness_hrc, thermal_treatment, coating, quantity)
                   VALUES (?, ?, ?, GETDATE(), ?,
                           ?, ?, ?, ?, ?, ?,
                           ?, ?, ?, ?, ?, ?, ?, ?)""",
                [
                    ga_id, die_id, upload_path, name,
                    geom.get("bbox_l_mm", 0), geom.get("bbox_w_mm", 0), geom.get("bbox_h_mm", 0),
                    geom.get("volume_mm3", 0), geom.get("area_mm2", 0),
                    geom.get("cutting_perimeter_mm", 0) or geom.get("perimeter_mm", 0),
                    material, comp_type, pos,
                    comp.get("revision", "A"),
                    comp.get("hardness_hrc"),
                    comp.get("thermal_treatment", ""),
                    comp.get("coating", ""),
                    comp.get("quantity", 1),
                ],
            )

            imported += 1
            summary.append({
                "name": name,
                "position": pos,
                "type": comp_type,
                "material": material,
                "dimensions": f"{geom.get('bbox_l_mm',0)}x{geom.get('bbox_w_mm',0)}x{geom.get('bbox_h_mm',0)}",
                "status": "importado",
            })

        except (ValueError, TypeError, KeyError, IndexError):
            logger.debug("Import WKF component: data error")
            errors.append({"name": comp.get("body_name", "?"), "error": "Datos invalidos"})
        except Exception as e:
            logger.exception("Import WKF component: unexpected error")
            errors.append({"name": comp.get("body_name", "?"), "error": "Error interno"})

    # Strip study
    strip_data = body.get("strip_study")
    if strip_data and die_id:
        try:
            ss_id = str(uuid4())
            db.execute_query(
                """INSERT INTO engineering.strip_study_results
                   (id, die_id, wkf_file_path, extraction_method, analysis_date,
                    raw_data, analysis_status)
                   VALUES (?, ?, ?, 'wkf_upload', GETDATE(), ?, 'completed')""",
                [ss_id, die_id, upload_path, json.dumps(strip_data, default=str)],
            )
        except (ValueError, TypeError, KeyError, IndexError):
            logger.debug("Strip study insert: data error")
        except Exception as e:
            logger.warning("Strip study insert: unexpected error")

    return {
        "success": imported > 0,
        "imported": imported,
        "skipped": skipped,
        "errors": len(errors),
        "die_number": die_number,
        "die_id": die_id,
        "summary": summary,
        "error_details": errors if errors else None,
        "message": f"{imported} componentes importados, {skipped} saltados"
                   + (f", {len(errors)} errores" if errors else "")
                   + f" — vinculados al troquel {die_number}",
    }


# ── Helpers para parseo WKF ──────────────────────────────────────────────

@catch_api_errors
def _walk_wkf_bodies(root: "ET.Element", components: list, source_xml: str):
    """Extrae cuerpos de un XML dentro del WKF."""
    import xml.etree.ElementTree as ET
    BODY_TAGS = {"body", "component", "part", "solid", "assembly",
                 "element", "piece", "insert", "punch", "die", "stripper", "plate"}

    for element in root.iter():
        tag = element.tag.lower().split("}")[-1]
        if tag not in BODY_TAGS:
            continue

        attrs = element.attrib
        name = attrs.get("name", attrs.get("Name", attrs.get("id", "")))
        if not name:
            continue

        comp = {
            "name": name,
            "source_xml": source_xml,
            "material": attrs.get("material", attrs.get("Material", "")),
            "color": attrs.get("color", attrs.get("Color", "")),
            "layer": attrs.get("layer", attrs.get("Layer", "")),
        }

        for dim_tag in ("BoundingBox", "Dimensions", "Size", "Extent", "Box"):
            dim_el = element.find(f".//{dim_tag}")
            if dim_el is not None:
                comp["bbox_l"] = _safe_float_xml(dim_el, ("x", "X", "length", "dx", "Length"))
                comp["bbox_w"] = _safe_float_xml(dim_el, ("y", "Y", "width", "dy", "Width"))
                comp["bbox_h"] = _safe_float_xml(dim_el, ("z", "Z", "height", "dz", "Height"))
                break

        for prop in ("Volume", "Mass", "Weight", "Area", "SurfaceArea",
                     "Perimeter", "CuttingPerimeter", "CuttingLength"):
            prop_el = element.find(f".//{prop}")
            if prop_el is not None:
                val = prop_el.text or prop_el.get("value", "0")
                try:
                    comp[prop.lower()] = float(val)
                except (ValueError, TypeError):
                    pass

        components.append(comp)


@catch_api_errors
def _walk_wkf_strip(root: "ET.Element", strip_data: dict):
    """Extrae datos de strip study del XML."""
    strip_tags = {
        "StripWidth", "BlankLength", "BlankWidth", "StripLength", "CoilWidth",
        "CuttingForce", "DrawingForce", "StripperForce", "TotalForce",
        "RequiredTonnage", "MaterialCode", "MaterialGrade", "Thickness",
        "MaterialUtilization", "ScrapPercentage", "CuttingPerimeter",
        "WeightPerPiece", "Progression", "NumStations",
    }
    for tag in strip_tags:
        el = root.find(f".//{tag}")
        if el is not None:
            val = el.text or el.get("value", "")
            if val:
                try:
                    strip_data[tag.lower()] = float(val)
                except (ValueError, TypeError):
                    strip_data[tag.lower()] = val


@catch_api_errors
def _safe_float_xml(element, attr_names):
    """Lee float de atributos o sub-elementos."""
    for name in attr_names:
        val = element.get(name, "")
        if val:
            try:
                return round(float(val), 3)
            except (ValueError, TypeError):
                pass
        sub = element.find(name)
        if sub is not None and sub.text:
            try:
                return round(float(sub.text), 3)
            except (ValueError, TypeError):
                pass
    return 0.0


_MATERIAL_BY_COLOR = {
    "255": "1.2379", "65280": "1.2344", "16711680": "1.2842",
    "16776960": "1.2767", "16711935": "Carburo", "8421504": "1.0037",
    "65535": "Bronce",
}

_HARDNESS_MAP = {
    "1.2379": 62, "1.2344": 52, "1.2842": 60, "1.2767": 56, "Carburo": 70,
}

_THERMAL_MAP = {
    "1.2379": "Temple + Revenido", "1.2344": "Temple + Revenido",
    "1.2842": "Temple + Revenido", "1.2767": "Temple + Revenido",
    "Carburo": "Sinterizado",
}

_CATEGORY_KEYWORDS = [
    ("punxo", "punch"), ("punch", "punch"), ("punzo", "punch"),
    ("matriu", "die"), ("matriz", "die"), ("matrix", "matrix"),
    ("molla", "spring"), ("muelle", "spring"), ("spring", "spring"),
    ("guia", "guide"), ("columna", "guide"), ("pillar", "guide"),
    ("casquillo", "bushing"), ("bush", "bushing"),
    ("expulsor", "ejector"), ("ejector", "ejector"),
    ("pisador", "stripper"), ("stripper", "stripper"),
    ("placa", "plate"), ("sufridera", "plate"),
    ("porta", "holder"), ("postizo", "insert"),
]


@catch_api_errors
def _enrich_wkf_component(comp: dict, index: int) -> dict:
    """Enriquece un componente extraído del WKF con campos requeridos por PaverBD."""
    import re

    name = comp.get("name", f"Body_{index}")

    # Category
    category = "other"
    lower_name = name.lower()
    for kw, cat in _CATEGORY_KEYWORDS:
        if kw in lower_name:
            category = cat
            break
    if category == "other":
        lower_layer = (comp.get("layer") or "").lower()
        for kw, cat in _CATEGORY_KEYWORDS:
            if kw in lower_layer:
                category = cat
                break

    # Position code
    position_code = f"POS{index + 1:02d}"
    pos_match = re.search(r"POS(\d+)", name, re.IGNORECASE)
    if pos_match:
        position_code = f"POS{int(pos_match.group(1)):02d}"

    # Revision
    revision = "A"
    rev_match = re.search(r"Rev\s*([A-Z])", name, re.IGNORECASE)
    if rev_match:
        revision = rev_match.group(1).upper()

    # Material
    material = comp.get("material", "")
    if not material:
        color_str = str(comp.get("color", ""))
        material = _MATERIAL_BY_COLOR.get(color_str, "")

    bbox_l = comp.get("bbox_l", 0) or 0
    bbox_w = comp.get("bbox_w", 0) or 0
    bbox_h = comp.get("bbox_h", 0) or 0
    volume = comp.get("volume", 0) or (bbox_l * bbox_w * bbox_h if bbox_l and bbox_w and bbox_h else 0)
    area = comp.get("area", 0) or comp.get("surfacearea", 0) or 0
    perimeter = comp.get("perimeter", 0) or comp.get("cuttingperimeter", 0) or 0
    cutting_perimeter = comp.get("cuttingperimeter", 0) or 0
    weight_kg = round(volume * 7.85e-9, 3) if volume > 0 else 0

    return {
        "index": index,
        "body_name": name,
        "position_code": position_code,
        "component_type": category,
        "material": material,
        "hardness_hrc": _HARDNESS_MAP.get(material),
        "quantity": 1,
        "thermal_treatment": _THERMAL_MAP.get(material, "Ninguno"),
        "coating": "",
        "revision": revision,
        "geometry": {
            "bbox_l_mm": round(bbox_l, 3),
            "bbox_w_mm": round(bbox_w, 3),
            "bbox_h_mm": round(bbox_h, 3),
            "volume_mm3": round(volume, 2),
            "area_mm2": round(area, 2),
            "perimeter_mm": round(perimeter, 2),
            "cutting_perimeter_mm": round(cutting_perimeter, 2),
            "layer_name": comp.get("layer", ""),
            "color_rgb": comp.get("color", ""),
        },
        "machining_estimate": {
            "est_total_min": round(max(bbox_l * bbox_w * bbox_h * 0.0005, 15), 1) if bbox_l else 0,
            "est_weight_kg": weight_kg,
        },
    }


# ── Endpoint: Full Import desde VISI (v3) ─────────────────────────────────

@router.post("/full-import", status_code=201)
@catch_api_errors
def full_import_from_visi(
    data: FullImportRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Importación completa: todos los componentes de un troquel con perímetros e imágenes.

    Flujo:
      1. Buscar die_id por die_number
      2. Para cada componente con position_code:
         a. Buscar o crear die_component
         b. Insertar part_analysis con BBox + perímetros
         c. Actualizar visi_image_path y visi_last_sync_at
      3. Registrar en visi_full_import_log
    """
    import time as _time
    t0 = _time.time()
    die_number = data.die_number
    staff_id = current_user["staff_id"]

    # 1. Buscar troquel
    die = db.execute_query(
        "SELECT id FROM engineering.dies WHERE die_number = ?", [die_number]
    )
    if not die:
        raise HTTPException(status_code=404, detail=f"Troquel '{die_number}' no encontrado")
    die_id = str(die[0]["id"])

    imported = 0
    images_registered = 0
    perimeters_stored = 0
    skipped = 0

    # Mapping castellano (macro VBA paver_full_export.bas) -> ingles tecnico
    # exigido por ck_die_components_category. Cero parches: traducir aqui evita
    # tocar el macro VBA y respeta el schema BD existente.
    TIPO_ES_TO_EN = {
        "punzon": "punch",
        "matriz": "die",
        "extractor": "ejector",
        "expulsor": "ejector",
        "pisador": "stripper",
        "guia": "guide",
        "casquillo": "guide",
        "columna": "holder",
        "muelle": "spring",
        "gas": "spring",
        "tope": "other",
        "normalizado": "other",
        "sufridera": "intermediate_plate",
        "regla": "ruler",
        "centrador": "centerer",
        "elevador": "lift_pin",
        "otro": "other",
    }

    import json as _json
    import re as _re

    # ──────────────────────────────────────────────────────────────────────
    # Pre-fetch tablas master para resolver FKs (coating/supplier/material)
    # en memoria sin N+1. Bug-fix ADR-008: el endpoint anterior ignoraba
    # estas columnas y dejaba die_components.coating_id/supplier_id/material_id
    # siempre NULL. Plantilla Recanvis trae estos atributos vía Acabado /
    # Proveedor / Material.
    # ──────────────────────────────────────────────────────────────────────
    _coatings_rows = db.execute_query(
        "SELECT CAST(id AS NVARCHAR(36)) AS id, code, name FROM master.coatings WHERE is_active = 1"
    ) or []
    _suppliers_rows = db.execute_query(
        "SELECT CAST(id AS NVARCHAR(36)) AS id, code, name FROM master.suppliers WHERE is_active = 1"
    ) or []
    _materials_rows = db.execute_query(
        "SELECT CAST(id AS NVARCHAR(36)) AS id, code, name FROM master.materials WHERE is_active = 1"
    ) or []

    # Índices case-insensitive por code y por name.
    _coatings_by_code = {r["code"].upper(): r["id"] for r in _coatings_rows if r.get("code")}
    _coatings_by_name = {r["name"].lower(): r["id"] for r in _coatings_rows if r.get("name")}
    _suppliers_by_code = {r["code"].upper(): r["id"] for r in _suppliers_rows if r.get("code")}
    _suppliers_by_name = {r["name"].lower(): r["id"] for r in _suppliers_rows if r.get("name")}
    _materials_by_code = {r["code"].upper(): r["id"] for r in _materials_rows if r.get("code")}
    _materials_by_name = {r["name"].lower(): r["id"] for r in _materials_rows if r.get("name")}

    # Mapeo normalizar_acabado() → master.coatings.code. Espejo del
    # diccionario en backend/scripts/visi_recanvis_template.py.
    _COATING_NORMALIZED_TO_CODE = {
        "TiAlN":   "COAT-LUMENA",   # BALINIT LUMENA es la TiAlN preferida Páver
        "AlCrN":   "COAT-ALCRONA",
        "CrN":     "COAT-CRN",
        "TiN":     "COAT-TIN",
        "TiCN":    "COAT-TICN",
        "DLC":     "COAT-DLC",
        "WC/C":    "COAT-CSTAR",
        "ninguno": "COAT-NONE",
    }

    def _lookup_coating(normalized: str | None) -> str | None:
        if not normalized:
            return None
        code = _COATING_NORMALIZED_TO_CODE.get(normalized)
        if code:
            cid = _coatings_by_code.get(code.upper())
            if cid:
                return cid
        # Fallback: substring en name (ej. "TiAlN multicapa")
        n = normalized.lower()
        for name_lower, cid in _coatings_by_name.items():
            if n in name_lower:
                return cid
        return None

    def _lookup_supplier(text: str | None) -> tuple[str | None, str | None]:
        """Devuelve (supplier_id | None, supplier_ref). supplier_ref siempre
        contiene el texto original truncado a 50, para trazabilidad incluso si
        no hay match."""
        if not text:
            return None, None
        t = text.strip()
        if not t:
            return None, None
        ref = t[:50]
        # Match exacto por name case-insensitive
        sid = _suppliers_by_name.get(t.lower())
        if sid:
            return sid, ref
        # Match por code
        sid = _suppliers_by_code.get(t.upper())
        if sid:
            return sid, ref
        # Substring permisivo (ej. "FIBRO" coincide con "FIBRO GmbH")
        t_low = t.lower()
        for name_lower, sid in _suppliers_by_name.items():
            if t_low in name_lower or name_lower.startswith(t_low):
                return sid, ref
        return None, ref

    # "1.2379" → MAT-1.2379. "D2" → fallback substring "(D2)".
    _DIN_RX = _re.compile(r"^\d\.\d{3,5}$")

    def _lookup_material(text: str | None) -> str | None:
        if not text:
            return None
        t = text.strip()
        if not t:
            return None
        # Direct code MAT-<DIN>
        if _DIN_RX.match(t):
            mid = _materials_by_code.get(f"MAT-{t}".upper())
            if mid:
                return mid
        # Generic code lookup
        mid = _materials_by_code.get(t.upper())
        if mid:
            return mid
        # Substring "(D2)" o nombre completo
        t_low = t.lower()
        for name_lower, mid in _materials_by_name.items():
            if t_low == name_lower or t_low in name_lower:
                return mid
            if f"({t_low})" in name_lower:
                return mid
        return None

    def _revision_code_from_version(version: int) -> str:
        """version=1 → '00' (primera revisión), version=2 → '01', etc.
        Espejo MDCT POS-TRQ-REV-LOTE."""
        v = max(int(version or 1), 1)
        return f"{v - 1:02d}"

    def _hardness_spec(dureza_hrc: float | None) -> str | None:
        if dureza_hrc is None:
            return None
        # Persistir como "60 HRC" en hardness_spec (varchar 30)
        return f"{int(dureza_hrc) if float(dureza_hrc).is_integer() else dureza_hrc} HRC"

    # Filtrar componentes con position_code valido
    valid_comps = []
    for comp in data.components:
        position = comp.position_code.strip()
        if not position:
            skipped += 1
            continue
        valid_comps.append((position, comp))

    if not valid_comps:
        pass  # nothing to import
    else:
        # 2a-PRE. Pre-fetch die_components existentes para este die — match
        # por (position_code, revision_code). UNIQUE constraint
        # uq_die_components incluye los 3 campos; si solo filtramos por
        # position_code colisionamos cuando hay varias revisiones del mismo
        # punzón. Pre-computar revision_code aquí.
        lookup_keys = [
            {
                "p": pos,
                "r": _revision_code_from_version(comp.version),
            }
            for pos, comp in valid_comps
        ]
        lookup_json = _json.dumps(lookup_keys)
        existing_rows = db.execute_query("""
            SELECT dc.position_code, dc.revision_code, CAST(dc.id AS NVARCHAR(36)) AS id
            FROM engineering.die_components dc
            INNER JOIN OPENJSON(?) WITH (
                p NVARCHAR(20) '$.p',
                r NVARCHAR(2)  '$.r'
            ) k ON dc.position_code = k.p AND dc.revision_code = k.r
            WHERE dc.die_id = ?
        """, [lookup_json, die_id])
        existing_map = {(row["position_code"], row["revision_code"]): row["id"] for row in existing_rows}

        # Separar en to_update y to_insert con TODOS los campos resueltos
        # desde plantilla Recanvis + lookup master tables.
        to_update = []
        to_insert = []
        comp_id_map: dict = {}  # position -> comp_def_id
        for position, comp in valid_comps:
            tipo_es = (comp.tipo_componente or "otro").lower().strip()
            category_en = TIPO_ES_TO_EN.get(tipo_es, "other")
            revision_code = _revision_code_from_version(comp.version)
            material_id = _lookup_material(comp.material)
            coating_id = _lookup_coating(comp.recubrimiento)
            supplier_id, supplier_ref = _lookup_supplier(getattr(comp, "proveedor", None))
            hardness_spec = _hardness_spec(comp.dureza_hrc)
            # surface_finish_spec: solo si no resuelve coating_id, capturar
            # texto del recubrimiento como fallback IATF (texto libre).
            surface_finish_spec = None
            if comp.recubrimiento and not coating_id:
                surface_finish_spec = comp.recubrimiento[:30]
            volume_mm3 = comp.volumen_cm3 * 1000.0 if comp.volumen_cm3 else None
            surface_area_mm2 = comp.area_total_cm2 * 100.0 if comp.area_total_cm2 else None
            payload_row = {
                "id": "",  # se asigna abajo
                "position": position,
                "revision_code": revision_code,
                "category": category_en,
                "description": (comp.visi_body_name or position)[:500],
                "quantity": comp.cantidad or 1,
                "visi_body_name": (comp.visi_body_name or "")[:200],
                "material_id": material_id or "",
                "coating_id": coating_id or "",
                "supplier_id": supplier_id or "",
                "supplier_ref": supplier_ref or "",
                "hardness_spec": hardness_spec or "",
                "surface_finish_spec": surface_finish_spec or "",
                "bbox_x_mm": comp.bbox_x_mm,
                "bbox_y_mm": comp.bbox_y_mm,
                "bbox_z_mm": comp.bbox_z_mm,
                "nominal_length_mm": comp.bbox_z_mm or 0,
                "volume_mm3": volume_mm3,
                "surface_area_mm2": surface_area_mm2,
                "cutting_perimeter_mm": comp.cutting_perimeter_mm,
                "exterior_perimeter_mm": comp.exterior_perimeter_mm,
            }
            key = (position, revision_code)
            if key in existing_map:
                comp_def_id = existing_map[key]
                comp_id_map[position] = comp_def_id
                payload_row["id"] = comp_def_id
                to_update.append(payload_row)
            else:
                comp_def_id = str(uuid4())
                comp_id_map[position] = comp_def_id
                payload_row["id"] = comp_def_id
                to_insert.append(payload_row)

        # Bulk UPDATE die_components — enriquecido con TODOS los fields
        # Recanvis (visi metadata + material/coating/supplier + geometría).
        # Solo actualiza no-NULL/no-vacío para preservar valores manuales del
        # Director (NULLIF + COALESCE en el UPDATE).
        _openjson_schema = """
            id                    NVARCHAR(36)  '$.id',
            position              NVARCHAR(20)  '$.position',
            revision_code         NVARCHAR(2)   '$.revision_code',
            category              NVARCHAR(30)  '$.category',
            description           NVARCHAR(500) '$.description',
            quantity              INT           '$.quantity',
            visi_body_name        NVARCHAR(200) '$.visi_body_name',
            material_id           NVARCHAR(36)  '$.material_id',
            coating_id            NVARCHAR(36)  '$.coating_id',
            supplier_id           NVARCHAR(36)  '$.supplier_id',
            supplier_ref          NVARCHAR(50)  '$.supplier_ref',
            hardness_spec         NVARCHAR(30)  '$.hardness_spec',
            surface_finish_spec   NVARCHAR(30)  '$.surface_finish_spec',
            bbox_x_mm             FLOAT         '$.bbox_x_mm',
            bbox_y_mm             FLOAT         '$.bbox_y_mm',
            bbox_z_mm             FLOAT         '$.bbox_z_mm',
            nominal_length_mm     FLOAT         '$.nominal_length_mm',
            volume_mm3            FLOAT         '$.volume_mm3',
            surface_area_mm2      FLOAT         '$.surface_area_mm2',
            cutting_perimeter_mm  FLOAT         '$.cutting_perimeter_mm',
            exterior_perimeter_mm FLOAT         '$.exterior_perimeter_mm'
        """

        if to_update:
            upd_json = _json.dumps(to_update)
            # IATF: revision_code NO se sobrescribe en UPDATE. Es histórico,
            # inmutable post-creación (parte del smart_code MDCT POS-TRQ-REV-LOTE).
            # Si Director sube revisión: nueva fila vía INSERT, no UPDATE.
            db.execute_non_query(f"""
                UPDATE tgt
                SET tgt.component_category = COALESCE(NULLIF(src.category, ''), tgt.component_category),
                    tgt.description        = COALESCE(NULLIF(src.description, ''), tgt.description),
                    tgt.quantity           = COALESCE(NULLIF(src.quantity, 0), tgt.quantity, 1),
                    tgt.visi_body_name     = COALESCE(NULLIF(src.visi_body_name, ''), tgt.visi_body_name),
                    tgt.material_id        = COALESCE(TRY_CAST(NULLIF(src.material_id, '') AS UNIQUEIDENTIFIER), tgt.material_id),
                    tgt.coating_id         = COALESCE(TRY_CAST(NULLIF(src.coating_id, '') AS UNIQUEIDENTIFIER), tgt.coating_id),
                    tgt.supplier_id        = COALESCE(TRY_CAST(NULLIF(src.supplier_id, '') AS UNIQUEIDENTIFIER), tgt.supplier_id),
                    tgt.supplier_ref       = COALESCE(NULLIF(src.supplier_ref, ''), tgt.supplier_ref),
                    tgt.hardness_spec      = COALESCE(NULLIF(src.hardness_spec, ''), tgt.hardness_spec),
                    tgt.surface_finish_spec= COALESCE(NULLIF(src.surface_finish_spec, ''), tgt.surface_finish_spec),
                    tgt.bbox_x_mm          = COALESCE(src.bbox_x_mm, tgt.bbox_x_mm),
                    tgt.bbox_y_mm          = COALESCE(src.bbox_y_mm, tgt.bbox_y_mm),
                    tgt.bbox_z_mm          = COALESCE(src.bbox_z_mm, tgt.bbox_z_mm),
                    tgt.nominal_length_mm  = COALESCE(NULLIF(src.nominal_length_mm, 0), tgt.nominal_length_mm),
                    tgt.volume_mm3         = COALESCE(src.volume_mm3, tgt.volume_mm3),
                    tgt.surface_area_mm2   = COALESCE(src.surface_area_mm2, tgt.surface_area_mm2),
                    tgt.cutting_perimeter_mm  = COALESCE(src.cutting_perimeter_mm, tgt.cutting_perimeter_mm),
                    tgt.exterior_perimeter_mm = COALESCE(src.exterior_perimeter_mm, tgt.exterior_perimeter_mm),
                    tgt.geometry_source    = 'VISI',
                    tgt.geometry_updated_at= SYSDATETIME(),
                    tgt.visi_last_sync_at  = SYSDATETIME(),
                    tgt.modified_at        = SYSDATETIME(),
                    tgt.modified_by        = ?
                FROM engineering.die_components tgt
                INNER JOIN OPENJSON(?) WITH ({_openjson_schema}) src
                    ON tgt.id = CAST(src.id AS UNIQUEIDENTIFIER)
            """, [staff_id, upd_json])

        # Bulk INSERT die_components nuevos con TODOS los campos resueltos.
        if to_insert:
            ins_json = _json.dumps(to_insert)
            db.execute_non_query(f"""
                INSERT INTO engineering.die_components
                    (id, die_id, position_code, revision_code, component_category,
                     description, nominal_length_mm, quantity,
                     visi_body_name, visi_last_sync_at,
                     material_id, coating_id, supplier_id, supplier_ref,
                     hardness_spec, surface_finish_spec,
                     bbox_x_mm, bbox_y_mm, bbox_z_mm,
                     volume_mm3, surface_area_mm2,
                     cutting_perimeter_mm, exterior_perimeter_mm,
                     geometry_source, geometry_updated_at,
                     created_by)
                SELECT CAST(j.id AS UNIQUEIDENTIFIER),
                       CAST(? AS UNIQUEIDENTIFIER),
                       j.position,
                       j.revision_code,
                       j.category,
                       j.description,
                       NULLIF(j.nominal_length_mm, 0),
                       j.quantity,
                       j.visi_body_name,
                       SYSDATETIME(),
                       TRY_CAST(NULLIF(j.material_id, '') AS UNIQUEIDENTIFIER),
                       TRY_CAST(NULLIF(j.coating_id, '') AS UNIQUEIDENTIFIER),
                       TRY_CAST(NULLIF(j.supplier_id, '') AS UNIQUEIDENTIFIER),
                       NULLIF(j.supplier_ref, ''),
                       NULLIF(j.hardness_spec, ''),
                       NULLIF(j.surface_finish_spec, ''),
                       j.bbox_x_mm, j.bbox_y_mm, j.bbox_z_mm,
                       j.volume_mm3, j.surface_area_mm2,
                       j.cutting_perimeter_mm, j.exterior_perimeter_mm,
                       'VISI', SYSDATETIME(),
                       ?
                FROM OPENJSON(?) WITH ({_openjson_schema}) j
            """, [die_id, staff_id, ins_json])

        # Clasificar componentes con/sin geometria
        with_geo = []
        without_geo = []
        for position, comp in valid_comps:
            has_geometry_data = any([
                comp.bbox_x_mm, comp.bbox_y_mm, comp.bbox_z_mm,
                comp.cutting_perimeter_mm, comp.exterior_perimeter_mm,
                comp.volumen_cm3, comp.area_total_cm2,
            ])
            if has_geometry_data:
                with_geo.append((position, comp))
            else:
                without_geo.append((position, comp))

        # Los sin geometria cuentan como importados directamente
        imported += len(without_geo)

        if with_geo:
            geo_comp_ids = [comp_id_map[pos] for pos, _ in with_geo]

            # 2b. Bulk deactivate part_analysis previos — 1 query vs N
            ids_json = _json.dumps([{"id": cid} for cid in geo_comp_ids])
            db.execute_non_query("""
                UPDATE engineering.part_analysis
                SET is_active = 0
                WHERE die_id = ?
                  AND component_def_id IN (
                      SELECT CAST(j.id AS UNIQUEIDENTIFIER)
                      FROM OPENJSON(?) WITH (id NVARCHAR(36) '$.id') j
                  )
            """, [die_id, ids_json])

            # 2c. Bulk INSERT part_analysis — 1 query vs N
            pa_rows = []
            for position, comp in with_geo:
                comp_def_id = comp_id_map[position]
                pa_rows.append({
                    "comp_id": comp_def_id,
                    "bbox_x": comp.bbox_x_mm,
                    "bbox_y": comp.bbox_y_mm,
                    "bbox_z": comp.bbox_z_mm,
                    "volume": comp.volumen_cm3,
                    "area": comp.area_total_cm2,
                    "cut_peri": comp.cutting_perimeter_mm,
                    "ext_peri": comp.exterior_perimeter_mm,
                    "color_id": comp.color_visi_id or "",
                    "body_name": comp.visi_body_name or "",
                    "num_faces": comp.num_faces or 0,
                    "material": comp.material or "",
                    "hardness": str(comp.dureza_hrc) if comp.dureza_hrc else "",
                    "surface": comp.tratamiento_termico or "",
                })
                imported += 1
                if comp.cutting_perimeter_mm and comp.cutting_perimeter_mm > 0:
                    perimeters_stored += 1

            pa_json = _json.dumps(pa_rows)
            # part_analysis NO tiene cutting_perimeter_mm / exterior_perimeter_mm /
            # visi_color_id / visi_body_name / num_faces — esas son de
            # engineering.die_components. Aquí solo las columnas que existen
            # en part_analysis (raw_volume_cm3, wire_cut_perimeter_mm, etc.).
            db.execute_non_query("""
                INSERT INTO engineering.part_analysis
                    (component_def_id, die_id,
                     bbox_x_mm, bbox_y_mm, bbox_z_mm,
                     raw_volume_cm3, total_surface_area_cm2,
                     wire_cut_perimeter_mm,
                     material_grade, hardness_spec, surface_treatment,
                     source_type, analyzed_by, analyzed_at, is_active)
                SELECT CAST(j.comp_id AS UNIQUEIDENTIFIER),
                       CAST(? AS UNIQUEIDENTIFIER),
                       j.bbox_x, j.bbox_y, j.bbox_z,
                       j.volume, j.area,
                       j.cut_peri,
                       NULLIF(j.material, ''),
                       NULLIF(j.hardness, ''),
                       NULLIF(j.surface, ''),
                       'visi_full_import', ?, SYSDATETIME(), 1
                FROM OPENJSON(?) WITH (
                    comp_id   NVARCHAR(36)  '$.comp_id',
                    bbox_x    FLOAT         '$.bbox_x',
                    bbox_y    FLOAT         '$.bbox_y',
                    bbox_z    FLOAT         '$.bbox_z',
                    volume    FLOAT         '$.volume',
                    area      FLOAT         '$.area',
                    cut_peri  FLOAT         '$.cut_peri',
                    material  NVARCHAR(200) '$.material',
                    hardness  NVARCHAR(100) '$.hardness',
                    surface   NVARCHAR(200) '$.surface'
                ) j
            """, [die_id, staff_id, pa_json])

        # 2d. Imágenes: I/O disco + SHA256 por archivo (no es N+1 BD puro).
        # Pre-fetch todos los SHA256 existentes para este die en 1 query para
        # evitar el SELECT COUNT(*) individual dentro del loop.
        existing_sha_rows = db.execute_query("""
            SELECT CAST(ei.entity_id AS NVARCHAR(36)) AS entity_id, ei.sha256_hash
            FROM master.entity_images ei
            WHERE ei.entity_type = 'componente'
              AND ei.is_active = 1
              AND ei.entity_id IN (
                  SELECT CAST(j.id AS UNIQUEIDENTIFIER)
                  FROM OPENJSON(?) WITH (id NVARCHAR(36) '$.id') j
              )
        """, [_json.dumps([{"id": cid} for cid in comp_id_map.values()])])
        existing_sha_set = {(row["entity_id"], row["sha256_hash"]) for row in existing_sha_rows}

        img_update_rows = []  # (rel_path, comp_def_id) para bulk UPDATE visi_image_path al final

        for position, comp in valid_comps:
            comp_def_id = comp_id_map[position]
            img_path = comp.image_path or ""
            if not img_path:
                continue
            img_path_norm = img_path.replace("/", os.sep).replace("\\", os.sep)
            if not os.path.isfile(img_path_norm):
                continue
            file_size = os.path.getsize(img_path_norm)
            sha256 = hashlib.sha256()
            with open(img_path_norm, "rb") as fh:
                for chunk in iter(lambda: fh.read(8192), b""):
                    sha256.update(chunk)
            sha_hex = sha256.hexdigest()

            if (comp_def_id, sha_hex) in existing_sha_set:
                continue

            rel_path = img_path.replace("\\", "/")
            marker = "/storage/"
            idx = rel_path.find(marker)
            if idx >= 0:
                rel_path = rel_path[idx + 1:]

            db.execute_non_query(
                """INSERT INTO master.entity_images
                   (entity_type, entity_id, image_type, file_name, file_path,
                    file_size_bytes, mime_type, sha256_hash, is_primary,
                    alt_text, created_by)
                   VALUES ('componente', ?, 'render_3d', ?, ?, ?, 'image/png', ?, 1, ?, ?)""",
                [
                    comp_def_id,
                    f"{position}.png", rel_path,
                    file_size, sha_hex,
                    f"{die_number} {position} vista isométrica VISI",
                    staff_id,
                ],
            )
            images_registered += 1
            img_update_rows.append({"rel_path": rel_path, "id": comp_def_id})

        # Bulk UPDATE visi_image_path — 1 query vs N
        if img_update_rows:
            img_upd_json = _json.dumps(img_update_rows)
            db.execute_non_query("""
                UPDATE tgt
                SET tgt.visi_image_path = src.rel_path
                FROM engineering.die_components tgt
                INNER JOIN OPENJSON(?) WITH (
                    id       NVARCHAR(36)   '$.id',
                    rel_path NVARCHAR(1000) '$.rel_path'
                ) src ON tgt.id = CAST(src.id AS UNIQUEIDENTIFIER)
            """, [img_upd_json])

    # 3. Registrar en visi_full_import_log
    elapsed = _time.time() - t0
    db.execute_non_query(
        """INSERT INTO engineering.visi_full_import_log
           (die_id, die_number, source_wkf_path,
            components_detected, components_imported,
            images_captured, perimeters_calculated,
            import_method, duration_seconds, imported_by)
           VALUES (?, ?, ?, ?, ?, ?, ?, 'vba_com', ?, ?)""",
        [
            die_id, die_number, data.source_file or "",
            data.total_bodies or len(data.components),
            imported, images_registered, perimeters_stored,
            round(elapsed, 2), staff_id,
        ],
    )

    logger.info(
        "Full import VISI: troquel=%s, importados=%d, imágenes=%d, perímetros=%d, "
        "omitidos=%d, tiempo=%.1fs por %s",
        die_number, imported, images_registered, perimeters_stored,
        skipped, elapsed, staff_id,
    )

    return {
        "die_number": die_number,
        "die_id": die_id,
        "imported": imported,
        "images_registered": images_registered,
        "perimeters_stored": perimeters_stored,
        "skipped": skipped,
        "duration_seconds": round(elapsed, 2),
        "message": f"{imported} componentes importados con {images_registered} imágenes y {perimeters_stored} perímetros",
    }
