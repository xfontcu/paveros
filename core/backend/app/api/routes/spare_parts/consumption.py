"""spare_parts/consumption.py — extraído de spare_parts.py monolítico (split sin parches)."""
import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.schemas.stock import (
    SparePartCreateRequest, SparePartUpdateRequest, SparePartMoveRequest,
    KioskSpareMove,
    LocationCreateRequest, LocationUpdateRequest,
    MinStockRuleCreateRequest, MinStockRuleUpdateRequest,
    CostEntryCreateRequest,
    CycleCountCreateRequest, CycleCountUpdateRequest,
    InterchangeableCreateRequest, ApproveInterchangeableRequest, RejectInterchangeableRequest,
    CertificateCreateRequest,
    WeibullValidationCreateRequest,
    RegisterSharpeningRequest,
    FillRateCalculationRequest,
    ObsolescenceDetectionRequest, ObsolescenceDecisionRequest,
    StrokeCountUpdateRequest,
    DowntimeSparepartRequest,
    AutoConsumeWorkOrderRequest,
    ReorderDraftStatusUpdateRequest,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/consumption")
@handle_api_error
@catch_api_errors
def get_consumption(months: int = Query(default=6, ge=1, le=24), db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "spm.")
    f"""Consumption report: movements out per month per category."""
    return db.execute_query(f"""SELECT FORMAT(spm.moved_at, 'yyyy-MM') AS month,
        spi.component_category, spm.movement_type, COUNT(*) AS movement_count
    FROM maintenance.spare_part_movements spm
    JOIN maintenance.spare_part_inventory spi ON spi.id = spm.spare_id
    WHERE spm.is_active=1 AND spm.moved_at >= DATEADD(MONTH,?,SYSUTCDATETIME())
        AND spm.movement_type LIKE 'salida_%'
    AND {rls_sql}
    GROUP BY FORMAT(spm.moved_at,'yyyy-MM'), spi.component_category, spm.movement_type
    ORDER BY month DESC, spi.component_category""", [-months] + rls_params)


@router.get("/{spare_id}/fabrication-context")
@handle_api_error
@catch_api_errors
def get_fabrication_context(spare_id: str, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Get all info needed to fabricate this spare — material, CNC, drawing, prev measurements."""
    rows = db.execute_query(f"""
        SELECT * FROM maintenance.v_spare_fabrication_context WHERE spare_id = ?
        AND {rls_sql}
    """, [spare_id] + rls_params)
    if not rows:
        raise HTTPException(status_code=404, detail="Recambio no encontrado")
    return rows[0]


@router.post("/auto-consume/{wo_id}", status_code=201)
@handle_api_error
@catch_api_errors
def auto_consume_wo_components(
    wo_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Genera movimientos de salida automáticos para los componentes de una OT al cerrarla."""
    if current_user.get("security_level", 0) < 3:
        raise HTTPException(status_code=403, detail="Requiere nivel de seguridad 3 o superior")
    # Obtener tipo de OT para determinar maintenance_type
    wo_rows = db.execute_query(
        "SELECT id, wo_type, company_id FROM maintenance.work_orders WHERE id = ? AND is_active = 1",
        [wo_id]
    )
    if not wo_rows:
        raise HTTPException(status_code=404, detail="OT no encontrada")
    wo = wo_rows[0]
    wo_type = wo.get("wo_type", "corrective")
    maintenance_type_map = {
        "preventive": "preventive",
        "corrective": "corrective",
        "predictive": "predictive",
        "improvement": "improvement",
    }
    maintenance_type = maintenance_type_map.get(wo_type, "corrective")
    cid = wo.get("company_id") or current_user.get("company_id", 1) or 1

    # Obtener componentes pendientes de procesar
    components = db.execute_query("""
        SELECT woc.id AS woc_id, woc.spare_id, woc.action_type,
               spi.die_id, spi.location_id
        FROM maintenance.work_order_components woc
        JOIN maintenance.spare_part_inventory spi ON spi.id = woc.spare_id
        WHERE woc.work_order_id = ?
          AND woc.stock_processed = 0
          AND woc.action_type IN ('replaced', 'installed')
          AND woc.is_active = 1
    """, [wo_id])

    if not components:
        return {"status": "nothing_to_process", "wo_id": wo_id, "processed": 0}

    import json as _json
    errors: list[dict] = []
    move_payload = [
        {
            "company_id": cid,
            "spare_id": str(c["spare_id"]),
            "wo_id": wo_id,
            "reason": f"Autoconsumo cierre OT {wo_id}",
            "performed_by": str(current_user.get("staff_id")) if current_user.get("staff_id") else None,
            "maintenance_type": maintenance_type,
        }
        for c in components
    ]
    woc_ids = [str(c["woc_id"]) for c in components]

    try:
        db.execute_non_query("""
            INSERT INTO maintenance.spare_part_movements
                (company_id, spare_id, movement_type, from_status, to_status,
                 quantity, wo_id, reason, performed_by,
                 auto_consumed, auto_consumed_from_wo, maintenance_type)
            SELECT
                j.company_id,
                CAST(j.spare_id AS UNIQUEIDENTIFIER),
                'salida_montaje', 'disponible', 'montado',
                1,
                CAST(j.wo_id AS UNIQUEIDENTIFIER),
                j.reason,
                CAST(NULLIF(j.performed_by, '') AS UNIQUEIDENTIFIER),
                1,
                CAST(j.wo_id AS UNIQUEIDENTIFIER),
                j.maintenance_type
            FROM OPENJSON(?) WITH (
                company_id       INT           '$.company_id',
                spare_id         NVARCHAR(50)  '$.spare_id',
                wo_id            NVARCHAR(50)  '$.wo_id',
                reason           NVARCHAR(MAX) '$.reason',
                performed_by     NVARCHAR(50)  '$.performed_by',
                maintenance_type NVARCHAR(50)  '$.maintenance_type'
            ) j
        """, [_json.dumps(move_payload)])
        ids_payload = _json.dumps([{"id": w} for w in woc_ids])
        db.execute_non_query("""
            UPDATE woc SET stock_processed = 1, modified_at = SYSUTCDATETIME()
            FROM maintenance.work_order_components woc
            INNER JOIN OPENJSON(?) WITH (id NVARCHAR(50) '$.id') j
                ON woc.id = CAST(j.id AS UNIQUEIDENTIFIER)
        """, [ids_payload])
        processed = len(components)
    except Exception as exc:
        logger.exception("Auto-consume WO: bulk apply failed for WO %s", wo_id)
        processed = 0
        errors.append({"wo_id": wo_id, "error": "Bulk apply failed"})

    return {
        "status": "completed",
        "wo_id": wo_id,
        "processed": processed,
        "errors": errors,
    }

# ── 14. Approve / Reject Interchangeable ─────────────────────────────────────


