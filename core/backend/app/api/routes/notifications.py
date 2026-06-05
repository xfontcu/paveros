"""
Notifications Router - PaverBD
In-app notification system: unread count, list, mark read, mark all read.
Any authenticated user (L1+) can access their own notifications.
Auto-alerts: detección automática de alertas de negocio (pipeline, stock, NCs, facturas).
"""
import logging
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Query
from typing import Optional
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/notifications/count")
@catch_api_errors
async def get_unread_count(
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Returns the count of unread notifications for the current user."""
    staff_id = current_user.get("staff_id")
    if not staff_id:
        return {"unread_count": 0}
    row = db.execute_query(
        """SELECT COUNT(*) as cnt
           FROM dome_core.notifications
           WHERE staff_id = ? AND is_read = 0 AND is_active = 1
             AND (expires_at IS NULL OR expires_at > SYSDATETIME())""",
        (staff_id,),
    )
    return {"unread_count": row[0]["cnt"] if row else 0}


@router.get("/notifications")
@catch_api_errors
async def list_notifications(
    unread_only: bool = Query(False, description="If true, only unread"),
    limit: int = Query(30, ge=1, le=100),
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """List notifications for the current user, ordered by most recent."""
    staff_id = current_user.get("staff_id")
    if not staff_id:
        return {"notifications": [], "count": 0}

    rls_sql, rls_params = rls_company_filter(current_user)
    base = f"""SELECT TOP (?) id, staff_id, company_id, notification_type,
                     title, message, severity, entity_type, entity_id,
                     route_path, is_read, read_at, created_at, expires_at
              FROM dome_core.notifications
              WHERE staff_id = ? AND is_active = 1
                AND (expires_at IS NULL OR expires_at > SYSDATETIME())
                AND {rls_sql}"""
    params = [limit, staff_id] + rls_params

    if unread_only:
        base += " AND is_read = 0"

    base += " ORDER BY created_at DESC"

    rows = db.execute_query(base, tuple(params))
    return {"notifications": rows, "count": len(rows)}


@router.put("/notifications/{notification_id}/read")
@catch_api_errors
async def mark_as_read(
    notification_id: UUID,
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Mark a single notification as read."""
    staff_id = current_user.get("staff_id")
    if not staff_id:
        raise HTTPException(status_code=403, detail="No staff_id")
    affected = db.execute_non_query(
        """UPDATE dome_core.notifications
           SET is_read = 1, read_at = SYSDATETIME()
           WHERE id = ? AND staff_id = ? AND is_read = 0""",
        (str(notification_id), staff_id),
    )
    if affected == 0:
        # May already be read or not belong to user
        return {"updated": False, "detail": "Notification not found or already read"}
    return {"updated": True}


@router.put("/notifications/read-all")
@catch_api_errors
async def mark_all_read(
    current_user: dict = Depends(get_current_user),
    db: Database = Depends(get_db),
):
    """Mark all unread notifications as read for the current user."""
    staff_id = current_user.get("staff_id")
    if not staff_id:
        raise HTTPException(status_code=403, detail="No staff_id")
    affected = db.execute_non_query(
        """UPDATE dome_core.notifications
           SET is_read = 1, read_at = SYSDATETIME()
           WHERE staff_id = ? AND is_read = 0 AND is_active = 1""",
        (staff_id,),
    )
    return {"updated": True, "count": affected or 0}


@router.post("/notifications/auto-alerts")
@catch_api_errors
async def generate_auto_alerts(
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db),
):
    """Detecta alertas de negocio y crea notificaciones automáticas.
    Requiere nivel 4+. Detecta:
    - Pipeline estancado (oportunidades sin actividad >30 días)
    - Stock bajo mínimo
    - NCs abiertas >15 días
    - Facturas vencidas
    """
    staff_id = current_user.get("staff_id")
    company_id = current_user.get("company_id")
    alerts_created = 0

    # 1. Pipeline estancado: oportunidades sin modificar >30 días y no cerradas
    stale_pipeline_sql = """
        SELECT id, opportunity_code, title, status, modified_at
        FROM commercial.opportunities
        WHERE is_active = 1
          AND status NOT IN ('ganada', 'perdida', 'cerrada')
          AND modified_at < DATEADD(DAY, -30, SYSDATETIME())
    """
    stale_opps = db.execute_query(stale_pipeline_sql, [])
    for opp in (stale_opps or []):
        db.execute_non_query(
            """INSERT INTO dome_core.notifications
               (staff_id, company_id, notification_type, title, message,
                severity, entity_type, entity_id, route_path)
               VALUES (?, ?, 'auto_alert', ?, ?, 'warning', 'opportunity', ?, '/commercial/dashboard')""",
            [
                staff_id, company_id,
                f"Pipeline estancado: {opp.get('opportunity_code', '')}",
                f"La oportunidad \"{opp.get('title', '')}\" lleva >30 dias sin actividad (estado: {opp.get('status', '')}).",
                str(opp["id"]),
            ],
        )
        alerts_created += 1

    # 2. Stock bajo mínimo
    low_stock_sql = """
        SELECT dc.id, dc.component_name, dc.min_stock_level,
               sl.available_quantity
        FROM maintenance.stock_levels sl
        JOIN engineering.die_components dc ON dc.id = sl.component_def_id
        WHERE dc.min_stock_level > 0
          AND sl.available_quantity < dc.min_stock_level
    """
    low_stock = db.execute_query(low_stock_sql, [])
    for item in (low_stock or []):
        db.execute_non_query(
            """INSERT INTO dome_core.notifications
               (staff_id, company_id, notification_type, title, message,
                severity, entity_type, entity_id, route_path)
               VALUES (?, ?, 'auto_alert', ?, ?, 'critical', 'component', ?, '/stock')""",
            [
                staff_id, company_id,
                f"Stock bajo: {item.get('component_name', '')}",
                f"Disponible: {item.get('available_quantity', 0)} / Minimo: {item.get('min_stock_level', 0)}.",
                str(item["id"]),
            ],
        )
        alerts_created += 1

    # 3. NCs abiertas >15 días
    old_ncs_sql = """
        SELECT id, nc_code, title, severity, created_at
        FROM quality.non_conformities
        WHERE is_active = 1
          AND status NOT IN ('cerrada', 'resuelta')
          AND created_at < DATEADD(DAY, -15, SYSDATETIME())
    """
    old_ncs = db.execute_query(old_ncs_sql, [])
    for nc in (old_ncs or []):
        db.execute_non_query(
            """INSERT INTO dome_core.notifications
               (staff_id, company_id, notification_type, title, message,
                severity, entity_type, entity_id, route_path)
               VALUES (?, ?, 'auto_alert', ?, ?, 'warning', 'non_conformity', ?, '/quality/reactive')""",
            [
                staff_id, company_id,
                f"NC abierta >15d: {nc.get('nc_code', '')}",
                f"\"{nc.get('title', '')}\" (severidad: {nc.get('severity', 'N/A')}) lleva >15 dias abierta.",
                str(nc["id"]),
            ],
        )
        alerts_created += 1

    # 4. Facturas vencidas (due_date pasada, no pagadas)
    overdue_sql = """
        SELECT id, invoice_number, due_date, total_amount_eur, status
        FROM commercial.invoices
        WHERE is_active = 1
          AND status NOT IN ('pagada', 'anulada', 'cancelada')
          AND due_date < CAST(SYSDATETIME() AS DATE)
    """
    overdue = db.execute_query(overdue_sql, [])
    for inv in (overdue or []):
        db.execute_non_query(
            """INSERT INTO dome_core.notifications
               (staff_id, company_id, notification_type, title, message,
                severity, entity_type, entity_id, route_path)
               VALUES (?, ?, 'auto_alert', ?, ?, 'critical', 'invoice', ?, '/financial/invoices')""",
            [
                staff_id, company_id,
                f"Factura vencida: {inv.get('invoice_number', '')}",
                f"Vencimiento: {inv.get('due_date', '')}. Importe: {inv.get('total_amount_eur', 0)} EUR. Estado: {inv.get('status', '')}.",
                str(inv["id"]),
            ],
        )
        alerts_created += 1

    return {
        "alerts_created": alerts_created,
        "detail": {
            "stale_pipeline": len(stale_opps or []),
            "low_stock": len(low_stock or []),
            "old_ncs": len(old_ncs or []),
            "overdue_invoices": len(overdue or []),
        },
    }
