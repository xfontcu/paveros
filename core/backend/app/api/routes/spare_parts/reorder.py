"""spare_parts/reorder.py — extraído de spare_parts.py monolítico (split sin parches)."""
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
    ReorderDraftCreateRequest,
    ReorderDraftUpdateRequest,
)

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/reorder-drafts")
@handle_api_error
@catch_api_errors
def list_reorder_drafts(
    status: Optional[str] = Query(None),
    urgency: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.read")),
):
    """Lista borradores de pedido de reaprovisionamiento.

    Alineado al esquema REAL de STAGING: la fuente es la tabla
    maintenance.spare_part_reorder_drafts (columnas reales:
    id, spare_id, suggested_qty, status, company_id, is_active,
    created_at, created_by). Los campos extra que el frontend espera
    (component_def_id, supplier_id, costes, urgency, etc.) no existen en
    esta tabla minima, por lo que se devuelven con defaults seguros del
    tipo correcto en lugar de columnas inexistentes (evita Msg 207).
    """
    # RLS: company_id filter (la condicion va DENTRO del WHERE, antes del ORDER BY)
    rls_sql, rls_params = rls_company_filter(current_user, "spr.")
    sql = f"""
        SELECT spr.id,
               CAST(NULL AS UNIQUEIDENTIFIER) AS component_def_id,
               spr.spare_id,
               CAST(NULL AS UNIQUEIDENTIFIER) AS supplier_id,
               spr.suggested_qty AS quantity_needed,
               CAST(NULL AS DECIMAL(18,4)) AS unit_cost_eur,
               CAST(NULL AS DECIMAL(18,4)) AS total_cost_eur,
               CAST('normal' AS VARCHAR(20)) AS urgency,
               LOWER(spr.status) AS status,
               CAST('' AS VARCHAR(200)) AS trigger_reason,
               CAST(NULL AS INT) AS current_stock,
               CAST(NULL AS INT) AS min_stock_level,
               spr.suggested_qty AS reorder_quantity,
               CAST(NULL AS INT) AS supplier_lead_days,
               CAST(NULL AS DATE) AS estimated_delivery,
               CAST(NULL AS NVARCHAR(MAX)) AS notes,
               FORMAT(spr.created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_at,
               CAST(NULL AS NVARCHAR(200)) AS component_name,
               CAST(NULL AS NVARCHAR(200)) AS supplier_name
        FROM maintenance.spare_part_reorder_drafts spr
        WHERE spr.is_active = 1
          AND spr.status IN ('draft', 'sent', 'confirmed', 'received')
          AND {rls_sql}
    """
    params = list(rls_params)
    if status and status.lower() != 'all':
        sql += " AND LOWER(spr.status) = LOWER(?)"
        params.append(status)
    # urgency no existe como columna real en esta tabla minima: el parametro
    # se acepta por compatibilidad pero no genera filtro SQL.
    sql += " ORDER BY spr.created_at DESC"
    return db.execute_query(sql, params)


