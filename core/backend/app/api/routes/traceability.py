"""Rutas API para Trazabilidad de Material - PaverBD v27
Imputacion Atomica: trazabilidad de material por instancia de componente,
incluyendo dureza, espectrometria y tratamiento termico."""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, status
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()


# -- Schemas ----------------------------------------------------------------

class TraceabilityCreate(BaseModel):
    """Datos para crear un registro de trazabilidad de material."""
    component_instance_id: UUID
    material_code: str = Field(..., min_length=1, max_length=50)
    heat_lot: str = Field(..., min_length=1, max_length=100, description="Lote de colada / Heat lot")
    hardness_hrc: float = Field(..., gt=0, le=70, description="Dureza medida en HRC")
    of_id: Optional[UUID] = None
    thermal_treatment_type: Optional[str] = None
    thermal_overstock_mm: Optional[float] = None


class SpectrometryUpdate(BaseModel):
    """Resultado de verificacion por espectrometria."""
    spectrometry_result: str = Field(
        ..., min_length=2,
        description="Composicion quimica en formato JSON (C, Mn, Cr, Mo, V, etc.)"
    )


class ThermalUpdate(BaseModel):
    """Datos de validacion de tratamiento termico."""
    thermal_treatment_type: str = Field(..., min_length=1, max_length=100)
    thermal_overstock_mm: float = Field(..., ge=0)


# -- Endpoints --------------------------------------------------------------

