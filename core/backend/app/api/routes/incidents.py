"""Rutas API para Incidencias ACR - PaverBD v27
Sistema Concilio: Analisis de Causa Raiz (ACR) con clasificacion 6M
y control de reinicio para incidencias criticas."""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, status, Depends, Query
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# -- Schemas de request ----------------------------------------------------------

class IncidentCreate(BaseModel):
    """Datos para registrar una nueva incidencia."""
    of_id: UUID
    incident_type: str = Field(..., description="Tipo: mechanical, electrical, quality, safety, process, material")
    severity: str = Field(..., description="Severidad: low, medium, high, critical")
    description: str = Field(..., min_length=10, max_length=2000)
    press_line_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    component_instance_id: Optional[UUID] = None
    of_component_phase_id: Optional[UUID] = None

class IncidentUpdate(BaseModel):
    """Campos actualizables de una incidencia."""
    root_cause: Optional[str] = None
    root_cause_category: Optional[str] = Field(
        None,
        description="Categoria 6M: man, machine, method, material, measurement, environment"
    )
    corrective_action: Optional[str] = None
    preventive_action: Optional[str] = None
    description: Optional[str] = None
    severity: Optional[str] = None
    notes: Optional[str] = None

class IncidentResolveRequest(BaseModel):
    """Datos obligatorios para resolver una incidencia (ACR Concilio)."""
    root_cause: str = Field(..., min_length=10, description="Causa raiz (obligatorio segun Concilio ACR)")
    root_cause_category: str = Field(
        ...,
        description="Categoria 6M: man, machine, method, material, measurement, environment"
    )
    corrective_action: str = Field(..., min_length=5)
    preventive_action: Optional[str] = None

# -- Constantes ------------------------------------------------------------------

_VALID_SEVERITIES = {"low", "medium", "high", "critical"}
_VALID_INCIDENT_TYPES = {"mechanical", "electrical", "quality", "safety", "process", "material"}
_VALID_6M_CATEGORIES = {"man", "machine", "method", "material", "measurement", "environment"}

_INCIDENT_UPDATE_FIELDS = {
    "root_cause", "root_cause_category", "corrective_action",
    "preventive_action", "description", "severity", "notes",
}

# -- Helpers ---------------------------------------------------------------------