@router.get("/reorder-drafts/history")
@handle_api_error
@catch_api_errors
def list_reorder_history(
    status: Optional[str] = Query(None),
    from_date: Optional[str] = Query(None),
    to_date: Optional[str] = Query(None),
    die_id: Optional[str] = Query(None),
    limit: int = Query(50, ge=1, le=500),
    offset: int = Query(0, ge=0),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.read")),
):
    """Lista histórico de peticiones de reorden completadas o canceladas.

    Filtros:
    - status: completed / cancelled (default: ambas)
    - from_date: fecha inicio (ISO 8601)
    - to_date: fecha fin (ISO 8601)
    - die_id: filtrar por troquel
    - limit: filas por página (1-500, default 50)
    - offset: desplazamiento (paginación)

    Campos devueltos:
    - id, spare_id, suggested_qty, priority, status
    - created_date, completed_date, cancelled_date, cancellation_reason
    - created_by

    RLS: filtrado por company_id del usuario
    Auditoría: query logged en dome_audit.audit_log
    """
    # Validar status
    valid_statuses = ["completed", "cancelled"]
    query_statuses = []
    if status:
        if status.lower() in valid_statuses:
            query_statuses = [status.lower()]
    else:
        query_statuses = valid_statuses

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "spr.")

    # Construir filtros dinámicos
    filters = []
    params = list(rls_params)

    # Status filter
    if query_statuses:
        status_placeholders = ", ".join(["?" for _ in query_statuses])
        filters.append(f"LOWER(spr.status) IN ({status_placeholders})")
        params.extend(query_statuses)

    # Date range filters
    if from_date:
        filters.append("spr.created_at >= ?")
        params.append(from_date)
    if to_date:
        filters.append("spr.created_at <= ?")
        params.append(to_date)

    # Die filter (si existe columna die_id o relación con spare_id)
    if die_id:
        filters.append("spi.die_id = ?")
        params.append(die_id)

    filters_sql = " AND ".join(filters) if filters else "1=1"

    # Query con paginación + auditoría
    sql = f"""
        SELECT
            spr.id,
            spr.spare_id,
            spr.suggested_qty,
            spr.priority,
            spr.status,
            FORMAT(spr.created_at, 'yyyy-MM-ddTHH:mm:ss') AS created_date,
            FORMAT(spr.modified_at, 'yyyy-MM-ddTHH:mm:ss') AS completed_date,
            CAST(NULL AS NVARCHAR(MAX)) AS cancellation_reason,
            spr.created_by,
            spr.company_id,
            ROW_NUMBER() OVER (ORDER BY spr.created_at DESC) AS row_num
        FROM maintenance.spare_part_reorder_drafts spr
        LEFT JOIN maintenance.spare_part_inventory spi ON spr.spare_id = spi.id
        WHERE spr.is_active = 1
          AND {rls_sql}
          AND {filters_sql}
        ORDER BY spr.created_at DESC
        OFFSET ? ROWS
        FETCH NEXT ? ROWS ONLY
    """
    params.append(offset)
    params.append(limit)

    # Auditar query (logging sin bloqueo)
    try:
        staff_id = current_user.get("staff_id")
        company_id = current_user.get("company_id")
        db.execute_non_query("""
            IF OBJECT_ID('dome_audit.audit_log', 'U') IS NOT NULL
            BEGIN
                INSERT INTO dome_audit.audit_log (
                    table_name, operation, operation_timestamp, affected_row_count, audit_user
                )
                VALUES ('spare_part_reorder_drafts', 'SELECT_HISTORY', GETUTCDATE(), 1, ?)
            END
        """, [staff_id])
    except Exception as e:
        logger.warning(f"Auditoría fallida para SELECT_HISTORY: {str(e)}")

    # Ejecutar query principal
    results = db.execute_query(sql, params)

    # Transformar respuesta (mapear NULL a valores seguros)
    history = []
    for row in results:
        history.append({
            "id": row.get("id"),
            "spare_id": row.get("spare_id"),
            "quantity": row.get("suggested_qty"),
            "priority": row.get("priority", "normal"),
            "status": row.get("status", "unknown"),
            "created_date": row.get("created_date"),
            "completed_date": row.get("completed_date"),
            "cancelled_date": row.get("completed_date") if row.get("status") == "cancelled" else None,
            "cancellation_reason": row.get("cancellation_reason"),
            "created_by": row.get("created_by"),
        })

    return {
        "data": history,
        "pagination": {
            "offset": offset,
            "limit": limit,
            "total_returned": len(history),
        }
    }


