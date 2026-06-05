"""
Sage Integration Router - PaverBD
Real sync endpoints for Sage ERP: invoices, suppliers, customers, sync history.
L4+ required for sync operations, L3+ for read-only views.

Export format: JSON with SAGE-compatible field names.
Supports incremental sync (only records modified since last sync).
Uses RLS company filtering.
"""
import logging
import uuid
from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field
from typing import Optional
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ---------------------------------------------------------------------------
# Pydantic models
# ---------------------------------------------------------------------------

class SyncRequest(BaseModel):
    """Optional params for sync endpoints."""
    incremental: bool = Field(True, description="Only sync records modified since last sync")
    dry_run: bool = Field(False, description="Preview what would be synced without writing")
    limit: int = Field(5000, ge=1, le=50000, description="Max records per batch")


class SyncResult(BaseModel):
    sync_id: str
    sync_type: str
    status: str
    records_read: int
    records_exported: int
    records_skipped: int
    records_errored: int
    started_at: str
    completed_at: str
    duration_ms: int
    dry_run: bool
    export_data: Optional[list] = None


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

@catch_api_errors
def _get_last_sync_at(db: Database, entity_name: str) -> Optional[str]:
    """Get the timestamp of the last successful sync for an entity."""
    rows = db.execute_query(
        """SELECT TOP 1 finished_at
           FROM integration.sage_sync_log
           WHERE entity_name = ? AND status = 'completed'
           ORDER BY finished_at DESC""",
        (entity_name,),
    )
    if rows and rows[0].get("finished_at"):
        return str(rows[0]["finished_at"])
    return None