@catch_api_errors
def _get_incident_or_404(db: Database, incident_id: UUID) -> dict:
    """Obtiene incidencia activa o lanza 404."""
    result = db.execute_query(
        "SELECT id, status, severity, of_id, company_id FROM maintenance.of_incidents WHERE id = ? AND is_active = 1",
        [str(incident_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Incidencia no encontrada")
    return result[0]

# -- Endpoints: CRUD -------------------------------------------------------------

@router.get("/")
@catch_api_errors
def list_incidents(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status_filter: Optional[str] = Query(None, alias="status"),
    severity: Optional[str] = None,
    of_id: Optional[UUID] = None,
    press_line_id: Optional[UUID] = None,
    incident_type: Optional[str] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar incidencias con filtros y paginacion (RLS por company_id)."""
    conditions = ["i.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "i.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status_filter:
        conditions.append("i.status = ?")
        params.append(status_filter)
    if severity:
        conditions.append("i.severity = ?")
        params.append(severity)
    if of_id:
        conditions.append("i.of_id = ?")
        params.append(str(of_id))
    if press_line_id:
        conditions.append("i.press_line_id = ?")
        params.append(str(press_line_id))
    if incident_type:
        conditions.append("i.incident_type = ?")
        params.append(incident_type)
    if date_from:
        conditions.append("i.detected_at >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("i.detected_at <= ?")
        params.append(date_to)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    # SCHEMA FIX (Group D): incident_number column mapping for maintenance.of_incidents
    # The actual table stores incident_number as a distinct column, not derived from id
    sql = f"""
        SELECT i.id, i.incident_number, i.of_id, i.incident_type, i.severity,
               i.status, i.description, i.detected_at, i.resolved_at,
               i.root_cause_category, i.requires_restart_approval, CASE WHEN i.restart_approved_by IS NOT NULL THEN 1 ELSE 0 END AS restart_approved,
               o.of_number,
               pl.name AS press_line_name,
               CONCAT(det.first_name, ' ', det.last_name) AS detected_by_name,
               CONCAT(res.first_name, ' ', res.last_name) AS resolved_by_name
        FROM maintenance.of_incidents i
        JOIN maintenance.manufacturing_orders o ON o.id = i.of_id
        LEFT JOIN engineering.press_lines pl ON pl.id = i.press_line_id
        LEFT JOIN box00_adn.staff det ON det.id = i.detected_by
        LEFT JOIN box00_adn.staff res ON res.id = i.resolved_by
        WHERE {where}
        ORDER BY
            CASE i.severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2
                            WHEN 'medium' THEN 3 ELSE 4 END,
            i.detected_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])

    count_sql = f"SELECT COUNT(*) FROM maintenance.of_incidents i WHERE {where}"
    count_params = params[:-2]
    total = db.execute_scalar(count_sql, count_params) or 0
    items = db.execute_query(sql, params)

    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/stats")
@catch_api_errors
def get_incident_stats(
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Estadisticas de incidencias: por tipo, severidad, linea de prensa, tiempo medio de resolucion."""
    conditions = ["i.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "i.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if date_from:
        conditions.append("i.detected_at >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("i.detected_at <= ?")
        params.append(date_to)

    where = " AND ".join(conditions)

    # Por tipo
    by_type = db.execute_query("""
        SELECT i.incident_type, COUNT(*) AS count
        FROM maintenance.of_incidents i
        WHERE """ + where + """
        GROUP BY i.incident_type
        ORDER BY count DESC
    """, params)

    # Por severidad
    by_severity = db.execute_query("""
        SELECT i.severity, COUNT(*) AS count
        FROM maintenance.of_incidents i
        WHERE """ + where + """
        GROUP BY i.severity
    """, params)

    # Por linea de prensa
    by_press_line = db.execute_query("""
        SELECT pl.name AS press_line_name, COUNT(*) AS count
        FROM maintenance.of_incidents i
        LEFT JOIN engineering.press_lines pl ON pl.id = i.press_line_id
        WHERE """ + where + """
        GROUP BY pl.name
        ORDER BY count DESC
    """, params)

    # Tiempo medio de resolucion (solo incidencias resueltas)
    avg_resolution = db.execute_scalar("""
        SELECT AVG(DATEDIFF(MINUTE, i.detected_at, i.resolved_at))
        FROM maintenance.of_incidents i
        WHERE """ + where + """ AND i.status IN ('resolved', 'closed') AND i.resolved_at IS NOT NULL
    """, params)

    # Totales rapidos
    total_open = db.execute_scalar("""
        SELECT COUNT(*) FROM maintenance.of_incidents i
        WHERE """ + where + """ AND i.status IN ('open', 'investigating')
    """, params) or 0

    total_all = db.execute_scalar("""
        SELECT COUNT(*) FROM maintenance.of_incidents i WHERE """ + where + """
    """, params) or 0

    return {
        "total": total_all,
        "total_open": total_open,
        "by_type": by_type,
        "by_severity": by_severity,
        "by_press_line": by_press_line,
        "avg_resolution_minutes": float(avg_resolution) if avg_resolution else None,
    }

@router.get("/rca/{rca_id}/nodes")
@catch_api_errors
def list_rca_nodes(rca_id: UUID, db: Database = Depends(get_db),
                   current_user: dict = Depends(get_current_user)):
    f"""Nodos del arbol RCA (ordenados por nivel y jerarquia)."""
    # FIX 2.13: RLS filter for both RCA check and nodes query (consistent alias "rca." for analysis table)
    rls_sql_rca, rls_params_rca = rls_company_filter(current_user, "rca.")
    existing = db.execute_query(
        "SELECT id FROM maintenance.incident_rca_analysis rca WHERE rca.id = ? AND rca.is_active = 1 AND " + rls_sql_rca,
        [str(rca_id)] + rls_params_rca
    )
    if not existing:
        raise HTTPException(404, "Analisis RCA no encontrado")

    # Nodes query uses "n." alias for RLS
    rls_sql_n, rls_params_n = rls_company_filter(current_user, "n.")

    return db.execute_query("""
        SELECT n.id, n.parent_node_id, n.node_level, n.ishikawa_branch,
               n.description, n.is_root_cause, n.evidence, n.evidence_type,
               n.verified_at, n.created_at,
               CONCAT(vb.first_name, ' ', vb.last_name) as verified_by_name
        FROM maintenance.incident_rca_nodes n
        LEFT JOIN box00_adn.staff vb ON vb.id = n.verified_by
        WHERE n.rca_id = ? AND n.is_active = 1
        AND """ + rls_sql_n + """
        ORDER BY n.node_level, n.created_at
    """, [str(rca_id)] + rls_params_n)

@router.get("/{incident_id}")
@catch_api_errors
def get_incident(
    incident_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle completo de una incidencia."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "i.")
    sql = f"""
        SELECT i.*,
               o.of_number,
               d.die_number,
               pl.name AS press_line_name,
               ci.barcode_id AS component_barcode,
               CONCAT(det.first_name, ' ', det.last_name) AS detected_by_name,
               CONCAT(res.first_name, ' ', res.last_name) AS resolved_by_name,
               CONCAT(app.first_name, ' ', app.last_name) AS restart_approved_by_name
        FROM maintenance.of_incidents i
        JOIN maintenance.manufacturing_orders o ON o.id = i.of_id
        LEFT JOIN engineering.dies d ON d.id = i.die_id
        LEFT JOIN engineering.press_lines pl ON pl.id = i.press_line_id
        LEFT JOIN engineering.component_instances ci ON ci.id = i.component_instance_id
        LEFT JOIN box00_adn.staff det ON det.id = i.detected_by
        LEFT JOIN box00_adn.staff res ON res.id = i.resolved_by
        LEFT JOIN box00_adn.staff app ON app.id = i.restart_approved_by
        WHERE i.id = ? AND i.is_active = 1
    AND {rls_sql}
    """
    result = db.execute_query(sql, [str(incident_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Incidencia no encontrada")
    return result[0]

@router.post("/", status_code=201)
@catch_api_errors
def create_incident(
    data: IncidentCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(1)),
):
    """Crear nueva incidencia. Si severidad=critical, requiere aprobacion de reinicio."""
    # Validar tipo y severidad
    if data.incident_type not in _VALID_INCIDENT_TYPES:
        raise HTTPException(
            status_code=400,
            detail=f"Tipo de incidencia invalido: '{data.incident_type}'. "
                   f"Validos: {', '.join(sorted(_VALID_INCIDENT_TYPES))}"
        )
    if data.severity not in _VALID_SEVERITIES:
        raise HTTPException(
            status_code=400,
            detail=f"Severidad invalida: '{data.severity}'. Validos: {', '.join(sorted(_VALID_SEVERITIES))}"
        )

    # Verificar que la OF existe
    of = db.execute_query(
        "SELECT id, company_id FROM maintenance.manufacturing_orders WHERE id = ? AND is_active = 1",
        [str(data.of_id)]
    )
    if not of:
        raise HTTPException(status_code=404, detail="Orden de fabricacion no encontrada")

    # FIX 2.12: Generar numero de incidencia atomicamente usando SEQUENCE
    # Formato: INC-{YYYY}-{NNNNN} (atomic SEQUENCE-based generation)
    from datetime import datetime
    import uuid
    current_year = datetime.now().year

    try:
        # Get next value from SEQUENCE (atomic, no race condition)
        next_seq = db.execute_scalar(
            "SELECT NEXT VALUE FOR maintenance.seq_incident_numbers"
        )
        incident_number = f"INC-{current_year}-{next_seq:05d}"
    except (TypeError, ValueError) as e:
        logger.debug("SEQUENCE format error: %s", str(e))
        uuid_prefix = str(uuid.uuid4())[:5].upper()
        incident_number = f"INC-{current_year}-{uuid_prefix}"
    except Exception as e:
        logger.warning("SEQUENCE unavailable, using UUID fallback: %s", str(e))
        uuid_prefix = str(uuid.uuid4())[:5].upper()
        incident_number = f"INC-{current_year}-{uuid_prefix}"

    # Incidencias criticas requieren aprobacion de reinicio
    requires_restart = data.severity == "critical"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, incident_number NVARCHAR(50));
        INSERT INTO maintenance.of_incidents
            (company_id, incident_number, of_id, incident_type, severity,
             description, press_line_id, die_id, component_instance_id,
             of_component_phase_id,
             detected_at, detected_by, status, requires_restart_approval, created_by)
        OUTPUT INSERTED.id, INSERTED.incident_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, SYSDATETIME(), ?, 'open', ?, ?)
                SELECT id, incident_number FROM @tmp;
    """
    params = [
        of[0]["company_id"], incident_number, str(data.of_id),
        data.incident_type, data.severity, data.description,
        str(data.press_line_id) if data.press_line_id else None,
        str(data.die_id) if data.die_id else None,
        str(data.component_instance_id) if data.component_instance_id else None,
        str(data.of_component_phase_id) if data.of_component_phase_id else None,
        current_user["staff_id"], requires_restart, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)

    logger.info(
        "Incidencia %s creada (severidad: %s, tipo: %s) por %s",
        incident_number, data.severity, data.incident_type, current_user["email"]
    )

    response = {
        "id": result[0]["id"],
        "incident_number": result[0]["incident_number"],
        "requires_restart_approval": requires_restart,
    }
    if requires_restart:
        response["warning"] = "Incidencia CRITICA: se requiere aprobacion de gerencia para reiniciar la maquina"

    return response

@router.put("/{incident_id}")
@catch_api_errors
def update_incident(
    incident_id: UUID,
    data: IncidentUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar incidencia (agregar causa raiz, acciones correctivas, etc.)."""
    incident = _get_incident_or_404(db, incident_id)

    if incident["status"] == "closed":
        raise HTTPException(status_code=400, detail="No se puede modificar una incidencia cerrada")

    # Validar categoria 6M si se proporciona
    dump = data.model_dump(exclude_unset=True)
    if "root_cause_category" in dump and dump["root_cause_category"] not in _VALID_6M_CATEGORIES:
        raise HTTPException(
            status_code=400,
            detail=f"Categoria 6M invalida: '{dump['root_cause_category']}'. "
                   f"Validas: {', '.join(sorted(_VALID_6M_CATEGORIES))}"
        )

    updates = []
    params = []
    for field, value in dump.items():
        if field not in _INCIDENT_UPDATE_FIELDS:
            continue
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(incident_id))

    sql = f"UPDATE maintenance.of_incidents SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    return {"message": "Incidencia actualizada"}

# -- Endpoints: Flujo de resolucion -----------------------------------------------

@router.post("/{incident_id}/resolve")
@catch_api_errors
def resolve_incident(
    incident_id: UUID,
    data: IncidentResolveRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Resolver incidencia. Causa raiz obligatoria segun protocolo Concilio ACR."""
    incident = _get_incident_or_404(db, incident_id)

    if incident["status"] not in ("open", "investigating"):
        raise HTTPException(
            status_code=400,
            detail=f"Solo se pueden resolver incidencias abiertas o en investigacion. Estado: '{incident['status']}'"
        )

    if data.root_cause_category not in _VALID_6M_CATEGORIES:
        raise HTTPException(
            status_code=400,
            detail=f"Categoria 6M invalida: '{data.root_cause_category}'. "
                   f"Validas: {', '.join(sorted(_VALID_6M_CATEGORIES))}"
        )

    sql = """
        UPDATE maintenance.of_incidents
        SET status = 'resolved', root_cause = ?, root_cause_category = ?,
            corrective_action = ?, preventive_action = ?,
            resolved_at = SYSDATETIME(), resolved_by = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        data.root_cause, data.root_cause_category,
        data.corrective_action, data.preventive_action,
        current_user["staff_id"], current_user["staff_id"], str(incident_id),
    ])

    logger.info("Incidencia %s resuelta. Categoria 6M: %s", incident_id, data.root_cause_category)
    return {"message": "Incidencia resuelta", "status": "resolved"}

@router.post("/{incident_id}/close")
@catch_api_errors
def close_incident(
    incident_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Cerrar incidencia resuelta. Requiere nivel de supervisor."""
    incident = _get_incident_or_404(db, incident_id)

    if incident["status"] != "resolved":
        raise HTTPException(
            status_code=400,
            detail=f"Solo se pueden cerrar incidencias resueltas. Estado actual: '{incident['status']}'"
        )

    sql = """
        UPDATE maintenance.of_incidents
        SET status = 'closed', closed_at = SYSDATETIME(), closed_by = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], current_user["staff_id"], str(incident_id)])

    logger.info("Incidencia %s cerrada por supervisor %s", incident_id, current_user["email"])
    return {"message": "Incidencia cerrada", "status": "closed"}

@router.post("/{incident_id}/approve-restart")
@catch_api_errors
def approve_restart(
    incident_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Aprobar reinicio de maquina tras incidencia critica. Requiere nivel gerente (4+)."""
    incident = _get_incident_or_404(db, incident_id)

    if incident["severity"] != "critical":
        raise HTTPException(
            status_code=400,
            detail="La aprobacion de reinicio solo aplica a incidencias criticas"
        )

    # Verificar que requiere aprobacion
    full = db.execute_query(
        "SELECT requires_restart_approval, restart_approved_by FROM maintenance.of_incidents WHERE id = ?",
        [str(incident_id)]
    )
    if not full[0].get("requires_restart_approval"):
        raise HTTPException(status_code=400, detail="Esta incidencia no requiere aprobacion de reinicio")
    if full[0].get("restart_approved_by"):
        raise HTTPException(status_code=400, detail="El reinicio ya fue aprobado previamente")

    sql = """
        UPDATE maintenance.of_incidents
        SET restart_approved_by = ?, restart_approved_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], current_user["staff_id"], str(incident_id)])

    logger.info(
        "Reinicio aprobado para incidencia critica %s por gerente %s",
        incident_id, current_user["email"]
    )
    return {"message": "Reinicio de maquina aprobado", "approved_by": current_user["full_name"]}

# ══════════════════════════════════════════════════════════════
# RCA - ANALISIS DE CAUSA RAIZ (IATF 16949)
# ══════════════════════════════════════════════════════════════

_VALID_RCA_METHODOLOGIES = {"5_whys", "ishikawa", "pareto", "8d"}
_VALID_RCA_STATUS = {"draft", "in_progress", "validated", "closed"}
_VALID_ISHIKAWA_BRANCHES = {"man", "machine", "method", "material", "measurement", "environment"}
_VALID_EVIDENCE_TYPES = {"document", "photo", "measurement", "testimony"}

class RCACreate(BaseModel):
    methodology: str
    lead_analyst_id: Optional[str] = None
    conclusion: Optional[str] = None

class RCAUpdate(BaseModel):
    analysis_status: Optional[str] = None
    conclusion: Optional[str] = None
    lead_analyst_id: Optional[str] = None

class RCANodeCreate(BaseModel):
    parent_node_id: Optional[str] = None
    node_level: int = Field(..., ge=1, le=10)
    ishikawa_branch: Optional[str] = None
    description: str = Field(..., min_length=5, max_length=1000)
    is_root_cause: bool = False
    evidence: Optional[str] = None
    evidence_type: Optional[str] = None

class RCANodeUpdate(BaseModel):
    description: Optional[str] = None
    is_root_cause: Optional[bool] = None
    evidence: Optional[str] = None
    evidence_type: Optional[str] = None

@router.get("/{incident_id}/rca")
@catch_api_errors
def list_rca(incident_id: UUID, db: Database = Depends(get_db),
             current_user: dict = Depends(get_current_user)):
    f"""Lista analisis RCA de un incidente."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "n.")
    _get_incident_or_404(db, incident_id)
    return db.execute_query("""
        SELECT rca.id, rca.methodology, rca.analysis_status, rca.conclusion,
               rca.validated_at, rca.created_at,
               CONCAT(la.first_name, ' ', la.last_name) as lead_analyst_name,
               CONCAT(vb.first_name, ' ', vb.last_name) as validated_by_name,
               (SELECT COUNT(*) FROM maintenance.incident_rca_nodes n
                WHERE n.rca_id = rca.id AND n.is_active = 1) as node_count,
               (SELECT COUNT(*) FROM maintenance.incident_rca_nodes n
                WHERE n.rca_id = rca.id AND n.is_root_cause = 1 AND n.is_active = 1) as root_cause_count
        FROM maintenance.incident_rca_analysis rca
        LEFT JOIN box00_adn.staff la ON la.id = rca.lead_analyst_id
        LEFT JOIN box00_adn.staff vb ON vb.id = rca.validated_by
        WHERE rca.incident_id = ? AND rca.is_active = 1
                AND """ + rls_sql + """
        ORDER BY rca.created_at DESC
    """, [str(incident_id)] + rls_params)

@router.post("/{incident_id}/rca", status_code=201)
@catch_api_errors
def create_rca(incident_id: UUID, data: RCACreate, db: Database = Depends(get_db),
               current_user: dict = Depends(require_security_level(2))):
    """Crear analisis RCA para un incidente."""
    incident = _get_incident_or_404(db, incident_id)

    if data.methodology not in _VALID_RCA_METHODOLOGIES:
        raise HTTPException(400, f"Metodologia invalida. Validas: {', '.join(sorted(_VALID_RCA_METHODOLOGIES))}")

    # Verificar no existe ya con la misma metodologia
    existing = db.execute_query(
        "SELECT id FROM maintenance.incident_rca_analysis WHERE incident_id = ? AND methodology = ? AND is_active = 1",
        [str(incident_id), data.methodology]
    )
    if existing:
        raise HTTPException(400, f"Ya existe un analisis {data.methodology} para esta incidencia")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.incident_rca_analysis
            (incident_id, methodology, lead_analyst_id, conclusion,
             company_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [str(incident_id), data.methodology, data.lead_analyst_id,
          data.conclusion, incident["company_id"], current_user["staff_id"]])

    logger.info("RCA %s creado para incidente %s por %s",
                data.methodology, incident_id, current_user["email"])
    return {"id": result[0]["id"], "methodology": data.methodology}

@router.put("/rca/{rca_id}")
@catch_api_errors
def update_rca(rca_id: UUID, data: RCAUpdate, db: Database = Depends(get_db),
               current_user: dict = Depends(require_security_level(2))):
    """Actualizar analisis RCA."""
    existing = db.execute_query(
        "SELECT id, analysis_status FROM maintenance.incident_rca_analysis WHERE id = ? AND is_active = 1",
        [str(rca_id)]
    )
    if not existing:
        raise HTTPException(404, "Analisis RCA no encontrado")

    if existing[0]["analysis_status"] == "closed":
        raise HTTPException(400, "No se puede modificar un analisis cerrado")

    dump = data.model_dump(exclude_unset=True)
    if "analysis_status" in dump and dump["analysis_status"] not in _VALID_RCA_STATUS:
        raise HTTPException(400, f"Status invalido. Validos: {', '.join(sorted(_VALID_RCA_STATUS))}")

    updates = []
    params = []
    for field, value in dump.items():
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(400, "Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(rca_id))

    db.execute_non_query(
        f"UPDATE maintenance.incident_rca_analysis SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params
    )
    return {"message": "Analisis RCA actualizado"}

@router.post("/rca/{rca_id}/validate")
@catch_api_errors
def validate_rca(rca_id: UUID, db: Database = Depends(get_db),
                 current_user: dict = Depends(require_security_level(4))):
    """Validar analisis RCA (L4+ requerido)."""
    existing = db.execute_query(
        "SELECT id, analysis_status FROM maintenance.incident_rca_analysis WHERE id = ? AND is_active = 1",
        [str(rca_id)]
    )
    if not existing:
        raise HTTPException(404, "Analisis RCA no encontrado")

    if existing[0]["analysis_status"] not in ("draft", "in_progress"):
        raise HTTPException(400, f"Solo se puede validar un analisis en borrador o en progreso. Estado: '{existing[0]['analysis_status']}'")

    # Verificar que tiene al menos un nodo marcado como causa raiz
    root_count = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.incident_rca_nodes WHERE rca_id = ? AND is_root_cause = 1 AND is_active = 1",
        [str(rca_id)]
    )
    if not root_count:
        raise HTTPException(400, "El analisis debe tener al menos un nodo marcado como causa raiz antes de validar")

    db.execute_non_query("""
        UPDATE maintenance.incident_rca_analysis
        SET analysis_status = 'validated', validated_by = ?, validated_at = SYSDATETIME(),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """, [current_user["staff_id"], current_user["staff_id"], str(rca_id)])

    logger.info("RCA %s validado por L4+ %s", rca_id, current_user["email"])
    return {"message": "Analisis RCA validado", "status": "validated"}

# -- RCA Nodes (arbol) --

@router.post("/rca/{rca_id}/nodes", status_code=201)
@catch_api_errors
def create_rca_node(rca_id: UUID, data: RCANodeCreate, db: Database = Depends(get_db),
                    current_user: dict = Depends(require_security_level(2))):
    """Crear nodo en el arbol RCA."""
    rca = db.execute_query(
        "SELECT id, company_id FROM maintenance.incident_rca_analysis WHERE id = ? AND is_active = 1",
        [str(rca_id)]
    )
    if not rca:
        raise HTTPException(404, "Analisis RCA no encontrado")

    if data.ishikawa_branch and data.ishikawa_branch not in _VALID_ISHIKAWA_BRANCHES:
        raise HTTPException(400, f"Rama Ishikawa invalida. Validas: {', '.join(sorted(_VALID_ISHIKAWA_BRANCHES))}")

    if data.evidence_type and data.evidence_type not in _VALID_EVIDENCE_TYPES:
        raise HTTPException(400, f"Tipo evidencia invalido. Validos: {', '.join(sorted(_VALID_EVIDENCE_TYPES))}")

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.incident_rca_nodes
            (rca_id, parent_node_id, node_level, ishikawa_branch,
             description, is_root_cause, evidence, evidence_type,
             company_id, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """, [str(rca_id), data.parent_node_id, data.node_level,
          data.ishikawa_branch, data.description,
          1 if data.is_root_cause else 0, data.evidence, data.evidence_type,
          rca[0]["company_id"], current_user["staff_id"]])

    logger.info("RCA node creado en analisis %s por %s", rca_id, current_user["email"])
    return {"id": result[0]["id"]}

@router.put("/rca/nodes/{node_id}")
@catch_api_errors
def update_rca_node(node_id: UUID, data: RCANodeUpdate, db: Database = Depends(get_db),
                    current_user: dict = Depends(require_security_level(2))):
    """Actualizar nodo RCA (marcar causa raiz, agregar evidencia)."""
    existing = db.execute_query(
        "SELECT id FROM maintenance.incident_rca_nodes WHERE id = ? AND is_active = 1",
        [str(node_id)]
    )
    if not existing:
        raise HTTPException(404, "Nodo RCA no encontrado")

    dump = data.model_dump(exclude_unset=True)
    if "evidence_type" in dump and dump["evidence_type"] and dump["evidence_type"] not in _VALID_EVIDENCE_TYPES:
        raise HTTPException(400, f"Tipo evidencia invalido. Validos: {', '.join(sorted(_VALID_EVIDENCE_TYPES))}")

    updates = []
    params = []
    for field, value in dump.items():
        updates.append(f"{field} = ?")
        if isinstance(value, bool):
            params.append(1 if value else 0)
        else:
            params.append(value)

    if not updates:
        raise HTTPException(400, "Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(node_id))

    db.execute_non_query(
        f"UPDATE maintenance.incident_rca_nodes SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params
    )
    return {"message": "Nodo RCA actualizado"}