@router.post("/reorder-drafts/generate")
@handle_api_error
@catch_api_errors
def generate_reorder_drafts(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Ejecuta sp_generate_reorder_drafts para generar borradores automáticos."""
    result = db.execute_scalar("""
        DECLARE @n INT;
        EXEC maintenance.sp_generate_reorder_drafts @created_by = ?, @generated_count = @n OUTPUT;
        SELECT @n;
    """, (current_user.get("staff_id"),))
    return {"generated_count": result or 0}


@router.put("/reorder-drafts/{draft_id}/status")
@handle_api_error
@catch_api_errors
def update_draft_status(
    draft_id: str,
    status: str = Query(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Actualizar estado del borrador (draft→sent→confirmed→received)."""
    valid = {"draft", "sent", "confirmed", "received", "cancelled"}
    if status not in valid:
        raise HTTPException(status_code=400, detail=f"Estado inválido. Valores: {valid}")
    timestamp_col = {"sent": "sent_at", "confirmed": "confirmed_at", "received": "received_at"}.get(status)
    extra = f", {timestamp_col} = SYSDATETIME()" if timestamp_col else ""
    db.execute_non_query(f"""
        UPDATE maintenance.purchase_order_drafts
        SET status = ?, modified_at = SYSDATETIME(){extra}
        WHERE id = ? AND is_active = 1
    """, [status, draft_id])
    return {"status": status, "id": draft_id}

@router.post("/reorder-drafts/{draft_id}/cancel")
@handle_api_error
@catch_api_errors
def cancel_reorder_draft(
    draft_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Cancelar un borrador de reorder (draft→cancelled).

    Requisitos:
    - RLS: company_id filter (user solo ve drafts de su empresa)
    - Status: solo drafts en estado 'draft' pueden cancelarse
    - Auditoría: registra cancelación con timestamp + autor
    - TRAN+ROLLBACK: operación atómica

    Errores:
    - 400: draft no existe o ya está cancelado/en_progreso
    - 403: usuario no tiene acceso (RLS)
    - 500: error BD
    """
    # 1. RLS + validación existencia
    rls_sql, rls_params = rls_company_filter(current_user, "spr.")
    sql_check = f"""
        SELECT id, status, company_id
        FROM maintenance.spare_part_reorder_drafts
        WHERE id = ? AND is_active = 1 AND {rls_sql}
    """
    params_check = [draft_id] + list(rls_params)
    result = db.execute_query(sql_check, params_check)

    if not result:
        raise HTTPException(status_code=400, detail="Borrador no encontrado o sin acceso")

    draft = result[0]
    current_status = draft.get("status", "").lower()

    # 2. Validación transición: solo 'draft' puede cancelarse
    if current_status != "draft":
        raise HTTPException(
            status_code=400,
            detail=f"No se puede cancelar un borrador en estado '{current_status}'. "
                   f"Solo pueden cancelarse borradores en estado 'draft'."
        )

    # 3. Cancelación con auditoría TRAN+ROLLBACK
    staff_id = current_user.get("staff_id")
    try:
        db.execute_non_query("""
            BEGIN TRANSACTION;

            UPDATE maintenance.spare_part_reorder_drafts
            SET status = 'cancelled',
                modified_at = SYSDATETIME(),
                modified_by = ?
            WHERE id = ? AND is_active = 1;

            -- Auditoría: registrar cancelación en audit trail
            -- (tabla opcional audit_events si existe)
            INSERT INTO dbo.audit_events (
                entity_type, entity_id, action, performed_by,
                old_value, new_value, timestamp
            )
            VALUES (
                'spare_part_reorder_draft',
                ?,
                'CANCEL',
                ?,
                'draft',
                'cancelled',
                SYSDATETIME()
            );

            COMMIT TRANSACTION;
        """, [staff_id, draft_id, draft_id, staff_id])

    except Exception as e:
        # ROLLBACK automático por excepción
        logger.error(f"Error cancelando reorder draft {draft_id}: {str(e)}")
        raise HTTPException(status_code=500, detail="Error cancelando borrador")

    return {
        "id": draft_id,
        "status": "cancelled",
        "message": "Borrador cancelado correctamente",
        "cancelled_at": None,  # BD retorna SYSDATETIME() del update
        "cancelled_by": staff_id
    }


@router.post("/reorder-drafts")
@handle_api_error
@catch_api_errors
def create_reorder_draft(
    payload: ReorderDraftCreateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Crear un nuevo borrador de reaprovisionamiento con priority + SLA.

    Requisitos:
    - Cantidad >= 1
    - Priority: critical/normal/low (default: normal)
    - target_delivery_date >= hoy (SLA constraint)
    - company_id heredado del usuario
    - Auditoría: created_by + created_at

    Endpoint: POST /reorder-drafts
    Body:
    {
        "spare_id": "uuid...",
        "suggested_qty": 10,
        "priority": "critical",
        "target_delivery_date": "2026-07-10T00:00:00"
    }
    """
    staff_id = current_user.get("staff_id")
    company_id = current_user.get("company_id")

    if not company_id:
        raise HTTPException(status_code=400, detail="Usuario sin empresa asignada")

    try:
        db.execute_non_query("""
            BEGIN TRANSACTION;

            INSERT INTO [maintenance].[spare_part_reorder_drafts] (
                [id],
                [spare_id],
                [suggested_qty],
                [priority],
                [target_delivery_date],
                [status],
                [company_id],
                [is_active],
                [created_at],
                [created_by],
                [modified_at],
                [modified_by]
            )
            VALUES (
                NEWID(),
                ?,
                ?,
                ?,
                ?,
                'draft',
                ?,
                1,
                sysutcdatetime(),
                ?,
                sysutcdatetime(),
                ?
            );

            COMMIT TRANSACTION;
        """, [
            payload.spare_id,
            payload.suggested_qty,
            payload.priority.value,
            payload.target_delivery_date,
            company_id,
            staff_id,
            staff_id
        ])

        return {
            "message": "Borrador de reaprovisionamiento creado correctamente",
            "priority": payload.priority.value,
            "target_delivery_date": payload.target_delivery_date,
            "status": "draft"
        }

    except Exception as e:
        logger.error(f"Error creando reorder draft: {str(e)}")
        raise HTTPException(status_code=500, detail="Error creando borrador de reaprovisionamiento")


@router.put("/reorder-drafts/{draft_id}/priority")
@handle_api_error
@catch_api_errors
def update_reorder_priority(
    draft_id: str,
    payload: ReorderDraftUpdateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Actualizar prioridad y fecha de entrega de un borrador.

    Requisitos:
    - Solo borradores en estado 'draft' o 'sent' pueden modificarse
    - target_delivery_date >= hoy (SLA constraint)
    - Auditoría: modified_by + modified_at

    Endpoint: PUT /reorder-drafts/{draft_id}/priority
    Body:
    {
        "priority": "critical",
        "target_delivery_date": "2026-07-10T00:00:00"
    }
    """
    staff_id = current_user.get("staff_id")
    rls_sql, rls_params = rls_company_filter(current_user, "spr.")

    # Validar que al menos un campo sea actualizado
    if payload.priority is None and payload.target_delivery_date is None:
        raise HTTPException(status_code=400, detail="Debe proporcionar priority o target_delivery_date")

    # Verificar que el borrador existe y el usuario tiene acceso
    sql_check = f"""
        SELECT id, status, company_id
        FROM [maintenance].[spare_part_reorder_drafts]
        WHERE id = ? AND is_active = 1 AND {rls_sql}
    """
    params_check = [draft_id] + list(rls_params)
    result = db.execute_query(sql_check, params_check)

    if not result:
        raise HTTPException(status_code=404, detail="Borrador no encontrado o sin acceso")

    draft = result[0]
    current_status = draft.get("status", "").lower()

    # Validar estado: solo 'draft' y 'sent' pueden modificarse
    if current_status not in ("draft", "sent"):
        raise HTTPException(
            status_code=400,
            detail=f"No se puede modificar un borrador en estado '{current_status}'. "
                   f"Solo pueden modificarse borradores en estado 'draft' o 'sent'."
        )

    try:
        # Construir UPDATE dinámico según qué campos se proporcionen
        update_fields = []
        update_params = []

        if payload.priority is not None:
            update_fields.append("[priority] = ?")
            update_params.append(payload.priority.value)

        if payload.target_delivery_date is not None:
            update_fields.append("[target_delivery_date] = ?")
            update_params.append(payload.target_delivery_date)

        update_fields.append("[modified_at] = sysutcdatetime()")
        update_fields.append("[modified_by] = ?")
        update_params.append(staff_id)

        update_fields_str = ", ".join(update_fields)
        update_params.append(draft_id)

        db.execute_non_query(f"""
            BEGIN TRANSACTION;

            UPDATE [maintenance].[spare_part_reorder_drafts]
            SET {update_fields_str}
            WHERE id = ? AND is_active = 1;

            -- Registrar en audit log si existe
            IF OBJECT_ID('dbo.audit_ledger', 'U') IS NOT NULL
            BEGIN
                INSERT INTO [dbo].[audit_ledger] (
                    [entity_type],
                    [entity_id],
                    [action],
                    [table_name],
                    [performed_by],
                    [timestamp],
                    [changed_fields]
                )
                VALUES (
                    'spare_part_reorder_draft',
                    ?,
                    'PRIORITY_UPDATE',
                    'spare_part_reorder_drafts',
                    ?,
                    sysutcdatetime(),
                    CONCAT('priority=', ?, '; target_delivery=', ?)
                );
            END

            COMMIT TRANSACTION;
        """, update_params + [draft_id, staff_id, payload.priority.value if payload.priority else 'N/A', payload.target_delivery_date])

        return {
            "id": draft_id,
            "priority": payload.priority.value if payload.priority else None,
            "target_delivery_date": payload.target_delivery_date,
            "message": "Prioridad y fecha de entrega actualizadas correctamente"
        }

    except Exception as e:
        logger.error(f"Error actualizando prioridad del reorder draft {draft_id}: {str(e)}")
        raise HTTPException(status_code=500, detail="Error actualizando borrador de reaprovisionamiento")


# ── GAP 4: Certificates (CoC/CoA) ────────────────────────────────────────


