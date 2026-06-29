"""
Engineering & Operations Router — PaverBD (Migración 038)
Endpoints para ECOs, Calibración, Shift Handover, Demand Forecast,
Material Validation, Container Tracking, WO Escalation.

Rol 15 (Ingeniero Troquel): cambios de ingeniería
Rol 8  (Jefe Mantenimiento): calibración
Rol 13 (Encargado Producción): relevos de turno
"""
import logging
import json
from fastapi import APIRouter, Depends, HTTPException, Query, Header, Request, Response
from typing import Optional
from datetime import datetime
from decimal import Decimal
from uuid import UUID
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter, require_permission
from app.schemas.engineering import (
    EcoCreate, ShiftHandoverCreate, DemandForecastCreate, MaterialScanCreate,
    VisiImportComponent, VisiImportRequest,
)
from app.database import db, Database, get_db
from app.config import settings
from app.api.error_handler_fixed import catch_api_errors
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for
from pydantic import BaseModel, Field
from app.services.retry_patterns import DatabaseRecoveryStrategy
from app.exceptions import DatabaseFailureError

logger = logging.getLogger(__name__)
router = APIRouter()
db_retry_strategy = DatabaseRecoveryStrategy()


# ── Modelos ──────────────────────────────────────────────────────────────────



# ── ECOs (Engineering Change Orders) ─────────────────────────────────────────