@catch_api_errors
def _log_sync(
    db: Database,
    sync_id: str,
    entity_name: str,
    status: str,
    started_at: datetime,
    completed_at: datetime,
    records_read: int,
    records_exported: int,
    records_skipped: int,
    records_errored: int,
    error_message: Optional[str],
    triggered_by: str,
    company_id: Optional[int],
):
    """Write a sync log entry to integration.sage_sync_log.

    Uses existing columns (entity_name, finished_at, records_created)
    plus new columns added by migration 168 (records_exported, company_id).
    """
    duration_ms = int((completed_at - started_at).total_seconds() * 1000)
    db.execute_non_query(
        """INSERT INTO integration.sage_sync_log
               (id, entity_name, started_at, finished_at, status,
                duration_ms, records_read, records_created, records_updated,
                records_skipped, records_errored,
                error_message, triggered_by, records_exported, company_id)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            sync_id, entity_name, started_at, completed_at, status,
            duration_ms, records_read, records_exported, 0,
            records_skipped, records_errored,
            error_message, triggered_by, records_exported, company_id,
        ),
    )


@catch_api_errors
def _format_sage_date(d) -> Optional[str]:
    """Format a date/datetime to SAGE-compatible YYYYMMDD string."""
    if d is None:
        return None
    if isinstance(d, str):
        return d.replace("-", "")[:8]
    return d.strftime("%Y%m%d")


@catch_api_errors
def _safe_str(v, max_len: int = 255) -> Optional[str]:
    """Safely convert a value to string, truncating if needed."""
    if v is None:
        return None
    s = str(v).strip()
    return s[:max_len] if len(s) > max_len else s


# ---------------------------------------------------------------------------
# 1. GET /sync-status  (existing, improved)
# ---------------------------------------------------------------------------

@router.get("/sync-status")
@catch_api_errors
async def sage_sync_status(
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db),
):
    """Current sync status: last sync times per entity, pending items, errors."""
    # Last successful sync per entity type
    last_syncs = db.execute_query(
        """SELECT entity_name,
                  MAX(CASE WHEN status = 'completed' THEN finished_at END) AS last_success,
                  COUNT(*) AS total_runs,
                  SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) AS successful_runs,
                  SUM(CASE WHEN status = 'error' THEN 1 ELSE 0 END) AS failed_runs,
                  SUM(ISNULL(records_exported, records_created)) AS total_records_exported
           FROM integration.sage_sync_log
           GROUP BY entity_name
           ORDER BY entity_name"""
    )

    # Last 10 sync logs
    recent_logs = db.execute_query(
        """SELECT TOP 10 id, entity_name, started_at, finished_at, status,
                  duration_ms, records_read,
                  ISNULL(records_exported, records_created) AS records_exported,
                  records_skipped, records_errored, error_message,
                  triggered_by, company_id
           FROM integration.sage_sync_log
           ORDER BY started_at DESC"""
    )

    # Pending exports count (from existing table)
    pending = db.execute_query(
        """SELECT COUNT(*) as cnt FROM integration.sage_pending_exports
           WHERE status IN ('pending', 'retry')"""
    )

    # Error count (last 24h)
    errors_24h = db.execute_query(
        """SELECT COUNT(*) as cnt FROM integration.sage_sync_log
           WHERE status = 'error' AND started_at > DATEADD(HOUR, -24, SYSDATETIME())"""
    )

    return {
        "last_syncs_by_entity": last_syncs,
        "recent_logs": recent_logs,
        "pending_export_count": pending[0]["cnt"] if pending else 0,
        "errors_last_24h": errors_24h[0]["cnt"] if errors_24h else 0,
    }


# ---------------------------------------------------------------------------
# 2. POST /sync/invoices
# ---------------------------------------------------------------------------

@router.post("/sync/invoices")
@catch_api_errors
async def sync_invoices(
    body: SyncRequest = SyncRequest(),
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db),
):
    """
    Export invoices to SAGE-compatible JSON format.
    Reads from commercial.invoices + financial.invoice_lines.
    Supports incremental sync (only modified since last successful sync).
    """
    sync_id = str(uuid.uuid4())
    staff_id = current_user.get("staff_id", "unknown")
    started_at = datetime.utcnow()
    rls_sql, rls_params = rls_company_filter(current_user, "i.")
    company_id = current_user.get("company_id")

    try:
        # Determine incremental cutoff
        last_sync = _get_last_sync_at(db, "invoices") if body.incremental else None

        # Build query
        where_clauses = ["i.is_active = 1"]
        params: list = []

        if rls_sql != "1=1":
            where_clauses.append(rls_sql)
            params.extend(rls_params)

        if last_sync:
            where_clauses.append("i.modified_at > ?")
            params.append(last_sync)

        where_str = " AND ".join(where_clauses)
        params.append(body.limit)

        # Refactor N+1 -> 1 query: FOR JSON PATH subquery para lineas de factura
        import json as _json
        invoices_sql = f"""
            SELECT TOP (?)
                i.id, i.invoice_number, i.company_id,
                i.customer_id, i.order_id, i.delivery_note_id,
                i.invoice_date, i.due_date,
                i.total_amount_eur, i.tax_rate_pct, i.tax_amount_eur,
                i.total_with_tax_eur, i.status, i.sage_reference,
                i.currency_code, i.notes,
                i.created_at, i.modified_at,
                c.customer_code, c.customer_name, c.tax_id AS customer_tax_id,
                (
                    SELECT il.line_number, il.description, il.quantity,
                           il.unit_price_eur, il.total_eur, il.product_id
                    FROM financial.invoice_lines il
                    WHERE il.invoice_id = i.id AND il.is_active = 1
                    ORDER BY il.line_number
                    FOR JSON PATH
                ) AS lines_json
            FROM commercial.invoices i
            LEFT JOIN engineering.customers c ON c.id = i.customer_id
            WHERE {where_str}
            ORDER BY i.invoice_date DESC, i.invoice_number DESC
        """
        # TOP param must be first in params for SQL Server
        ordered_params = [params[-1]] + params[:-1]

        rows = db.execute_query(invoices_sql, tuple(ordered_params))

        records_read = len(rows)
        records_exported = 0
        records_skipped = 0
        records_errored = 0
        export_data = []

        for inv in rows:
            try:
                inv_id = str(inv["id"])

                # Deserializar lineas desde JSON (ya viene de la query principal)
                raw_lines = inv.get("lines_json")
                lines_rows = _json.loads(raw_lines) if raw_lines else []

                sage_lines = []
                for ln in lines_rows:
                    sage_lines.append({
                        "LINEA": ln.get("line_number"),
                        "DESCRIPCION": _safe_str(ln.get("description")),
                        "CANTIDAD": float(ln.get("quantity", 0)),
                        "PRECIO_UNITARIO": float(ln.get("unit_price_eur", 0)),
                        "IMPORTE": float(ln.get("total_eur", 0)),
                    })

                sage_record = {
                    "TIPO_REGISTRO": "FACTURA",
                    "NUMERO_FACTURA": _safe_str(inv.get("invoice_number"), 20),
                    "FECHA_FACTURA": _format_sage_date(inv.get("invoice_date")),
                    "FECHA_VENCIMIENTO": _format_sage_date(inv.get("due_date")),
                    "CODIGO_CLIENTE": _safe_str(inv.get("customer_code"), 15),
                    "NOMBRE_CLIENTE": _safe_str(inv.get("customer_name"), 80),
                    "NIF_CLIENTE": _safe_str(inv.get("customer_tax_id"), 20),
                    "BASE_IMPONIBLE": float(inv.get("total_amount_eur", 0)),
                    "PORCENTAJE_IVA": float(inv.get("tax_rate_pct", 0)),
                    "CUOTA_IVA": float(inv.get("tax_amount_eur", 0)),
                    "TOTAL_FACTURA": float(inv.get("total_with_tax_eur", 0)),
                    "DIVISA": _safe_str(inv.get("currency_code", "EUR"), 3),
                    "ESTADO": _safe_str(inv.get("status"), 20),
                    "REFERENCIA_SAGE": _safe_str(inv.get("sage_reference"), 30),
                    "EMPRESA_ID": inv.get("company_id"),
                    "PAVER_ID": inv_id,
                    "LINEAS": sage_lines,
                    "NUM_LINEAS": len(sage_lines),
                    "OBSERVACIONES": _safe_str(inv.get("notes"), 500),
                }

                export_data.append(sage_record)
                records_exported += 1

            except Exception as line_err:
                logger.warning("Error exporting invoice %s: %s", inv.get("invoice_number"), line_err)
                records_errored += 1

        completed_at = datetime.utcnow()
        status = "completed" if records_errored == 0 else "completed_with_errors"

        # Log unless dry run
        if not body.dry_run:
            _log_sync(
                db, sync_id, "invoices", status, started_at, completed_at,
                records_read, records_exported, records_skipped, records_errored,
                None, str(staff_id), company_id,
            )

        result = {
            "sync_id": sync_id,
            "sync_type": "invoices",
            "status": status,
            "records_read": records_read,
            "records_exported": records_exported,
            "records_skipped": records_skipped,
            "records_errored": records_errored,
            "started_at": started_at.isoformat(),
            "completed_at": completed_at.isoformat(),
            "duration_ms": int((completed_at - started_at).total_seconds() * 1000),
            "dry_run": body.dry_run,
            "incremental": body.incremental,
            "last_sync_cutoff": last_sync,
        }

        if body.dry_run or records_exported <= 500:
            result["export_data"] = export_data
        else:
            result["export_data_truncated"] = export_data[:100]
            result["message"] = f"Showing first 100 of {records_exported} records. Full data available via file export."

        logger.info(
            "Sage invoice sync %s by %s: %d read, %d exported, %d errors",
            sync_id, staff_id, records_read, records_exported, records_errored,
        )
        return result

    except Exception as e:
        completed_at = datetime.utcnow()
        _log_sync(
            db, sync_id, "invoices", "error", started_at, completed_at,
            0, 0, 0, 0, str(e)[:2000], str(staff_id), company_id,
        )
        logger.exception("Sage invoice sync failed: sync_id=%s", sync_id)
        raise HTTPException(status_code=500, detail="Invoice sync failed")


# ---------------------------------------------------------------------------
# 3. POST /sync/suppliers
# ---------------------------------------------------------------------------

@router.post("/sync/suppliers")
@catch_api_errors
async def sync_suppliers(
    body: SyncRequest = SyncRequest(),
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db),
):
    """
    Export suppliers to SAGE-compatible JSON format.
    Reads from master.suppliers. Supports incremental sync.
    """
    sync_id = str(uuid.uuid4())
    staff_id = current_user.get("staff_id", "unknown")
    started_at = datetime.utcnow()
    company_id = current_user.get("company_id")

    try:
        last_sync = _get_last_sync_at(db, "suppliers") if body.incremental else None

        where_clauses = ["s.is_active = 1"]
        params: list = []

        if last_sync:
            where_clauses.append("s.modified_at > ?")
            params.append(last_sync)

        where_str = " AND ".join(where_clauses)
        params.append(body.limit)

        suppliers_sql = f"""
            SELECT TOP (?)
                s.id, s.code, s.name, s.tax_id,
                s.country_code, s.is_homologated, s.supplier_type,
                s.lead_time_days, s.payment_terms_days,
                s.created_at, s.modified_at
            FROM master.suppliers s
            WHERE {where_str}
            ORDER BY s.code
        """
        ordered_params = [params[-1]] + params[:-1]

        rows = db.execute_query(suppliers_sql, tuple(ordered_params))

        records_read = len(rows)
        records_exported = 0
        records_skipped = 0
        records_errored = 0
        export_data = []

        for sup in rows:
            try:
                sage_record = {
                    "TIPO_REGISTRO": "PROVEEDOR",
                    "CODIGO_PROVEEDOR": _safe_str(sup.get("code"), 15),
                    "NOMBRE_PROVEEDOR": _safe_str(sup.get("name"), 80),
                    "NIF_PROVEEDOR": _safe_str(sup.get("tax_id"), 20),
                    "PAIS": _safe_str(sup.get("country_code"), 3),
                    "HOMOLOGADO": bool(sup.get("is_homologated", False)),
                    "TIPO": _safe_str(sup.get("supplier_type"), 30),
                    "PLAZO_ENTREGA_DIAS": sup.get("lead_time_days"),
                    "CONDICIONES_PAGO_DIAS": sup.get("payment_terms_days"),
                    "PAVER_ID": str(sup["id"]),
                    "FECHA_ALTA": _format_sage_date(sup.get("created_at")),
                    "FECHA_MODIFICACION": _format_sage_date(sup.get("modified_at")),
                }
                export_data.append(sage_record)
                records_exported += 1

            except Exception as line_err:
                logger.warning("Error exporting supplier %s: %s", sup.get("code"), line_err)
                records_errored += 1

        completed_at = datetime.utcnow()
        status = "completed" if records_errored == 0 else "completed_with_errors"

        if not body.dry_run:
            _log_sync(
                db, sync_id, "suppliers", status, started_at, completed_at,
                records_read, records_exported, records_skipped, records_errored,
                None, str(staff_id), company_id,
            )

        result = {
            "sync_id": sync_id,
            "sync_type": "suppliers",
            "status": status,
            "records_read": records_read,
            "records_exported": records_exported,
            "records_skipped": records_skipped,
            "records_errored": records_errored,
            "started_at": started_at.isoformat(),
            "completed_at": completed_at.isoformat(),
            "duration_ms": int((completed_at - started_at).total_seconds() * 1000),
            "dry_run": body.dry_run,
            "incremental": body.incremental,
            "last_sync_cutoff": last_sync,
            "export_data": export_data,
        }

        logger.info(
            "Sage supplier sync %s by %s: %d read, %d exported",
            sync_id, staff_id, records_read, records_exported,
        )
        return result

    except Exception as e:
        completed_at = datetime.utcnow()
        _log_sync(
            db, sync_id, "suppliers", "error", started_at, completed_at,
            0, 0, 0, 0, str(e)[:2000], str(staff_id), company_id,
        )
        logger.exception("Sage supplier sync failed: sync_id=%s", sync_id)
        raise HTTPException(status_code=500, detail="Supplier sync failed")


# ---------------------------------------------------------------------------
# 4. POST /sync/customers
# ---------------------------------------------------------------------------

@router.post("/sync/customers")
@catch_api_errors
async def sync_customers(
    body: SyncRequest = SyncRequest(),
    current_user: dict = Depends(require_security_level(4)),
    db: Database = Depends(get_db),
):
    """
    Export customers to SAGE-compatible JSON format.
    Reads from engineering.customers. Supports incremental sync.
    """
    sync_id = str(uuid.uuid4())
    staff_id = current_user.get("staff_id", "unknown")
    started_at = datetime.utcnow()
    company_id = current_user.get("company_id")

    try:
        last_sync = _get_last_sync_at(db, "customers") if body.incremental else None

        where_clauses = ["c.is_active = 1"]
        params: list = []

        if last_sync:
            where_clauses.append("c.modified_at > ?")
            params.append(last_sync)

        where_str = " AND ".join(where_clauses)
        params.append(body.limit)

        customers_sql = f"""
            SELECT TOP (?)
                c.id, c.customer_code, c.customer_name, c.trade_name,
                c.tax_id, c.country, c.city, c.address, c.postal_code,
                c.contact_name, c.contact_email, c.contact_phone,
                c.default_payment_terms_days,
                c.created_at, c.modified_at
            FROM engineering.customers c
            WHERE {where_str}
            ORDER BY c.customer_code
        """
        ordered_params = [params[-1]] + params[:-1]

        rows = db.execute_query(customers_sql, tuple(ordered_params))

        records_read = len(rows)
        records_exported = 0
        records_skipped = 0
        records_errored = 0
        export_data = []

        for cust in rows:
            try:
                sage_record = {
                    "TIPO_REGISTRO": "CLIENTE",
                    "CODIGO_CLIENTE": _safe_str(cust.get("customer_code"), 15),
                    "NOMBRE_CLIENTE": _safe_str(cust.get("customer_name"), 80),
                    "NOMBRE_COMERCIAL": _safe_str(cust.get("trade_name"), 80),
                    "NIF_CLIENTE": _safe_str(cust.get("tax_id"), 20),
                    "PAIS": _safe_str(cust.get("country"), 3),
                    "CIUDAD": _safe_str(cust.get("city"), 50),
                    "DIRECCION": _safe_str(cust.get("address"), 120),
                    "CODIGO_POSTAL": _safe_str(cust.get("postal_code"), 10),
                    "CONTACTO_NOMBRE": _safe_str(cust.get("contact_name"), 80),
                    "CONTACTO_EMAIL": _safe_str(cust.get("contact_email"), 120),
                    "CONTACTO_TELEFONO": _safe_str(cust.get("contact_phone"), 20),
                    "CONDICIONES_PAGO_DIAS": cust.get("default_payment_terms_days"),
                    "PAVER_ID": str(cust["id"]),
                    "FECHA_ALTA": _format_sage_date(cust.get("created_at")),
                    "FECHA_MODIFICACION": _format_sage_date(cust.get("modified_at")),
                }
                export_data.append(sage_record)
                records_exported += 1

            except Exception as line_err:
                logger.warning("Error exporting customer %s: %s", cust.get("customer_code"), line_err)
                records_errored += 1

        completed_at = datetime.utcnow()
        status = "completed" if records_errored == 0 else "completed_with_errors"

        if not body.dry_run:
            _log_sync(
                db, sync_id, "customers", status, started_at, completed_at,
                records_read, records_exported, records_skipped, records_errored,
                None, str(staff_id), company_id,
            )

        result = {
            "sync_id": sync_id,
            "sync_type": "customers",
            "status": status,
            "records_read": records_read,
            "records_exported": records_exported,
            "records_skipped": records_skipped,
            "records_errored": records_errored,
            "started_at": started_at.isoformat(),
            "completed_at": completed_at.isoformat(),
            "duration_ms": int((completed_at - started_at).total_seconds() * 1000),
            "dry_run": body.dry_run,
            "incremental": body.incremental,
            "last_sync_cutoff": last_sync,
            "export_data": export_data,
        }

        logger.info(
            "Sage customer sync %s by %s: %d read, %d exported",
            sync_id, staff_id, records_read, records_exported,
        )
        return result

    except Exception as e:
        completed_at = datetime.utcnow()
        _log_sync(
            db, sync_id, "customers", "error", started_at, completed_at,
            0, 0, 0, 0, str(e)[:2000], str(staff_id), company_id,
        )
        logger.exception("Sage customer sync failed: sync_id=%s", sync_id)
        raise HTTPException(status_code=500, detail="Customer sync failed")


# ---------------------------------------------------------------------------
# 5. GET /sync/history
# ---------------------------------------------------------------------------

@router.get("/sync/history")
@catch_api_errors
async def sync_history(
    sync_type: Optional[str] = Query(None, description="Filter: invoices|suppliers|customers"),
    status: Optional[str] = Query(None, description="Filter: completed|error|completed_with_errors"),
    limit: int = Query(50, ge=1, le=200),
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db),
):
    """View past sync operations with status, counts, and timing."""
    where_clauses = ["1=1"]
    params: list = []

    if sync_type:
        where_clauses.append("entity_name = ?")
        params.append(sync_type)

    if status:
        where_clauses.append("status = ?")
        params.append(status)

    where_str = " AND ".join(where_clauses)
    params.append(limit)

    rows = db.execute_query(
        f"""SELECT TOP (?) id, entity_name AS sync_type, started_at,
                   finished_at AS completed_at, status,
                   duration_ms, records_read,
                   ISNULL(records_exported, records_created) AS records_exported,
                   records_skipped, records_errored,
                   error_message, triggered_by, company_id
            FROM integration.sage_sync_log
            WHERE {where_str}
            ORDER BY started_at DESC""",
        tuple([params[-1]] + params[:-1]),
    )

    # Summary stats
    stats = db.execute_query(
        """SELECT entity_name AS sync_type,
                  COUNT(*) AS total_runs,
                  SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) AS success,
                  SUM(CASE WHEN status = 'error' THEN 1 ELSE 0 END) AS errors,
                  SUM(ISNULL(records_exported, records_created)) AS total_exported,
                  AVG(duration_ms) AS avg_duration_ms,
                  MAX(finished_at) AS last_run
           FROM integration.sage_sync_log
           GROUP BY entity_name"""
    )

    return {
        "history": rows,
        "count": len(rows),
        "summary_by_type": stats,
    }


# ---------------------------------------------------------------------------
# 6. GET /pending-exports  (kept from original)
# ---------------------------------------------------------------------------

@router.get("/pending-exports")
@catch_api_errors
async def sage_pending_exports(
    limit: int = Query(50, ge=1, le=200),
    status_filter: Optional[str] = Query(None, description="pending|retry|error|sent|confirmed"),
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db),
):
    """Items pending export to Sage."""
    base = """SELECT TOP (?) id, entity_name, operation, paver_id,
                     paver_table, export_data, status, priority,
                     retry_count, max_retries, last_attempt_at,
                     last_error, sage_confirmation_id, confirmed_at,
                     created_at, created_by
              FROM integration.sage_pending_exports
              WHERE 1=1"""
    params: list = [limit]

    if status_filter:
        base += " AND status = ?"
        params.append(status_filter)
    else:
        base += " AND status IN ('pending', 'retry')"

    base += " ORDER BY priority DESC, created_at ASC"

    rows = db.execute_query(base, tuple(params))
    return {"pending_exports": rows, "count": len(rows)}


# ---------------------------------------------------------------------------
# 7. GET /entity-map  (kept from original)
# ---------------------------------------------------------------------------

@router.get("/entity-map")
@catch_api_errors
async def sage_entity_map(
    entity_name: Optional[str] = Query(None),
    limit: int = Query(100, ge=1, le=500),
    current_user: dict = Depends(require_security_level(3)),
    db: Database = Depends(get_db),
):
    """View Paver <-> Sage entity mappings."""
    base = """SELECT TOP (?) id, entity_name, sage_code, paver_id,
                     sage_last_modified, paver_last_modified, last_sync_at,
                     sync_status, conflict_fields, created_at, is_active
              FROM integration.sage_entity_map
              WHERE is_active = 1"""
    params: list = [limit]

    if entity_name:
        base += " AND entity_name = ?"
        params.append(entity_name)

    base += " ORDER BY last_sync_at DESC"

    rows = db.execute_query(base, tuple(params))
    return {"entity_map": rows, "count": len(rows)}