@router.get("/")
@catch_api_errors
def list_traceability(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    component_instance_id: Optional[UUID] = None,
    of_id: Optional[UUID] = None,
    material_code: Optional[str] = None,
    spectrometry_verified: Optional[bool] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar registros de trazabilidad de material (RLS por company_id)."""
    conditions = ["1=1"]
    params = []

    # RLS: filtro por company_id a traves de la linea de prensa / die
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if component_instance_id:
        conditions.append("t.component_instance_id = ?")
        params.append(str(component_instance_id))
    if of_id:
        conditions.append("t.of_id = ?")
        params.append(str(of_id))
    if material_code:
        conditions.append("t.material_code = ?")
        params.append(material_code)
    if spectrometry_verified is not None:
        conditions.append("t.spectrometry_verified = ?")
        params.append(1 if spectrometry_verified else 0)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT t.id, t.component_instance_id, t.of_id,
               t.material_code, t.heat_lot, t.hardness_hrc,
               t.hardness_measured_at, t.hardness_measured_by,
               t.spectrometry_verified, t.spectrometry_date,
               t.spectrometry_result, t.spectrometry_operator,
               t.thermal_treatment_type, t.thermal_overstock_mm,
               t.thermal_validated, t.created_at,
               ci.barcode_id,
               mat.name AS material_name
        FROM maintenance.material_traceability t
        JOIN engineering.component_instances ci ON ci.id = t.component_instance_id
        LEFT JOIN master.materials mat ON mat.code = t.material_code
        WHERE {where}
        ORDER BY t.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.get("/validate/{component_instance_id}")
@catch_api_errors
def validate_component_readiness(
    component_instance_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Validar que una instancia de componente cumple todos los requisitos de trazabilidad.

    Comprueba: registro de trazabilidad existente, dureza registrada,
    espectrometria (si critico), tratamiento termico validado.
    Retorna estado de validacion con lista de items pendientes.
    """
    instance_id_str = str(component_instance_id)
    missing = []

    # Obtener registro de trazabilidad
    trace = db.execute_query("""
        SELECT t.id, t.hardness_hrc, t.spectrometry_verified,
               t.thermal_validated, t.thermal_treatment_type,
               ci.barcode_id,
               dc.component_category
        FROM engineering.component_instances ci
        LEFT JOIN maintenance.material_traceability t ON t.component_instance_id = ci.id
        LEFT JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        WHERE ci.id = ? AND ci.is_active = 1
    """, [instance_id_str])

    if not trace:
        raise HTTPException(status_code=404, detail="Instancia de componente no encontrada")

    row = trace[0]

    # Verificar existencia de registro de trazabilidad
    if row["id"] is None:
        missing.append("Sin registro de trazabilidad de material")
        return {
            "component_instance_id": instance_id_str,
            "barcode_id": row.get("barcode_id"),
            "is_valid": False,
            "missing_items": missing,
        }

    # Verificar dureza
    if row["hardness_hrc"] is None:
        missing.append("Dureza HRC no registrada")

    # Verificar espectrometria (obligatoria para componentes criticos: punch, die_insert)
    critical_categories = ("punch", "die_insert", "core_pin")
    category = row.get("component_category", "")
    if category in critical_categories and not row.get("spectrometry_verified"):
        missing.append(f"Espectrometria no verificada (obligatoria para categoria '{category}')")

    # Verificar tratamiento termico
    if row.get("thermal_treatment_type") and not row.get("thermal_validated"):
        missing.append("Tratamiento termico pendiente de validacion")

    is_valid = len(missing) == 0
    logger.info(
        "Validacion trazabilidad componente %s: %s (%d items pendientes)",
        instance_id_str, "OK" if is_valid else "PENDIENTE", len(missing),
    )

    return {
        "component_instance_id": instance_id_str,
        "barcode_id": row.get("barcode_id"),
        "is_valid": is_valid,
        "missing_items": missing,
    }


@router.get("/die/{die_number}")
@catch_api_errors
def die_traceability_summary(
    die_number: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Resumen de trazabilidad completa de un troquel.

    Usa la vista v_die_traceability_summary para obtener un resumen
    consolidado de materiales, tratamientos y verificaciones del troquel.
    """
    result = db.execute_query(
        """SELECT * FROM engineering.v_die_traceability_summary
           WHERE die_number = ?""",
        [die_number]
    )
    if not result:
        raise HTTPException(
            status_code=404,
            detail=f"No se encontró trazabilidad para el troquel '{die_number}'"
        )

    logger.info(
        "Trazabilidad consultada para troquel %s por %s (%d registros)",
        die_number, current_user["staff_id"], len(result),
    )
    return {
        "die_number": die_number,
        "records_count": len(result),
        "traceability": result,
    }


@router.get("/component/{instance_barcode}/lifecycle")
@catch_api_errors
def component_lifecycle(
    instance_barcode: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vida completa de un componente por su barcode.

    Obtiene todo el historial del componente: instalaciones, mantenimientos,
    afilados, tratamientos térmicos, etc., desde component_lifecycle_log.
    """
    # Verify the component instance exists (404 if not found)
    instance = db.execute_query(
        """SELECT ci.id, ci.status, ci.current_length_mm, ci.regrind_count,
                  ci.total_strokes, ci.smart_code_instance,
                  dc.position_code, dc.component_category,
                  d.die_number
           FROM engineering.component_instances ci
           LEFT JOIN engineering.die_components dc ON dc.id = ci.component_def_id
           LEFT JOIN engineering.dies d ON d.id = ci.current_die_id
           WHERE ci.barcode_id = ? AND ci.is_active = 1""",
        [instance_barcode]
    )
    if not instance:
        raise HTTPException(
            status_code=404,
            detail=f"No se encontró el componente '{instance_barcode}'"
        )

    # Fetch lifecycle events directly from component_lifecycle_log
    events = db.execute_query(
        """SELECT cll.id, cll.event_type, cll.created_at,
                  cll.strokes_at_event, cll.strokes_since_last_event,
                  cll.length_at_event_mm, cll.length_loss_mm,
                  cll.destination, cll.event_notes,
                  CONCAT(s.first_name, ' ', s.last_name) AS performed_by_name,
                  d.die_number AS event_die_number
           FROM maintenance.component_lifecycle_log cll
           JOIN engineering.component_instances ci
               ON ci.id = cll.component_instance_id
           LEFT JOIN box00_adn.staff s ON s.id = cll.performed_by
           LEFT JOIN engineering.dies d ON d.id = cll.die_id
           WHERE ci.barcode_id = ?
           ORDER BY cll.created_at ASC""",
        [instance_barcode]
    )

    logger.info(
        "Lifecycle consultado para componente %s por %s (%d eventos)",
        instance_barcode, current_user["staff_id"], len(events),
    )
    return {
        "barcode_id": instance_barcode,
        "component": instance[0],
        "events_count": len(events),
        "lifecycle": events,
    }


@router.get("/search")
@catch_api_errors
def traceability_search(
    q: str = Query(..., min_length=2, max_length=200, description="Término de búsqueda libre"),
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Búsqueda libre de trazabilidad para IA y usuarios.

    Busca en: die_number, barcode_id, material_code, heat_lot, smart_code_instance.
    Devuelve resultados unificados para consumo de IA.
    """
    search_term = f"%{q}%"
    offset = (page - 1) * page_size

    sql = """
        SELECT t.id, t.component_instance_id, t.material_code, t.heat_lot,
               t.hardness_hrc, t.spectrometry_verified, t.thermal_validated,
               t.created_at,
               ci.barcode_id, ci.smart_code_instance,
               dc.position_code, dc.component_category,
               d.die_number
        FROM maintenance.material_traceability t
        JOIN engineering.component_instances ci ON ci.id = t.component_instance_id
        LEFT JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        LEFT JOIN engineering.dies d ON d.id = dc.die_id
        WHERE (
            d.die_number LIKE ?
            OR ci.barcode_id LIKE ?
            OR ci.smart_code_instance LIKE ?
            OR t.material_code LIKE ?
            OR t.heat_lot LIKE ?
        )
        ORDER BY t.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params = [search_term, search_term, search_term, search_term, search_term, offset, page_size]

    # RLS: añadir filtro por company_id si no es cross-company
    rls_sql, rls_params = rls_company_filter(current_user, "ci.")
    if rls_sql != "1=1":
        sql = sql.replace(
            "ORDER BY t.created_at DESC",
            f"AND {rls_sql}\n        ORDER BY t.created_at DESC"
        )
        params = [search_term, search_term, search_term, search_term, search_term] + rls_params + [offset, page_size]

    results = db.execute_query(sql, params)

    logger.info(
        "Búsqueda trazabilidad '%s' por %s: %d resultados",
        q, current_user["staff_id"], len(results),
    )
    return {
        "query": q,
        "page": page,
        "page_size": page_size,
        "results_count": len(results),
        "results": results,
    }


@router.get("/{trace_id}")
@catch_api_errors
def get_traceability(
    trace_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de un registro de trazabilidad."""
    sql = """
        SELECT t.*, ci.barcode_id, ci.smart_code_instance,
               mat.name AS material_name,
               CONCAT(s_h.first_name, ' ', s_h.last_name) AS hardness_measured_by_name,
               CONCAT(s_s.first_name, ' ', s_s.last_name) AS spectrometry_operator_name
        FROM maintenance.material_traceability t
        JOIN engineering.component_instances ci ON ci.id = t.component_instance_id
        LEFT JOIN master.materials mat ON mat.code = t.material_code
        LEFT JOIN box00_adn.staff s_h ON s_h.id = t.hardness_measured_by
        LEFT JOIN box00_adn.staff s_s ON s_s.id = t.spectrometry_operator
        WHERE t.id = ?
    """
    result = db.execute_query(sql, [str(trace_id)])
    if not result:
        raise HTTPException(status_code=404, detail="Registro de trazabilidad no encontrado")
    return result[0]


@router.post("/", status_code=201)
@catch_api_errors
def create_traceability(
    data: TraceabilityCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Crear registro de trazabilidad de material.

    Registra material, lote de colada y dureza HRC para una instancia de componente.
    Requiere nivel de seguridad 2 (tecnico).
    """
    # Verificar que la instancia existe
    instance = db.execute_query(
        "SELECT id FROM engineering.component_instances WHERE id = ? AND is_active = 1",
        [str(data.component_instance_id)]
    )
    if not instance:
        raise HTTPException(status_code=404, detail="Instancia de componente no encontrada")

    # Verificar que no existe ya un registro de trazabilidad para esta instancia
    existing = db.execute_scalar(
        "SELECT COUNT(*) FROM maintenance.material_traceability WHERE component_instance_id = ?",
        [str(data.component_instance_id)]
    )
    if existing and existing > 0:
        raise HTTPException(
            status_code=409,
            detail="Ya existe un registro de trazabilidad para esta instancia"
        )

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.material_traceability
            (component_instance_id, of_id, material_code, heat_lot,
             hardness_hrc, hardness_measured_at, hardness_measured_by,
             thermal_treatment_type, thermal_overstock_mm, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, SYSDATETIME(), ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(data.component_instance_id),
        str(data.of_id) if data.of_id else None,
        data.material_code,
        data.heat_lot,
        data.hardness_hrc,
        current_user["staff_id"],
        data.thermal_treatment_type,
        data.thermal_overstock_mm,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Trazabilidad creada para instancia %s por usuario %s (material=%s, lote=%s, HRC=%.1f)",
        data.component_instance_id, current_user["staff_id"],
        data.material_code, data.heat_lot, data.hardness_hrc,
    )
    return {"id": result[0]["id"], "message": "Registro de trazabilidad creado"}


@router.put("/{trace_id}/spectrometry")
@catch_api_errors
def record_spectrometry(
    trace_id: UUID,
    data: SpectrometryUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Registrar verificacion por espectrometria.

    Almacena la composicion quimica del material y marca como verificado.
    Requiere nivel de seguridad 3 (supervisor).
    """
    # Verificar que el registro existe
    trace = db.execute_query(
        "SELECT id, spectrometry_verified FROM maintenance.material_traceability WHERE id = ?",
        [str(trace_id)]
    )
    if not trace:
        raise HTTPException(status_code=404, detail="Registro de trazabilidad no encontrado")

    if trace[0].get("spectrometry_verified"):
        raise HTTPException(
            status_code=409,
            detail="La espectrometria ya fue verificada para este registro. "
                   "Use PUT /{trace_id}/spectrometry/correct con permiso L4+ para corregir."
        )

    sql = """
        UPDATE maintenance.material_traceability
        SET spectrometry_verified = 1,
            spectrometry_result = ?,
            spectrometry_date = SYSDATETIME(),
            spectrometry_operator = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ?
    """
    rows = db.execute_non_query(sql, [
        data.spectrometry_result,
        current_user["staff_id"],
        current_user["staff_id"],
        str(trace_id),
    ])
    if rows == 0:
        raise HTTPException(status_code=400, detail="No se pudo actualizar el registro")

    logger.info(
        "Espectrometria registrada para trazabilidad %s por %s",
        trace_id, current_user["staff_id"],
    )
    return {"message": "Espectrometria registrada", "spectrometry_verified": True}


class SpectrometryCorrection(BaseModel):
    """Correccion de datos de espectrometria (requiere L4+)."""
    spectrometry_result: str = Field(
        ..., min_length=2,
        description="Composicion quimica corregida en formato JSON"
    )
    correction_reason: str = Field(
        ..., min_length=5,
        description="Motivo de la correccion"
    )


@router.put("/{trace_id}/spectrometry/correct")
@catch_api_errors
def correct_spectrometry(
    trace_id: UUID,
    data: SpectrometryCorrection,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(4)),
):
    """Corregir datos de espectrometria ya verificados.

    Requiere nivel de seguridad 4+ (responsable). Registra una entrada
    en el audit log con el valor anterior y el motivo de la correccion.
    """
    # Verificar que el registro existe y ya tiene espectrometria
    trace = db.execute_query(
        "SELECT id, spectrometry_verified, spectrometry_result, spectrometry_operator "
        "FROM maintenance.material_traceability WHERE id = ?",
        [str(trace_id)]
    )
    if not trace:
        raise HTTPException(status_code=404, detail="Registro de trazabilidad no encontrado")

    if not trace[0].get("spectrometry_verified"):
        raise HTTPException(
            status_code=400,
            detail="No hay espectrometria previa que corregir. Use el endpoint de registro inicial."
        )

    previous_result = trace[0].get("spectrometry_result", "")
    previous_operator = trace[0].get("spectrometry_operator", "")

    # Update spectrometry data
    sql_update = """
        UPDATE maintenance.material_traceability
        SET spectrometry_result = ?,
            spectrometry_date = SYSDATETIME(),
            spectrometry_operator = ?,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ?
    """
    rows = db.execute_non_query(sql_update, [
        data.spectrometry_result,
        current_user["staff_id"],
        current_user["staff_id"],
        str(trace_id),
    ])
    if rows == 0:
        raise HTTPException(status_code=400, detail="No se pudo actualizar el registro")

    # Insert audit log entry
    audit_notes = (
        f"Correccion espectrometria por L{current_user.get('security_level', '?')}. "
        f"Motivo: {data.correction_reason}. "
        f"Valor anterior: {previous_result}. Operador anterior: {previous_operator}"
    )
    db.execute_non_query("""
        INSERT INTO maintenance.component_lifecycle_log
            (component_instance_id, event_type, performed_by, event_notes)
        SELECT t.component_instance_id, 'spectrometry_correction', ?, ?
        FROM maintenance.material_traceability t
        WHERE t.id = ?
    """, [current_user["staff_id"], audit_notes, str(trace_id)])

    logger.info(
        "Espectrometria CORREGIDA para trazabilidad %s por %s (L%s). Motivo: %s",
        trace_id, current_user["staff_id"],
        current_user.get("security_level", "?"), data.correction_reason,
    )
    return {
        "message": "Espectrometria corregida con exito",
        "spectrometry_verified": True,
        "correction_logged": True,
    }


@router.put("/{trace_id}/thermal")
@catch_api_errors
def record_thermal_validation(
    trace_id: UUID,
    data: ThermalUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Registrar validacion de tratamiento termico.

    Requiere nivel de seguridad 2 (tecnico).
    """
    # Verificar que el registro existe
    trace = db.execute_query(
        "SELECT id, thermal_validated FROM maintenance.material_traceability WHERE id = ?",
        [str(trace_id)]
    )
    if not trace:
        raise HTTPException(status_code=404, detail="Registro de trazabilidad no encontrado")

    if trace[0].get("thermal_validated"):
        raise HTTPException(
            status_code=409,
            detail="El tratamiento termico ya fue validado para este registro"
        )

    sql = """
        UPDATE maintenance.material_traceability
        SET thermal_treatment_type = ?,
            thermal_overstock_mm = ?,
            thermal_validated = 1,
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ?
    """
    rows = db.execute_non_query(sql, [
        data.thermal_treatment_type,
        data.thermal_overstock_mm,
        current_user["staff_id"],
        str(trace_id),
    ])
    if rows == 0:
        raise HTTPException(status_code=400, detail="No se pudo actualizar el registro")

    logger.info(
        "Tratamiento termico validado para trazabilidad %s (tipo=%s, sobreespesor=%.2f mm)",
        trace_id, data.thermal_treatment_type, data.thermal_overstock_mm,
    )
    return {"message": "Tratamiento termico validado", "thermal_validated": True}