@router.get("/eco")
@catch_api_errors
async def list_ecos(
    status: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista órdenes de cambio de ingeniería."""
    rls_sql, rls_params = rls_company_filter(current_user, "")
    base = """SELECT id, eco_number, title, change_type, priority,
                     status, requested_by, approved_by,
                     created_at, approved_at, actual_completion_date
              FROM engineering.change_orders
              WHERE is_active = 1 AND """ + rls_sql
    params = list(rls_params)
    if status:
        base += " AND status = ?"
        params.append(status)
    base += " ORDER BY created_at DESC"
    rows = db.execute_query(base, tuple(params) if params else None)
    return {"ecos": rows, "count": len(rows)}


@router.post("/eco")
@catch_api_errors
async def create_eco(
    eco: EcoCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Crea una nueva orden de cambio de ingeniería."""
    async def perform_create_eco():
        staff_id = current_user.get("staff_id")
        db.execute_non_query(
            """INSERT INTO engineering.change_orders
               (id, eco_number, title, description, change_type, priority,
                affected_die_id, affected_product_id, company_id, requested_by)
               VALUES (NEWID(), ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
            (eco.eco_number, eco.title, eco.description, eco.change_type,
             eco.priority, eco.affected_die_id, eco.affected_product_id,
             eco.company_id, staff_id),
        )
        return {"status": "created", "eco_number": eco.eco_number}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_create_eco,
            operation_name="create_eco"
        )
    except DatabaseFailureError as e:
        logger.error(f"ECO creation failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


@router.put("/eco/{eco_id}/approve")
@catch_api_errors
async def approve_eco(
    eco_id: str,
    current_user: dict = Depends(require_security_level(4)),
):
    """Aprueba una ECO."""
    async def perform_approve_eco():
        rls_sql, rls_params = rls_company_filter(current_user, "")
        staff_id = current_user.get("staff_id")
        # SECURITY FIX: Use parameterized query (no f-string injection)
        base_query = """UPDATE engineering.change_orders
               SET status = ?, approved_by = ?, approved_at = GETDATE()
               WHERE id = ? AND status = ?"""
        if rls_sql.strip():
            base_query += f" AND {rls_sql}"

        params = ['approved', staff_id, eco_id, 'draft'] + rls_params
        db.execute_non_query(base_query, tuple(params))
        return {"status": "approved", "eco_id": eco_id}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_approve_eco,
            operation_name="approve_eco"
        )
    except DatabaseFailureError as e:
        logger.error(f"ECO approval failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


# ── Calibración ──────────────────────────────────────────────────────────────

@router.get("/calibration")
@catch_api_errors
async def list_calibration_instruments(
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista instrumentos de calibración con estado."""
    rows = db.execute_query(
        """SELECT id, instrument_code, description AS instrument_name, instrument_type,
                  manufacturer, model, serial_number, department_id,
                  calibration_interval_days, last_calibration_date,
                  next_calibration_due AS next_calibration_date,
                  calibration_status, accuracy_class, measurement_range, resolution, is_active
           FROM maintenance.calibration_instruments
           WHERE is_active = 1
           ORDER BY next_calibration_due"""
    )
    return {"instruments": rows, "count": len(rows)}


@router.get("/calibration/due")
@catch_api_errors
async def list_calibration_due(
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista instrumentos con calibración vencida o próxima."""
    rows = db.execute_query(
        """SELECT * FROM maintenance.v_calibration_due
           ORDER BY days_remaining"""
    )
    return {"instruments": rows, "count": len(rows)}


# ── Notas de Relevo de Turno ─────────────────────────────────────────────────

@router.get("/shift-handover")
@catch_api_errors
async def list_shift_handovers(
    machine_id: Optional[str] = None,
    current_user: dict = Depends(require_security_level(1)),
):
    """Lista notas de relevo de turno."""
    rls_sql, rls_params = rls_company_filter(current_user, "shn.")
    base = """SELECT shn.id, shn.department_id, shn.shift_date, shn.shift_code,
                     shn.outgoing_supervisor, shn.incoming_supervisor,
                     shn.pending_work AS pending_issues, shn.general_notes AS notes,
                     shn.machine_issues, shn.quality_issues, shn.safety_notes,
                     shn.created_at AS handover_time
              FROM production.shift_handover_notes shn
              WHERE """ + rls_sql
    params = list(rls_params)
    if machine_id:
        base += " AND shn.department_id = ?"
        params.append(machine_id)
    base += " ORDER BY shn.created_at DESC"
    rows = db.execute_query(base, tuple(params) if params else None)
    return {"handovers": rows, "count": len(rows)}


@router.post("/shift-handover")
@catch_api_errors
async def create_shift_handover(
    handover: ShiftHandoverCreate,
    current_user: dict = Depends(require_security_level(1)),
):
    """Registra una nota de relevo de turno.
    Pilar4 DRY Ownership: engineering NO escribe en production.* directamente.
    Llama a production.sp_create_shift_handover (V726) como SP canonico dueno.
    """
    async def perform_insert_handover():
        staff_id = current_user.get("staff_id")
        # Pilar4: EXEC SP canonico production (dueno de la tabla)
        # Mapeo: handover.notes -> general_notes, handover.pending_issues -> pending_work
        # handover.machine_id -> no existe en tabla real (shift_handover_notes usa department_id)
        db.execute_non_query(
            """EXEC production.sp_create_shift_handover
               @general_notes = ?,
               @pending_work = ?,
               @outgoing_supervisor = ?,
               @company_id = ?,
               @created_by = ?""",
            (handover.notes,
             handover.pending_issues,
             handover.outgoing_operator_id or staff_id,
             handover.company_id,
             staff_id),
        )
        return {"status": "created"}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_insert_handover,
            operation_name="create_shift_handover"
        )
    except DatabaseFailureError as e:
        logger.error(f"Shift handover creation failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


# ── Demand Forecast ──────────────────────────────────────────────────────────

@router.get("/demand-forecast")
@catch_api_errors
async def list_demand_forecasts(
    product_id: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista previsiones de demanda."""
    rls_sql, rls_params = rls_company_filter(current_user, "df.")
    base = """SELECT df.id, df.product_id, p.name AS product_name,
                     df.forecast_period_start AS forecast_month, df.forecast_period_end,
                     df.quantity_forecast AS forecast_qty, df.quantity_confirmed AS actual_qty,
                     df.confidence_pct, df.source, df.forecast_version
              FROM production.demand_forecasts df
              LEFT JOIN engineering.products p ON p.id = df.product_id
              WHERE df.is_active = 1 AND """ + rls_sql
    params = list(rls_params)
    if product_id:
        base += " AND df.product_id = ?"
        params.append(product_id)
    base += " ORDER BY df.forecast_period_start DESC"
    rows = db.execute_query(base, tuple(params) if params else None)
    return {"forecasts": rows, "count": len(rows)}


@router.post("/demand-forecast")
@catch_api_errors
async def create_demand_forecast(
    fc: DemandForecastCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Crea una prevision de demanda.
    Pilar4 DRY Ownership: engineering NO escribe en production.* directamente.
    Llama a production.sp_create_demand_forecast (V727) como SP canonico dueno.
    """
    async def perform_insert_forecast():
        staff_id = current_user.get("staff_id")
        # Pilar4: EXEC SP canonico production (dueno de la tabla)
        # Mapeo: fc.forecast_month -> forecast_period_start (1er dia del mes)
        # fc.forecast_qty -> quantity_forecast
        db.execute_non_query(
            """EXEC production.sp_create_demand_forecast
               @product_id = ?,
               @forecast_period_start = ?,
               @quantity_forecast = ?,
               @confidence_pct = ?,
               @source = ?,
               @company_id = ?,
               @created_by = ?""",
            (fc.product_id, fc.forecast_month, fc.forecast_qty,
             fc.confidence_pct, fc.source, fc.company_id, staff_id),
        )
        return {"status": "created"}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_insert_forecast,
            operation_name="create_demand_forecast"
        )
    except DatabaseFailureError as e:
        logger.error(f"Demand forecast creation failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


# ── Material Scan Validation ─────────────────────────────────────────────────

@router.get("/material-scans")
@catch_api_errors
async def list_material_scans(
    order_id: Optional[str] = None,
    current_user: dict = Depends(require_security_level(2)),
):
    """Lista validaciones de escaneo de material."""
    base = """SELECT id, manufacturing_order_id,
                     scanned_material_lot AS scanned_barcode,
                     expected_material_code AS expected_barcode,
                     match_result AS is_match,
                     scanned_by, scanned_at
              FROM production.material_scan_validations
              WHERE 1=1"""
    params = []
    if order_id:
        base += " AND manufacturing_order_id = ?"
        params.append(order_id)
    base += " ORDER BY scanned_at DESC"
    rows = db.execute_query(base, tuple(params) if params else None)
    return {"scans": rows, "count": len(rows)}


@router.post("/material-scan")
@catch_api_errors
async def validate_material_scan(
    scan: MaterialScanCreate,
    current_user: dict = Depends(require_security_level(1)),
):
    """Registra y valida un escaneo de material (interlock anti-error).
    Pilar4 DRY Ownership: engineering NO escribe en production.* directamente.
    Llama a production.sp_create_material_scan_validation (V728) como SP canonico dueno.
    La logica de match (scanned_barcode vs expected_barcode) se calcula en el SP.
    """
    async def perform_validate_scan():
        staff_id = scan.scanned_by or current_user.get("staff_id")
        # Pilar4: EXEC SP canonico production (dueno de la tabla)
        # Mapeo: scan.scanned_barcode -> scanned_material_lot
        #        scan.expected_barcode -> expected_material_code
        # El SP calcula match_result y devuelve @is_match OUTPUT
        rows = db.execute_query(
            """DECLARE @is_match_out BIT = NULL;
               EXEC production.sp_create_material_scan_validation
                   @manufacturing_order_id = ?,
                   @scanned_material_lot = ?,
                   @expected_material_code = ?,
                   @scanned_by = ?,
                   @company_id = ?,
                   @created_by = ?,
                   @is_match = @is_match_out OUTPUT;
               SELECT @is_match_out AS is_match;""",
            (scan.manufacturing_order_id, scan.scanned_barcode,
             scan.expected_barcode, staff_id,
             current_user.get("company_id"), staff_id),
        )
        is_match_val = bool(rows[0]["is_match"]) if rows else False
        return {"status": "validated", "is_match": is_match_val}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_validate_scan,
            operation_name="validate_material_scan"
        )
    except DatabaseFailureError as e:
        logger.error(f"Material scan validation failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


# ── Container Tracking ───────────────────────────────────────────────────────

@router.get("/containers")
@catch_api_errors
async def list_containers(
    status: Optional[str] = None,
    current_user: dict = Depends(require_security_level(1)),
):
    """Lista contenedores con tracking."""
    base = """SELECT id, container_code, container_type,
                     current_product_id AS product_id,
                     current_lot, location_id AS location, status, is_active
              FROM logistics.container_tracking
              WHERE is_active = 1"""
    params = []
    if status:
        base += " AND status = ?"
        params.append(status)
    base += " ORDER BY container_code"
    rows = db.execute_query(base, tuple(params) if params else None)
    return {"containers": rows, "count": len(rows)}


# ── WO Escalation Rules ─────────────────────────────────────────────────────

@router.get("/wo-escalation-rules")
@catch_api_errors
async def list_wo_escalation_rules(
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista reglas de escalado de órdenes de trabajo."""
    rows = db.execute_query(
        """SELECT id, rule_name, trigger_condition AS condition_type,
                  threshold_value AS threshold_hours, escalation_level,
                  notify_role_code AS notify_role, auto_reassign,
                  event_type, is_active
           FROM maintenance.wo_escalation_rules
           WHERE is_active = 1
           ORDER BY threshold_value"""
    )
    return {"rules": rows, "count": len(rows)}


# ── Strip Study & Machining Estimates (Mig 098) ──────────────────────

@router.post("/visi_import", status_code=201)
@catch_api_errors
def visi_import(
    data: VisiImportRequest,
    api_key: Optional[str] = Header(None, description="Authorization header: X-VISI-API-Key"),
    current_user: dict = Depends(get_current_user),
):
    """Receptor de datos del bridge macro VISI (paver_visi_bridge.py).
    Importa geometría de componentes y/o strip study desde VISI abierto.

    Auditoría: RLS enforcement (company_id filtrado).
    Regla: cualquier campo numérico con < 4 dígitos se rellena con ceros a la izquierda.

    Autenticación:
    - Vía JWT: Depende de get_current_user (método default)
    - Vía API key: Header X-VISI-API-Key (para bridge sin JWT)
    """
    from app.services.visi_normalizer import normalize_position_code, normalize_visi_import_dict

    # ✅ AUTENTICACIÓN: JWT o API key
    if api_key:
        # Validar API key (ej: "visi-bridge-2026-04-15" = hash(secret + salt))
        # Por ahora, aceptamos como "cuenta de servicio" con empresa fija
        if api_key != settings.VISI_BRIDGE_API_KEY:
            raise HTTPException(status_code=403, detail="API key inválida")
        # Usar cuenta de servicio: empresa = 1 (Grupo Paver default), user = sistema
        company_id = 1  # Default para bridge
        user_id = "visi-bridge-service"
        logger.info(f"VISI import via API key (service account)")
    else:
        # ✅ RLS ENFORCEMENT: Obtener company_id del usuario JWT
        company_id = current_user.get("company_id")
        if not company_id:
            raise HTTPException(status_code=403, detail="No company_id en token del usuario")

        user_id = current_user.get("staff_id")
        if not user_id:
            raise HTTPException(status_code=403, detail="No user_id en token del usuario")
        logger.info(f"VISI import via JWT user: {user_id}")

    # Buscar troquel por número Y company_id (RLS)
    die = db.execute_query(
        "SELECT id FROM engineering.dies WHERE die_number = ? AND company_id = ? AND is_active = 1",
        [data.die_number, company_id],
    )
    if not die:
        raise HTTPException(status_code=404, detail=f"Troquel '{data.die_number}' no encontrado en tu empresa")
    die_id = str(die[0]["id"])

    imported = {
        "die_id": die_id,
        "die_number": data.die_number,
        "components": 0,
        "strip_study": False,
        "errors": []
    }

    # Normalizar strip_study dict (zero-pad campos numéricos < 4 dígitos)
    if data.strip_study:
        try:
            data.strip_study = normalize_visi_import_dict(data.strip_study)
        except (ValueError, TypeError, KeyError):
            logger.debug("normalize_visi_import_dict: data error in strip_study dict")
            imported["errors"].append("Error normalizando strip_study")
        except Exception as e:
            logger.exception("normalize_visi_import_dict: unexpected error")
            imported["errors"].append("Error normalizando strip_study")

    # ✅ Validar que hay componentes para importar
    if not data.components:
        raise HTTPException(status_code=400, detail="No hay componentes para importar")

    # Importar componentes a part_analysis
    for idx, comp in enumerate(data.components):
        try:
            # Zero-pad position_code
            if comp.position_code:
                comp.position_code = normalize_position_code(comp.position_code)

            # Buscar component_def por position_code
            comp_def = None
            if comp.position_code:
                comp_def = db.execute_query(
                    "SELECT id FROM engineering.die_components WHERE die_id = ? AND position_code = ?",
                    [die_id, comp.position_code],
                )

            comp_def_id = str(comp_def[0]["id"]) if comp_def else None

            # ✅ INSERT con validación de campos
            db.execute_non_query("""
                INSERT INTO engineering.part_analysis
                    (die_id, component_def_id, bbox_x_mm, bbox_y_mm, bbox_z_mm,
                     raw_volume_cm3, finished_volume_cm3, material_to_remove_cm3,
                     total_surface_area_cm2, grinding_area_cm2,
                     wire_cut_perimeter_mm, wire_cut_thickness_mm,
                     material_grade, source_type, analyzed_by)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'visi_bridge', ?)
            """, [
                die_id, comp_def_id,
                comp.bbox_x_mm, comp.bbox_y_mm, comp.bbox_z_mm,
                comp.raw_volume_cm3, comp.finished_volume_cm3, comp.material_to_remove_cm3,
                comp.total_surface_area_cm2, comp.grinding_area_cm2,
                comp.wire_cut_perimeter_mm, comp.wire_cut_thickness_mm,
                comp.material_grade, user_id,
            ])
            imported["components"] += 1

            # Guardar machining_estimate si viene
            if comp.machining_estimate and comp.component_category:
                try:
                    from app.services.machining_estimator_service import estimate_phases_for_component, save_estimates_to_db
                    estimates = estimate_phases_for_component(
                        db, die_id, comp_def_id, comp.component_category,
                    )
                    if estimates.get("phases"):
                        save_estimates_to_db(db, die_id, comp_def_id, estimates)
                except (ValueError, TypeError, KeyError, IndexError):
                    logger.debug(f"estimate_phases_for_component: data error for component {idx}")
                    # No bloqueamos la importación por error en estimación
                except Exception as e:
                    logger.exception(f"estimate_phases_for_component: unexpected error for component {idx}")
                    # No bloqueamos la importación por error en estimación

        except (ValueError, TypeError, KeyError, IndexError):
            logger.debug(f"visi_import component {idx}: data error (position {comp.position_code if hasattr(comp, 'position_code') else 'unknown'})")
            imported["errors"].append(f"Error procesando componente {idx}")
            continue
        except Exception as e:
            logger.exception(f"visi_import component {idx}: unexpected error (position {comp.position_code if hasattr(comp, 'position_code') else 'unknown'})")
            imported["errors"].append(f"Error procesando componente {idx}")
            continue

    # Importar strip study si viene
    if data.strip_study:
        try:
            ss = data.strip_study
            db.execute_non_query("""
                INSERT INTO engineering.strip_study_results
                    (die_id, extraction_method, num_stations, progression_mm, coil_width_mm,
                     strip_length_mm, blank_length_mm, blank_width_mm, blank_area_mm2,
                     material_utilization_pct, scrap_pct, cutting_perimeter_mm,
                     cutting_force_kn, total_force_kn, required_tonnage, recommended_press_tn,
                     material_code, thickness_mm, weight_per_piece_g,
                     analysis_json, analysis_status, analyzed_by)
                VALUES (?, 'visi_bridge', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'completed', ?)
            """, [
                die_id,
                ss.get("num_stations"), ss.get("progression_mm"), ss.get("coil_width_mm"),
                ss.get("strip_length_mm"), ss.get("blank_length_mm"), ss.get("blank_width_mm"),
                ss.get("blank_area_mm2"), ss.get("material_utilization_pct"), ss.get("scrap_pct"),
                ss.get("cutting_perimeter_mm"), ss.get("cutting_force_kn"), ss.get("total_force_kn"),
                ss.get("required_tonnage"), ss.get("recommended_press_tn"),
                ss.get("material_code"), ss.get("thickness_mm"), ss.get("weight_per_piece_g"),
                json.dumps(ss, ensure_ascii=False, default=str) if ss else None, user_id,
            ])
            imported["strip_study"] = True
        except (ValueError, TypeError, KeyError, IndexError):
            logger.debug(f"visi_import strip_study: data error for die {data.die_number}")
            imported["errors"].append("Error importando strip_study")
        except Exception as e:
            logger.exception(f"visi_import strip_study: unexpected error for die {data.die_number}")
            imported["errors"].append("Error importando strip_study")

    return imported


@router.get("/visi_import/{die_id}", status_code=200)
@catch_api_errors
def get_visi_import_status(
    die_id: str,
    current_user: dict = Depends(get_current_user),
):
    """Obtiene el status de importaciones VISI realizadas para un troquel.

    Auditoría: RLS enforcement (company_id filtrado).
    Retorna: lista de importaciones con timestamp, componentes, errores.
    """
    # ✅ RLS ENFORCEMENT
    company_id = current_user.get("company_id")
    if not company_id:
        raise HTTPException(status_code=403, detail="No company_id en token del usuario")

    # Verificar que el troquel pertenece a la empresa del usuario
    die = db.execute_query(
        "SELECT id FROM engineering.dies WHERE id = ? AND company_id = ?",
        [die_id, company_id],
    )
    if not die:
        raise HTTPException(status_code=404, detail="Troquel no encontrado o sin permisos")

    try:
        # Obtener histórico de imports desde change_log (where entity = 'part_analysis')
        # Para ahora, retornamos análisis recientes para este troquel
        recent_analyses = db.execute_query("""
            SELECT TOP 10
                id, die_id, analyzed_by, created_at,
                COUNT(*) OVER (PARTITION BY die_id) as total_analyses
            FROM engineering.part_analysis
            WHERE die_id = ?
            ORDER BY created_at DESC
        """, [die_id])

        if not recent_analyses:
            return {
                "die_id": die_id,
                "status": "no_imports",
                "message": "No hay importaciones VISI para este troquel"
            }

        # Agrupar por día
        imports_summary = {}
        for analysis in recent_analyses:
            created_at = str(analysis.get("created_at", ""))
            date_key = created_at[:10] if created_at else "unknown"
            if date_key not in imports_summary:
                imports_summary[date_key] = {"count": 0, "timestamp": created_at}
            imports_summary[date_key]["count"] += 1

        return {
            "die_id": die_id,
            "status": "ok",
            "imports_by_date": imports_summary,
            "total_analyses": recent_analyses[0].get("total_analyses", 0) if recent_analyses else 0
        }

    except (KeyError, IndexError, ValueError, TypeError):
        logger.debug(f"get_visi_import_status: data error processing query result for die {die_id}")
        raise HTTPException(status_code=400, detail="Datos invalidos al procesar status")
    except Exception as e:
        logger.exception(f"get_visi_import_status: unexpected error for die {die_id}")
        raise HTTPException(status_code=500, detail="Error consultando status")


@router.post("/analyze-wkf")
@catch_api_errors
def analyze_wkf_endpoint(
    wkf_path: str = Query(..., description="Ruta al archivo WKF"),
    die_id: Optional[str] = Query(None, description="ID del troquel para guardar resultado"),
    current_user: dict = Depends(require_security_level(2)),
):
    """Analiza un archivo WKF de VISI y extrae strip study.
    Si se proporciona die_id, guarda el resultado en BD."""
    from app.services.wkf_extractor_service import analyze_wkf

    result = analyze_wkf(wkf_path)

    if die_id and result.get("analysis_status") in ("completed", "partial"):
        import json
        db.execute_non_query("""
            INSERT INTO engineering.strip_study_results
                (die_id, wkf_file_path, extraction_method,
                 num_stations, progression_mm, coil_width_mm, strip_length_mm,
                 blank_length_mm, blank_width_mm, blank_area_mm2,
                 strip_area_per_step_mm2, material_utilization_pct, scrap_pct,
                 cutting_perimeter_mm, cutting_force_kn, drawing_force_kn,
                 stripper_force_kn, total_force_kn, required_tonnage, recommended_press_tn,
                 material_code, material_grade, thickness_mm, weight_per_piece_g,
                 analysis_json, analysis_status, analysis_duration_ms, analyzed_by)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, [
            die_id, wkf_path, result.get("extraction_method"),
            result.get("num_stations"), result.get("progression_mm"),
            result.get("coil_width_mm"), result.get("strip_length_mm"),
            result.get("blank_length_mm"), result.get("blank_width_mm"),
            result.get("blank_area_mm2"), result.get("strip_area_per_step_mm2"),
            result.get("material_utilization_pct"), result.get("scrap_pct"),
            result.get("cutting_perimeter_mm"), result.get("cutting_force_kn"),
            result.get("drawing_force_kn"), result.get("stripper_force_kn"),
            result.get("total_force_kn"), result.get("required_tonnage"),
            result.get("recommended_press_tn"), result.get("material_code"),
            result.get("material_grade"), result.get("thickness_mm"),
            result.get("weight_per_piece_g"),
            json.dumps(result.get("raw_data", {}), ensure_ascii=False),
            result.get("analysis_status"), result.get("analysis_duration_ms"),
            current_user.get("staff_id"),
        ])
        result["saved_to_db"] = True

    return result


@router.get("/strip-studies/{die_id}")
@catch_api_errors
def get_strip_studies(
    die_id: str,
    current_user: dict = Depends(get_current_user),
):
    """Obtiene los strip studies de un troquel."""
    rows = db.execute_query("""
        SELECT id, die_id, wkf_file_path, extraction_method,
               num_stations, progression_mm, coil_width_mm,
               blank_length_mm, blank_width_mm, blank_area_mm2,
               material_utilization_pct, scrap_pct,
               cutting_force_kn, total_force_kn, required_tonnage, recommended_press_tn,
               material_code, thickness_mm, weight_per_piece_g,
               analysis_status, analysis_duration_ms, created_at
        FROM engineering.strip_study_results
        WHERE die_id = ? AND is_active = 1
        ORDER BY created_at DESC
    """, [die_id])
    return {"studies": rows, "count": len(rows)}


@router.get("/machining-estimates/{die_id}")
@catch_api_errors
def get_machining_estimates(
    die_id: str,
    component_def_id: Optional[str] = Query(None),
    current_user: dict = Depends(get_current_user),
):
    """Obtiene estimaciones de mecanizado de un troquel."""
    sql = """
        SELECT mpe.id, mpe.component_def_id, dc.position_code, dc.component_category,
               mpe.phase_type_code, mpe.phase_name, mpe.phase_sequence,
               mpe.machine_category, mpe.est_setup_min, mpe.est_machining_min,
               mpe.est_total_min, mpe.machine_rate_eur_hr, mpe.est_cost_eur,
               mpe.confidence_level, mpe.estimation_method, mpe.created_at
        FROM engineering.machining_phase_estimates mpe
        LEFT JOIN engineering.die_components dc ON dc.id = mpe.component_def_id
        WHERE mpe.die_id = ? AND mpe.is_active = 1
    """
    params = [die_id]
    if component_def_id:
        sql += " AND mpe.component_def_id = ?"
        params.append(component_def_id)
    sql += " ORDER BY dc.position_code, mpe.phase_sequence"

    rows = db.execute_query(sql, params)

    # Agrupar por componente
    by_component: dict = {}
    for r in rows:
        key = r.get("component_def_id") or "sin_componente"
        if key not in by_component:
            by_component[key] = {
                "component_def_id": r.get("component_def_id"),
                "position_code": r.get("position_code"),
                "component_category": r.get("component_category"),
                "phases": [],
                "total_min": 0,
                "total_cost_eur": 0,
            }
        by_component[key]["phases"].append(r)
        by_component[key]["total_min"] += float(r.get("est_total_min") or 0)
        by_component[key]["total_cost_eur"] += float(r.get("est_cost_eur") or 0)

    components = list(by_component.values())
    grand_total_min = sum(c["total_min"] for c in components)
    grand_total_eur = sum(c["total_cost_eur"] for c in components)

    return {
        "die_id": die_id,
        "components": components,
        "grand_total_min": round(grand_total_min, 1),
        "grand_total_cost_eur": round(grand_total_eur, 2),
    }


@router.post("/estimate-machining/{die_id}")
@catch_api_errors
def run_machining_estimation(
    die_id: str,
    component_def_id: Optional[str] = Query(None),
    component_category: Optional[str] = Query(None),
    material_group: str = Query("acero_herramienta"),
    template_type: str = Query("fabricacion"),
    save: bool = Query(True, description="Guardar resultados en BD"),
    current_user: dict = Depends(require_security_level(2)),
):
    """Ejecuta estimación de tiempos de mecanizado para un componente."""
    from app.services.machining_estimator_service import estimate_phases_for_component, save_estimates_to_db

    estimates = estimate_phases_for_component(
        db, die_id, component_def_id, component_category, material_group, template_type,
    )

    if save and estimates.get("phases"):
        count = save_estimates_to_db(db, die_id, component_def_id, estimates)
        estimates["saved_count"] = count

    return estimates


# ─── Treatment Log (engineering.component_treatment_log) ────────────────────

class TreatmentCreate(BaseModel):
    """Datos para registrar un tratamiento de componente (IATF 16949)."""
    treatment_type: str = Field(..., max_length=50)
    treatment_date: datetime
    supplier: Optional[str] = Field(None, max_length=400)
    hardness_hrc: Optional[Decimal] = Field(None, ge=0, le=100)
    coating_thickness_um: Optional[Decimal] = Field(None, ge=0)
    certificate_ref: Optional[str] = Field(None, max_length=100)
    cost_eur: Optional[Decimal] = Field(None, ge=0)
    notes: Optional[str] = Field(None, max_length=1000)


class TreatmentUpdate(BaseModel):
    """Campos actualizables de un registro de tratamiento."""
    supplier: Optional[str] = Field(None, max_length=400)
    hardness_hrc: Optional[Decimal] = Field(None, ge=0, le=100)
    coating_thickness_um: Optional[Decimal] = Field(None, ge=0)
    certificate_ref: Optional[str] = Field(None, max_length=100)
    cost_eur: Optional[Decimal] = Field(None, ge=0)
    notes: Optional[str] = Field(None, max_length=1000)


@router.get("/component-instances/{instance_id}/treatments")
@catch_api_errors
def list_treatments(
    instance_id: UUID,
    db_dep: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.read")),
):
    """Listado de tratamientos de una instancia, ordenados por fecha DESC."""
    rows = db_dep.execute_query(
        """
        SELECT id, component_instance_id, treatment_type, treatment_date,
               supplier, hardness_hrc, coating_thickness_um, certificate_ref,
               cost_eur, notes, created_at, created_by, modified_at, company_id
        FROM engineering.component_treatment_log
        WHERE component_instance_id = ? AND is_active = 1
        ORDER BY treatment_date DESC
        """,
        [str(instance_id)],
    )
    return {"items": rows, "total": len(rows)}


@router.post("/component-instances/{instance_id}/treatments", status_code=201)
@catch_api_errors
def create_treatment(
    instance_id: UUID,
    data: TreatmentCreate,
    db_dep: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Registrar un nuevo tratamiento para una instancia de componente (IATF 16949)."""
    inst = db_dep.execute_query(
        "SELECT id, company_id FROM engineering.component_instances WHERE id = ? AND is_active = 1",
        [str(instance_id)],
    )
    if not inst:
        raise HTTPException(status_code=404, detail="Instancia de componente no encontrada")

    result = db_dep.execute_query(
        """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.component_treatment_log
            (component_instance_id, treatment_type, treatment_date,
             supplier, hardness_hrc, coating_thickness_um, certificate_ref,
             cost_eur, notes, created_by, company_id)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
        """,
        [
            str(instance_id),
            data.treatment_type,
            data.treatment_date,
            data.supplier,
            float(data.hardness_hrc) if data.hardness_hrc is not None else None,
            float(data.coating_thickness_um) if data.coating_thickness_um is not None else None,
            data.certificate_ref,
            float(data.cost_eur) if data.cost_eur is not None else None,
            data.notes,
            current_user["staff_id"],
            inst[0]["company_id"],
        ],
    )
    new_id = result[0]["id"]

    db_dep.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["component_treatment_log", "engineering", "CREATE", str(new_id), current_user.get("email", "system"),
         current_user.get("staff_id"), f"Tratamiento {data.treatment_type} creado para instancia {instance_id}"],
    )

    return {"id": new_id}


@router.get("/component-treatments/{id}")
@catch_api_errors
def get_treatment(
    id: UUID,
    response: Response,
    db_dep: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.read")),
):
    """Detalle de un tratamiento con ETag para bloqueo optimista."""
    rows = db_dep.execute_query(
        """
        SELECT id, component_instance_id, treatment_type, treatment_date,
               supplier, hardness_hrc, coating_thickness_um, certificate_ref,
               cost_eur, notes, created_at, created_by, modified_at, company_id,
               row_version
        FROM engineering.component_treatment_log
        WHERE id = ? AND is_active = 1
        """,
        [str(id)],
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Registro de tratamiento no encontrado")
    return set_etag_from_row(response, rows[0], lock_column="row_version")


@router.put("/component-treatments/{id}")
@catch_api_errors
def update_treatment(
    id: UUID,
    data: TreatmentUpdate,
    request: Request,
    db_dep: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Actualizar un tratamiento con validación optimista (If-Match)."""
    validate_if_match_for(request, db_dep, "engineering.component_treatment_log", str(id))

    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        updates.append(f"{field} = ?")
        params.append(float(value) if isinstance(value, Decimal) else value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    params.append(str(id))
    db_dep.execute_non_query(
        f"UPDATE engineering.component_treatment_log SET {', '.join(updates)} WHERE id = ? AND is_active = 1",
        params,
    )

    db_dep.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["component_treatment_log", "engineering", "UPDATE", str(id), current_user.get("email", "system"),
         current_user.get("staff_id"), f"Tratamiento actualizado por {current_user.get('staff_id')}"],
    )

    return {"message": "Tratamiento actualizado"}


@router.delete("/component-treatments/{id}")
@catch_api_errors
def delete_treatment(
    id: UUID,
    request: Request,
    db_dep: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("engineering.write")),
):
    """Soft-delete de un tratamiento con validación optimista (If-Match)."""
    validate_if_match_for(request, db_dep, "engineering.component_treatment_log", str(id))

    rows_affected = db_dep.execute_non_query(
        "UPDATE engineering.component_treatment_log SET is_active = 0, modified_at = SYSDATETIME() WHERE id = ? AND is_active = 1",
        [str(id)],
    )
    if rows_affected == 0:
        raise HTTPException(status_code=404, detail="Registro de tratamiento no encontrado")

    db_dep.execute_non_query(
        """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        ["component_treatment_log", "engineering", "DELETE", str(id), current_user.get("email", "system"),
         current_user.get("staff_id"), f"Tratamiento eliminado (soft) por {current_user.get('staff_id')}"],
    )

    return {"message": "Tratamiento eliminado"}
