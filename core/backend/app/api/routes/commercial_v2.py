"""Rutas API para Módulo Comercial Completo v2 - PaverBD Migration 106
Oportunidades, Ofertas v2, Pedidos cliente, Albaranes, Facturas,
Reclamaciones y Análisis de rentabilidad.
Incluye tambien endpoints migrados desde commercial.py (v1):
Ofertas v1, Lineas de oferta, DNA Match, Pedidos v1, Contactos de cliente,
Actividad comercial, Pipeline y Escandallo de oferta."""
import logging
from datetime import date, datetime, timedelta
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, Request, Response
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for
from pydantic import BaseModel, Field
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler import handle_api_error
from app.services.retry_patterns import DatabaseRecoveryStrategy
from app.exceptions import DatabaseFailureError
from app.schemas.commercial import (
    OpportunityCreate, OpportunityUpdate,
    QuotationV2Create, QuotationV2Update,
    ClientOrderCreate, ClientOrderUpdate,
    DeliveryNoteCreate, InvoiceCreate,
    ClaimCreate, ClaimUpdate, ProfitabilityUpdate,
    QuotationCreate as QuotationV1Create,
    QuotationUpdate as QuotationV1Update,
    QuotationLineCreate, QuotationLineUpdate,
    LoseData,
    OrderCreate as OrderV1Create,
    OrderUpdate as OrderV1Update,
    ContactCreate, ActivityCreate, DnaMatchRequest,
    CostEstimateCreate, CostEstimateUpdate, CostEstimateClose,
)

logger = logging.getLogger(__name__)

router = APIRouter()
db_retry_strategy = DatabaseRecoveryStrategy()

# ══════════════════════════════════════════════════════════════════════════
# SCHEMAS (centralizados en app.schemas.commercial)
# ══════════════════════════════════════════════════════════════════════════


# ══════════════════════════════════════════════════════════════════════════
# OPPORTUNITIES
# ══════════════════════════════════════════════════════════════════════════

@router.get("/opportunities")
@handle_api_error
@catch_api_errors
def list_opportunities(
    status: Optional[str] = None,
    customer_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista oportunidades con filtros opcionales."""
    rls_sql, rls_params = rls_company_filter(current_user, "o.")
    sql = """
        SELECT o.*, c.customer_name, c.customer_code,
               s.employee_code AS assigned_code
        FROM commercial.opportunities o
          JOIN engineering.customers c ON c.id = o.customer_id
          LEFT JOIN box00_adn.staff s ON s.id = o.assigned_to
        WHERE o.is_active = 1
    """
    sql += f" AND {rls_sql}"
    params = list(rls_params)
    if status:
        sql += " AND o.status = ?"
        params.append(status)
    if customer_id:
        sql += " AND o.customer_id = ?"
        params.append(str(customer_id))
    sql += " ORDER BY o.created_at DESC"
    return db.execute_query(sql, params)


@router.get("/opportunities/{opp_id}")
@handle_api_error
@catch_api_errors
def get_opportunity(
    opp_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        SELECT o.*, c.customer_name, c.customer_code,
               s.employee_code AS assigned_code
        FROM commercial.opportunities o
          JOIN engineering.customers c ON c.id = o.customer_id
          LEFT JOIN box00_adn.staff s ON s.id = o.assigned_to
        WHERE o.id = ? AND o.is_active = 1
    """
    rows = db.execute_query(sql, [str(opp_id)])
    if not rows:
        raise HTTPException(404, "Oportunidad no encontrada")
    return rows[0]


@router.post("/opportunities")
@handle_api_error
@catch_api_errors
def create_opportunity(
    data: OpportunityCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, opportunity_code NVARCHAR(50));
        INSERT INTO commercial.opportunities
          (company_id, customer_id, title, description, contact_name,
           contact_email, contact_phone, source, product_reference,
           attached_drawing_path, estimated_annual_volume, estimated_value_eur,
           assigned_to)
        OUTPUT INSERTED.id, INSERTED.opportunity_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, opportunity_code FROM @tmp;
    """
    params = [
        current_user["company_id"], str(data.customer_id), data.title, data.description,
        data.contact_name, data.contact_email, data.contact_phone, data.source,
        data.product_reference, data.attached_drawing_path,
        data.estimated_annual_volume, data.estimated_value_eur,
        str(data.assigned_to) if data.assigned_to else None,
    ]
    result = db.execute_query(sql, params)
    return {"id": result[0]["id"], "opportunity_code": result[0]["opportunity_code"], "message": "Oportunidad creada"}


@router.put("/opportunities/{opp_id}")
@handle_api_error
@catch_api_errors
def update_opportunity(
    opp_id: UUID,
    data: OpportunityUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # ✅ HARDENED: Whitelist field names against schema (defense-in-depth)
    _allowed_fields = {
        "title", "description", "contact_name", "contact_email", "contact_phone",
        "source", "product_reference", "estimated_annual_volume", "estimated_value_eur",
        "assigned_to", "status", "lost_reason"
    }
    fields = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        if field not in _allowed_fields:
            logger.warning("update_opportunity: rejected field %s (not in whitelist)", field)
            continue
        if field == "assigned_to" and value is not None:
            value = str(value)
        fields.append(f"{field} = ?")
        params.append(value)
    if not fields:
        raise HTTPException(400, "No hay campos para actualizar")
    fields.append("modified_at = SYSUTCDATETIME()")
    params.append(str(opp_id))
    sql = f"UPDATE commercial.opportunities SET {', '.join(fields)} WHERE id = ? AND is_active = 1"
    db.execute_query(sql, params)
    return {"message": "Oportunidad actualizada"}


@router.post("/opportunities/{opp_id}/status")
@handle_api_error
@catch_api_errors
def change_opportunity_status(
    opp_id: UUID,
    status: str = Query(...),
    lost_reason: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    valid = {'nueva', 'en_estudio', 'ofertada', 'negociacion', 'adjudicada', 'perdida'}
    if status not in valid:
        raise HTTPException(400, f"Estado invalido. Validos: {valid}")
    sql = """
        UPDATE commercial.opportunities
        SET status = ?, lost_reason = ?, modified_at = SYSUTCDATETIME()
        WHERE id = ? AND is_active = 1
    """
    db.execute_query(sql, [status, lost_reason, str(opp_id)])
    return {"message": f"Oportunidad cambiada a {status}"}


# ══════════════════════════════════════════════════════════════════════════
# QUOTATIONS V2
# ══════════════════════════════════════════════════════════════════════════

@router.get("/quotations-v2")
@handle_api_error
@catch_api_errors
def list_quotations_v2(
    page: int = Query(1, ge=1, description="Page number (1-indexed)"),
    page_size: int = Query(20, ge=1, le=100, description="Items per page (max 100)"),
    status: Optional[str] = None,
    customer_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(current_user, "q.")
    sql = """
        SELECT q.*, c.customer_name, c.customer_code
        FROM commercial.quotations q
          JOIN engineering.customers c ON c.id = q.customer_id
        WHERE q.is_active = 1
    """
    sql += f" AND {rls_sql}"
    params = list(rls_params)
    if status:
        sql += " AND q.status = ?"
        params.append(status)
    if customer_id:
        sql += " AND q.customer_id = ?"
        params.append(str(customer_id))
    sql += " ORDER BY q.created_at DESC"
    # SQL Server pagination: OFFSET x ROWS FETCH NEXT y ROWS ONLY
    offset = (page - 1) * page_size
    sql += f" OFFSET {offset} ROWS FETCH NEXT {page_size} ROWS ONLY"
    results = db.execute_query(sql, params)
    return {
        "page": page,
        "page_size": page_size,
        "items": results,
        "total_count": len(results)
    }


@router.get("/quotations-v2/{q_id}")
@handle_api_error
@catch_api_errors
def get_quotation_v2(
    q_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        SELECT q.*, c.customer_name, c.customer_code
        FROM commercial.quotations q
          JOIN engineering.customers c ON c.id = q.customer_id
        WHERE q.id = ? AND q.is_active = 1
    """
    rows = db.execute_query(sql, [str(q_id)])
    if not rows:
        raise HTTPException(404, "Oferta no encontrada")
    return rows[0]


@router.post("/quotations-v2")
@handle_api_error
@catch_api_errors
def create_quotation_v2(
    data: QuotationV2Create,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    valid_until = None
    if data.validity_days:
        valid_until = (datetime.utcnow() + timedelta(days=data.validity_days)).isoformat()
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, quotation_code NVARCHAR(50));
        INSERT INTO commercial.quotations
          (company_id, customer_id, opportunity_id, product_version_id, validity_days, valid_until,
           die_type, die_stations, die_price_eur, die_lead_weeks, die_ownership,
           material_spec, material_cost_per_kg, material_yield_pct,
           material_cost_per_piece, stamping_cost_per_piece, unit_price_eur, minimum_lot,
           payment_terms, delivery_weeks, warranty_text, notes, engineering_data,
           created_by)
        OUTPUT INSERTED.id, INSERTED.quotation_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, quotation_code FROM @tmp;
    """
    params = [
        current_user["company_id"], str(data.customer_id),
        str(data.opportunity_id) if data.opportunity_id else None,
        str(data.product_version_id) if data.product_version_id else None,
        data.validity_days, valid_until,
        data.die_type, data.die_stations, data.die_price_eur,
        data.die_lead_weeks, data.die_ownership,
        data.material_spec, data.material_cost_per_kg, data.material_yield_pct,
        data.material_cost_per_piece, data.stamping_cost_per_piece,
        data.unit_price_eur, data.minimum_lot,
        data.payment_terms, data.delivery_weeks, data.warranty_text,
        data.notes, data.engineering_data,
        current_user.get("staff_id"),
    ]
    result = db.execute_query(sql, params)
    return {"id": result[0]["id"], "quotation_code": result[0]["quotation_code"], "message": "Oferta creada"}


@router.put("/quotations-v2/{q_id}")
@handle_api_error
@catch_api_errors
def update_quotation_v2(
    q_id: UUID,
    data: QuotationV2Update,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # ✅ HARDENED: Whitelist field names against schema (defense-in-depth)
    _allowed_fields = {
        "validity_days", "product_version_id", "die_type", "die_stations", "die_price_eur",
        "die_lead_weeks", "die_ownership", "material_spec", "material_cost_per_kg",
        "material_yield_pct", "material_cost_per_piece", "stamping_cost_per_piece",
        "unit_price_eur", "minimum_lot", "payment_terms", "delivery_weeks",
        "warranty_text", "notes", "engineering_data"
    }
    fields = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        if field not in _allowed_fields:
            logger.warning("update_quotation_v2: rejected field %s (not in whitelist)", field)
            continue
        fields.append(f"{field} = ?")
        params.append(value)
    if not fields:
        raise HTTPException(400, "No hay campos para actualizar")
    params.append(str(q_id))
    sql = f"UPDATE commercial.quotations SET {', '.join(fields)} WHERE id = ? AND is_active = 1"
    db.execute_query(sql, params)
    return {"message": "Oferta actualizada"}


@router.post("/quotations-v2/{q_id}/send")
@handle_api_error
@catch_api_errors
def send_quotation_v2(
    q_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = "UPDATE commercial.quotations SET status = 'enviada', sent_at = SYSUTCDATETIME() WHERE id = ? AND status = 'borrador' AND is_active = 1"
    db.execute_query(sql, [str(q_id)])
    return {"message": "Oferta enviada"}


@router.post("/quotations-v2/{q_id}/accept")
@handle_api_error
@catch_api_errors
def accept_quotation_v2(
    q_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        UPDATE commercial.quotations
        SET status = 'aceptada', approved_by = ?, approved_at = SYSUTCDATETIME()
        WHERE id = ? AND status IN ('enviada','borrador') AND is_active = 1
    """
    db.execute_query(sql, [current_user.get("staff_id"), str(q_id)])
    return {"message": "Oferta aceptada"}


@router.post("/quotations-v2/{q_id}/reject")
@handle_api_error
@catch_api_errors
def reject_quotation_v2(
    q_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = "UPDATE commercial.quotations SET status = 'rechazada' WHERE id = ? AND is_active = 1"
    db.execute_query(sql, [str(q_id)])
    return {"message": "Oferta rechazada"}


@router.post("/quotations-v2/{q_id}/new-revision")
@handle_api_error
@catch_api_errors
def new_revision_quotation_v2(
    q_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crea nueva revision copiando la oferta actual."""
    sql = """
        SELECT id, quotation_number, revision, customer_id, customer_contact_name, customer_reference,
               product_id, part_description, part_drawing_ref, annual_volume, material_spec,
               quotation_type, status, dna_match_die_id, dna_match_score, dna_match_notes,
               estimated_hours_total, estimated_cost_eur, selling_price_eur, margin_pct,
               currency_code, quotation_date, validity_days, valid_until, expected_decision_date,
               won_lost_date, won_lost_reason, competitor_name, competitor_price_eur, sales_rep_id,
               notes, internal_notes, project_id, payment_terms, incoterm, tooling_ownership,
               annual_volume_min, annual_volume_max, piece_price_eur, die_price_eur,
               quotation_code, die_type, die_stations, die_ownership, die_lead_weeks,
               delivery_weeks, minimum_lot, material_cost_per_kg, material_cost_per_piece,
               material_yield_pct, stamping_cost_per_piece, unit_price_eur, total_die_eur,
               total_annual_eur, engineering_data, warranty_text, opportunity_id,
               sent_at, approved_by, approved_at, company_id, is_active,
               created_at, created_by, modified_at, modified_by
        FROM commercial.quotations WHERE id = ? AND is_active = 1
    """
    rows = db.execute_query(sql, [str(q_id)])
    if not rows:
        raise HTTPException(404, "Oferta no encontrada")
    orig = rows[0]
    insert_sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, quotation_code NVARCHAR(50), revision INT);
        INSERT INTO commercial.quotations
          (company_id, customer_id, opportunity_id, revision, validity_days,
           die_type, die_stations, die_price_eur, die_lead_weeks, die_ownership,
           material_spec, material_cost_per_kg, material_yield_pct,
           material_cost_per_piece, stamping_cost_per_piece, unit_price_eur, minimum_lot,
           payment_terms, delivery_weeks, warranty_text, notes, engineering_data,
           created_by)
        OUTPUT INSERTED.id, INSERTED.quotation_code, INSERTED.revision INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, quotation_code, revision FROM @tmp;
    """
    new_rev = (orig.get("revision") or 1) + 1
    params = [
        orig["company_id"], str(orig["customer_id"]),
        str(orig["opportunity_id"]) if orig.get("opportunity_id") else None,
        new_rev, orig.get("validity_days", 30),
        orig.get("die_type"), orig.get("die_stations"), orig.get("die_price_eur"),
        orig.get("die_lead_weeks"), orig.get("die_ownership"),
        orig.get("material_spec"), orig.get("material_cost_per_kg"), orig.get("material_yield_pct"),
        orig.get("material_cost_per_piece"), orig.get("stamping_cost_per_piece"),
        orig.get("unit_price_eur"), orig.get("minimum_lot"),
        orig.get("payment_terms"), orig.get("delivery_weeks"), orig.get("warranty_text"),
        orig.get("notes"), orig.get("engineering_data"),
        current_user.get("staff_id"),
    ]
    result = db.execute_query(insert_sql, params)
    return {"id": result[0]["id"], "quotation_code": result[0]["quotation_code"], "revision": result[0]["revision"], "message": "Nueva revision creada"}


# ══════════════════════════════════════════════════════════════════════════
# CLIENT ORDERS
# ══════════════════════════════════════════════════════════════════════════

@router.get("/client-orders")
@handle_api_error
@catch_api_errors
def list_client_orders(
    status: Optional[str] = None,
    customer_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(current_user, "co.")
    sql = """
        SELECT co.*, c.customer_name, c.customer_code,
               p.name AS product_name, p.internal_code AS product_code,
               mo.of_number
        FROM commercial.client_orders co
          JOIN engineering.customers c ON c.id = co.customer_id
          LEFT JOIN engineering.products p ON p.id = co.product_id
          LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = co.of_id
        WHERE co.is_active = 1
    """
    sql += f" AND {rls_sql}"
    params = list(rls_params)
    if status:
        sql += " AND co.status = ?"
        params.append(status)
    if customer_id:
        sql += " AND co.customer_id = ?"
        params.append(str(customer_id))
    sql += " ORDER BY co.created_at DESC"
    return db.execute_query(sql, params)


@router.get("/client-orders/{order_id}")
@handle_api_error
@catch_api_errors
def get_client_order(
    order_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        SELECT co.*, c.customer_name, c.customer_code,
               p.name AS product_name, p.internal_code AS product_code,
               mo.of_number, mo.status AS production_status
        FROM commercial.client_orders co
          JOIN engineering.customers c ON c.id = co.customer_id
          LEFT JOIN engineering.products p ON p.id = co.product_id
          LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = co.of_id
        WHERE co.id = ? AND co.is_active = 1
    """
    rows = db.execute_query(sql, [str(order_id)])
    if not rows:
        raise HTTPException(404, "Pedido no encontrado")
    return rows[0]


@router.post("/client-orders")
@handle_api_error
@catch_api_errors
def create_client_order(
    data: ClientOrderCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, order_code NVARCHAR(50));
        INSERT INTO commercial.client_orders
          (company_id, customer_id, quotation_id, product_id, die_id,
           quantity, unit_price_eur, delivery_date, payment_terms,
           customer_po_number, notes)
        OUTPUT INSERTED.id, INSERTED.order_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, order_code FROM @tmp;
    """
    params = [
        current_user["company_id"], str(data.customer_id),
        str(data.quotation_id) if data.quotation_id else None,
        str(data.product_id) if data.product_id else None,
        str(data.die_id) if data.die_id else None,
        data.quantity, data.unit_price_eur, data.delivery_date,
        data.payment_terms, data.customer_po_number, data.notes,
    ]
    result = db.execute_query(sql, params)
    return {"id": result[0]["id"], "order_code": result[0]["order_code"], "message": "Pedido creado"}


@router.post("/client-orders/from-quotation/{q_id}")
@handle_api_error
@catch_api_errors
def create_order_from_quotation(
    q_id: UUID,
    quantity: int = Query(..., gt=0),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crea pedido directamente desde una oferta aceptada."""
    q_sql = """SELECT id, quotation_number, revision, customer_id, customer_contact_name,
               customer_reference, product_id, part_description, quotation_type, status,
               selling_price_eur, margin_pct, currency_code, quotation_date, validity_days,
               piece_price_eur, die_price_eur, unit_price_eur, payment_terms, company_id, is_active,
               created_at, created_by, modified_at
        FROM commercial.quotations WHERE id = ? AND is_active = 1"""
    rows = db.execute_query(q_sql, [str(q_id)])
    if not rows:
        raise HTTPException(404, "Oferta no encontrada")
    q = rows[0]
    if q["status"] != "aceptada":
        raise HTTPException(400, "La oferta debe estar aceptada para crear pedido")
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, order_code NVARCHAR(50));
        INSERT INTO commercial.client_orders
          (company_id, customer_id, quotation_id, quantity, unit_price_eur, payment_terms)
        OUTPUT INSERTED.id, INSERTED.order_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?)
                SELECT id, order_code FROM @tmp;
    """
    params = [
        q["company_id"], str(q["customer_id"]), str(q_id),
        quantity, q.get("unit_price_eur") or 0, q.get("payment_terms"),
    ]
    result = db.execute_query(sql, params)
    # Mark quotation status
    db.execute_query(
        "UPDATE commercial.quotations SET status = 'aceptada' WHERE id = ?",
        [str(q_id)]
    )
    return {"id": result[0]["id"], "order_code": result[0]["order_code"], "message": "Pedido creado desde oferta"}


@router.put("/client-orders/{order_id}")
@handle_api_error
@catch_api_errors
def update_client_order(
    order_id: UUID,
    data: ClientOrderUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # ✅ HARDENED: Whitelist field names against schema (defense-in-depth)
    _allowed_fields = {
        "status", "delivery_date", "payment_terms", "of_id", "customer_po_number", "notes"
    }
    fields = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        if field not in _allowed_fields:
            logger.warning("update_client_order: rejected field %s (not in whitelist)", field)
            continue
        if field == "of_id" and value is not None:
            value = str(value)
        fields.append(f"{field} = ?")
        params.append(value)
    if not fields:
        raise HTTPException(400, "No hay campos para actualizar")
    fields.append("modified_at = SYSUTCDATETIME()")
    params.append(str(order_id))
    sql = f"UPDATE commercial.client_orders SET {', '.join(fields)} WHERE id = ? AND is_active = 1"
    db.execute_query(sql, params)
    return {"message": "Pedido actualizado"}


@router.post("/client-orders/{order_id}/link-of")
@handle_api_error
@catch_api_errors
def link_order_to_of(
    order_id: UUID,
    of_id: UUID = Query(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vincula un pedido a una OF de fabricacion."""
    sql = """
        UPDATE commercial.client_orders
        SET of_id = ?, status = 'en_produccion', modified_at = SYSUTCDATETIME()
        WHERE id = ? AND is_active = 1
    """
    db.execute_query(sql, [str(of_id), str(order_id)])
    return {"message": "Pedido vinculado a OF"}


# ══════════════════════════════════════════════════════════════════════════
# DELIVERY NOTES
# ══════════════════════════════════════════════════════════════════════════

@router.get("/delivery-notes")
@handle_api_error
@catch_api_errors
def list_delivery_notes(
    order_id: Optional[UUID] = None,
    customer_id: Optional[UUID] = None,
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(current_user, "dn.")
    sql = """
        SELECT dn.*, c.customer_name, c.customer_code,
               co.order_code, mo.of_number
        FROM commercial.delivery_notes dn
          JOIN engineering.customers c ON c.id = dn.customer_id
          LEFT JOIN commercial.client_orders co ON co.id = dn.order_id
          LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = dn.of_id
        WHERE dn.is_active = 1
    """
    sql += f" AND {rls_sql}"
    params = list(rls_params)
    if order_id:
        sql += " AND dn.order_id = ?"
        params.append(str(order_id))
    if customer_id:
        sql += " AND dn.customer_id = ?"
        params.append(str(customer_id))
    if status:
        sql += " AND dn.status = ?"
        params.append(status)
    sql += " ORDER BY dn.created_at DESC"
    return db.execute_query(sql, params)


@router.get("/delivery-notes/{dn_id}")
@handle_api_error
@catch_api_errors
def get_delivery_note(
    dn_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        SELECT dn.*, c.customer_name, c.customer_code,
               co.order_code, mo.of_number
        FROM commercial.delivery_notes dn
          JOIN engineering.customers c ON c.id = dn.customer_id
          LEFT JOIN commercial.client_orders co ON co.id = dn.order_id
          LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = dn.of_id
        WHERE dn.id = ? AND dn.is_active = 1
    """
    rows = db.execute_query(sql, [str(dn_id)])
    if not rows:
        raise HTTPException(404, "Albaran no encontrado")
    return rows[0]


@router.post("/delivery-notes")
@handle_api_error
@catch_api_errors
def create_delivery_note(
    data: DeliveryNoteCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, delivery_code NVARCHAR(50));
        INSERT INTO commercial.delivery_notes
          (company_id, order_id, customer_id, of_id, lot_code,
           quantity_delivered, total_boxes, total_weight_kg, packaging_spec)
        OUTPUT INSERTED.id, INSERTED.delivery_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, delivery_code FROM @tmp;
    """
    params = [
        current_user["company_id"], str(data.order_id), str(data.customer_id),
        str(data.of_id) if data.of_id else None, data.lot_code,
        data.quantity_delivered, data.total_boxes, data.total_weight_kg,
        data.packaging_spec,
    ]
    result = db.execute_query(sql, params)
    # Update order status to parcial
    db.execute_query(
        "UPDATE commercial.client_orders SET status = 'parcial', modified_at = SYSUTCDATETIME() WHERE id = ? AND status IN ('confirmado','en_produccion') AND is_active = 1",
        [str(data.order_id)]
    )
    return {"id": result[0]["id"], "delivery_code": result[0]["delivery_code"], "message": "Albaran creado"}


@router.post("/delivery-notes/{dn_id}/ship")
@handle_api_error
@catch_api_errors
def ship_delivery_note(
    dn_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = "UPDATE commercial.delivery_notes SET status = 'enviado', shipped_at = SYSUTCDATETIME() WHERE id = ? AND status = 'preparado' AND is_active = 1"
    db.execute_query(sql, [str(dn_id)])
    return {"message": "Albaran enviado"}


@router.post("/delivery-notes/{dn_id}/deliver")
@handle_api_error
@catch_api_errors
def deliver_delivery_note(
    dn_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = "UPDATE commercial.delivery_notes SET status = 'entregado', delivered_at = SYSUTCDATETIME() WHERE id = ? AND status = 'enviado' AND is_active = 1"
    db.execute_query(sql, [str(dn_id)])
    return {"message": "Albaran entregado"}


@router.post("/delivery-notes/{dn_id}/sign")
@handle_api_error
@catch_api_errors
def sign_delivery_note(
    dn_id: UUID,
    signed_by: str = Query(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = "UPDATE commercial.delivery_notes SET status = 'firmado', signed_by = ? WHERE id = ? AND status = 'entregado' AND is_active = 1"
    db.execute_query(sql, [signed_by, str(dn_id)])
    return {"message": "Albaran firmado"}


# ══════════════════════════════════════════════════════════════════════════
# INVOICES
# ══════════════════════════════════════════════════════════════════════════

@router.get("/invoices-v2")
@handle_api_error
@catch_api_errors
def list_invoices_v2(
    order_id: Optional[UUID] = None,
    customer_id: Optional[UUID] = None,
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(current_user, "inv.")
    sql = """
        SELECT inv.*, c.customer_name, c.customer_code,
               co.order_code, dn.delivery_code
        FROM commercial.invoices inv
          JOIN engineering.customers c ON c.id = inv.customer_id
          LEFT JOIN commercial.client_orders co ON co.id = inv.order_id
          LEFT JOIN commercial.delivery_notes dn ON dn.id = inv.delivery_note_id
        WHERE inv.is_active = 1
    """
    sql += f" AND {rls_sql}"
    params = list(rls_params)
    if order_id:
        sql += " AND inv.order_id = ?"
        params.append(str(order_id))
    if customer_id:
        sql += " AND inv.customer_id = ?"
        params.append(str(customer_id))
    if status:
        sql += " AND inv.status = ?"
        params.append(status)
    sql += " ORDER BY inv.created_at DESC"
    return db.execute_query(sql, params)


@router.get("/invoices-v2/{inv_id}")
@handle_api_error
@catch_api_errors
def get_invoice_v2(
    inv_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        SELECT inv.*, c.customer_name, c.customer_code,
               co.order_code, dn.delivery_code
        FROM commercial.invoices inv
          JOIN engineering.customers c ON c.id = inv.customer_id
          LEFT JOIN commercial.client_orders co ON co.id = inv.order_id
          LEFT JOIN commercial.delivery_notes dn ON dn.id = inv.delivery_note_id
        WHERE inv.id = ? AND inv.is_active = 1
    """
    rows = db.execute_query(sql, [str(inv_id)])
    if not rows:
        raise HTTPException(404, "Factura no encontrada")
    return rows[0]


@router.post("/invoices-v2")
@handle_api_error
@catch_api_errors
def create_invoice_v2(
    data: InvoiceCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, invoice_code NVARCHAR(50));
        INSERT INTO commercial.invoices
          (company_id, order_id, customer_id, delivery_note_id,
           invoice_type, quantity, unit_price_eur, tax_rate,
           payment_terms, payment_due_date, notes)
        OUTPUT INSERTED.id, INSERTED.invoice_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, invoice_code FROM @tmp;
    """
    params = [
        current_user["company_id"], str(data.order_id), str(data.customer_id),
        str(data.delivery_note_id) if data.delivery_note_id else None,
        data.invoice_type, data.quantity, data.unit_price_eur, data.tax_rate,
        data.payment_terms, data.payment_due_date, data.notes,
    ]
    result = db.execute_query(sql, params)
    return {"id": result[0]["id"], "invoice_code": result[0]["invoice_code"], "message": "Factura creada"}


@router.post("/invoices-v2/{inv_id}/send")
@handle_api_error
@catch_api_errors
def send_invoice_v2(
    inv_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = "UPDATE commercial.invoices SET status = 'enviada' WHERE id = ? AND status = 'borrador' AND is_active = 1"
    db.execute_query(sql, [str(inv_id)])
    return {"message": "Factura enviada"}


@router.post("/invoices-v2/{inv_id}/mark-paid")
@handle_api_error
@catch_api_errors
def mark_invoice_paid(
    inv_id: UUID,
    paid_amount_eur: float = Query(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        UPDATE commercial.invoices
        SET status = 'cobrada', paid_at = SYSUTCDATETIME(), paid_amount_eur = ?
        WHERE id = ? AND status = 'enviada' AND is_active = 1
    """
    db.execute_query(sql, [paid_amount_eur, str(inv_id)])
    # Update order to facturado if all invoices paid
    db.execute_query("""
        UPDATE commercial.client_orders SET status = 'facturado', modified_at = SYSUTCDATETIME()
        WHERE id = (SELECT order_id FROM commercial.invoices WHERE id = ?)
          AND NOT EXISTS (
            SELECT 1 FROM commercial.invoices
            WHERE order_id = (SELECT order_id FROM commercial.invoices WHERE id = ?)
              AND status != 'cobrada' AND is_active = 1 AND id != ?
          )
          AND is_active = 1
    """, [str(inv_id), str(inv_id), str(inv_id)])
    return {"message": "Factura marcada como cobrada"}


# ══════════════════════════════════════════════════════════════════════════
# CLIENT CLAIMS
# ══════════════════════════════════════════════════════════════════════════

@router.get("/claims")
@handle_api_error
@catch_api_errors
def list_claims(
    customer_id: Optional[UUID] = None,
    status: Optional[str] = None,
    severity: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(current_user, "cc.")
    sql = """
        SELECT cc.*, c.customer_name, c.customer_code,
               co.order_code, dn.delivery_code
        FROM commercial.client_claims cc
          JOIN engineering.customers c ON c.id = cc.customer_id
          LEFT JOIN commercial.client_orders co ON co.id = cc.order_id
          LEFT JOIN commercial.delivery_notes dn ON dn.id = cc.delivery_note_id
        WHERE cc.is_active = 1
    """
    sql += f" AND {rls_sql}"
    params = list(rls_params)
    if customer_id:
        sql += " AND cc.customer_id = ?"
        params.append(str(customer_id))
    if status:
        sql += " AND cc.status = ?"
        params.append(status)
    if severity:
        sql += " AND cc.severity = ?"
        params.append(severity)
    sql += " ORDER BY cc.created_at DESC"
    return db.execute_query(sql, params)


@router.get("/claims/{claim_id}")
@handle_api_error
@catch_api_errors
def get_claim(
    claim_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        SELECT * FROM commercial.v_claim_traceability WHERE claim_id = ?
    """
    rows = db.execute_query(sql, [str(claim_id)])
    if not rows:
        raise HTTPException(404, "Reclamacion no encontrada")
    return rows[0]


@router.post("/claims")
@handle_api_error
@catch_api_errors
def create_claim(
    data: ClaimCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, claim_code NVARCHAR(50));
        INSERT INTO commercial.client_claims
          (company_id, customer_id, order_id, delivery_note_id, of_id,
           title, description, defect_type, severity, quantity_affected)
        OUTPUT INSERTED.id, INSERTED.claim_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, claim_code FROM @tmp;
    """
    params = [
        current_user["company_id"], str(data.customer_id),
        str(data.order_id) if data.order_id else None,
        str(data.delivery_note_id) if data.delivery_note_id else None,
        str(data.of_id) if data.of_id else None,
        data.title, data.description, data.defect_type,
        data.severity, data.quantity_affected,
    ]
    result = db.execute_query(sql, params)
    return {"id": result[0]["id"], "claim_code": result[0]["claim_code"], "message": "Reclamacion creada"}


@router.put("/claims/{claim_id}")
@handle_api_error
@catch_api_errors
def update_claim(
    claim_id: UUID,
    data: ClaimUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # ✅ HARDENED: Whitelist field names against schema (defense-in-depth)
    _allowed_fields = {
        "status", "defect_type", "severity", "quantity_affected", "nc_id", "eight_d_id",
        "response_text", "cost_credit_eur", "cost_sorting_eur", "root_cause", "corrective_action"
    }
    fields = []
    params = []
    for field, value in data.dict(exclude_unset=True).items():
        if field not in _allowed_fields:
            logger.warning("update_claim: rejected field %s (not in whitelist)", field)
            continue
        if field in ("nc_id", "eight_d_id") and value is not None:
            value = str(value)
        fields.append(f"{field} = ?")
        params.append(value)
    if not fields:
        raise HTTPException(400, "No hay campos para actualizar")
    params.append(str(claim_id))
    sql = f"UPDATE commercial.client_claims SET {', '.join(fields)} WHERE id = ? AND is_active = 1"
    db.execute_query(sql, params)
    return {"message": "Reclamacion actualizada"}


@router.post("/claims/{claim_id}/link-nc")
@handle_api_error
@catch_api_errors
def link_claim_to_nc(
    claim_id: UUID,
    nc_id: UUID = Query(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = "UPDATE commercial.client_claims SET nc_id = ?, status = 'investigacion' WHERE id = ? AND is_active = 1"
    db.execute_query(sql, [str(nc_id), str(claim_id)])
    return {"message": "Reclamacion vinculada a NC"}


@router.post("/claims/{claim_id}/respond")
@handle_api_error
@catch_api_errors
def respond_claim(
    claim_id: UUID,
    response_text: str = Query(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        UPDATE commercial.client_claims
        SET response_text = ?, response_date = SYSUTCDATETIME(),
            response_by = ?, status = 'respuesta'
        WHERE id = ? AND is_active = 1
    """
    db.execute_query(sql, [response_text, current_user.get("staff_id"), str(claim_id)])
    return {"message": "Respuesta registrada"}


@router.post("/claims/{claim_id}/close")
@handle_api_error
@catch_api_errors
def close_claim(
    claim_id: UUID,
    root_cause: Optional[str] = None,
    corrective_action: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """
        UPDATE commercial.client_claims
        SET status = 'cerrada', root_cause = COALESCE(?, root_cause),
            corrective_action = COALESCE(?, corrective_action)
        WHERE id = ? AND is_active = 1
    """
    db.execute_query(sql, [root_cause, corrective_action, str(claim_id)])
    return {"message": "Reclamacion cerrada"}


# ══════════════════════════════════════════════════════════════════════════
# PROFITABILITY
# ══════════════════════════════════════════════════════════════════════════

@router.get("/profitability/order/{order_id}")
@handle_api_error
@catch_api_errors
def get_profitability_by_order(
    order_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    sql = """SELECT id, order_id, of_id, revenue_eur, cost_material_eur, cost_stamping_eur,
               cost_labor_eur, cost_tooling_eur, cost_subcontract_eur, cost_quality_eur,
               cost_total_eur, margin_eur, margin_pct, calculated_at, created_at
        FROM commercial.profitability_analysis WHERE order_id = ?"""
    rows = db.execute_query(sql, [str(order_id)])
    if not rows:
        return {"message": "Sin analisis de rentabilidad para este pedido", "data": None}
    return rows[0]


@router.post("/profitability/order/{order_id}")
@handle_api_error
@catch_api_errors
def upsert_profitability(
    order_id: UUID,
    data: ProfitabilityUpdate,
    of_id: Optional[UUID] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crea o actualiza el analisis de rentabilidad de un pedido."""
    existing = db.execute_query(
        "SELECT id FROM commercial.profitability_analysis WHERE order_id = ?",
        [str(order_id)]
    )
    if existing:
        sql = """
            UPDATE commercial.profitability_analysis
            SET revenue_eur = ?, cost_material_eur = ?, cost_stamping_eur = ?,
                cost_labor_eur = ?, cost_tooling_eur = ?, cost_subcontract_eur = ?,
                cost_quality_eur = ?, calculated_at = SYSUTCDATETIME()
            WHERE order_id = ?
        """
        params = [
            data.revenue_eur, data.cost_material_eur, data.cost_stamping_eur,
            data.cost_labor_eur, data.cost_tooling_eur, data.cost_subcontract_eur,
            data.cost_quality_eur, str(order_id),
        ]
    else:
        sql = """
            INSERT INTO commercial.profitability_analysis
              (order_id, of_id, revenue_eur, cost_material_eur, cost_stamping_eur,
               cost_labor_eur, cost_tooling_eur, cost_subcontract_eur, cost_quality_eur)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        """
        params = [
            str(order_id), str(of_id) if of_id else None,
            data.revenue_eur, data.cost_material_eur, data.cost_stamping_eur,
            data.cost_labor_eur, data.cost_tooling_eur, data.cost_subcontract_eur,
            data.cost_quality_eur,
        ]
    db.execute_query(sql, params)
    return {"message": "Rentabilidad actualizada"}


@router.get("/profitability/by-customer")
@handle_api_error
@catch_api_errors
def profitability_by_customer(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(current_user)
    sql = "SELECT * FROM commercial.v_profitability_by_customer WHERE " + rls_sql
    params = list(rls_params)
    sql += " ORDER BY total_margin_eur DESC"
    return db.execute_query(sql, params)


@router.get("/profitability/by-product")
@handle_api_error
@catch_api_errors
def profitability_by_product(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    rls_sql, rls_params = rls_company_filter(current_user)
    sql = "SELECT * FROM commercial.v_profitability_by_product WHERE " + rls_sql
    params = list(rls_params)
    sql += " ORDER BY total_margin_eur DESC"
    return db.execute_query(sql, params)


@router.get("/profitability/dashboard")
@handle_api_error
@catch_api_errors
def profitability_dashboard(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Dashboard de rentabilidad global."""
    rls_sql, rls_params = rls_company_filter(current_user)
    where = "WHERE " + rls_sql
    params = list(rls_params)
    customers = db.execute_query(
        "SELECT TOP 10 * FROM commercial.v_profitability_by_customer " + where + " ORDER BY total_revenue_eur DESC",
        params
    )
    products = db.execute_query(
        "SELECT TOP 10 * FROM commercial.v_profitability_by_product " + where + " ORDER BY total_revenue_eur DESC",
        params
    )
    # Global summary (profitability_analysis no tiene company_id directo)
    summary_sql = """
        SELECT
          COUNT(*) AS total_analyses,
          SUM(revenue_eur) AS total_revenue,
          SUM(cost_total_eur) AS total_cost,
          SUM(margin_eur) AS total_margin,
          AVG(margin_pct) AS avg_margin_pct
        FROM commercial.profitability_analysis
    """
    summary = db.execute_query(summary_sql)
    return {
        "summary": summary[0] if summary else {},
        "top_customers": customers,
        "top_products": products,
    }


# ══════════════════════════════════════════════════════════════════════════
# PIPELINE DASHBOARD (sales funnel)
# ══════════════════════════════════════════════════════════════════════════

@router.get("/sales-pipeline")
@handle_api_error
@catch_api_errors
def get_sales_pipeline(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Funnel de ventas con estadisticas por etapa."""
    rls_sql, rls_params = rls_company_filter(current_user)
    rls_sql_o, rls_params_o = rls_company_filter(current_user, "o.")
    # Funnel by status
    funnel_sql = f"""
        SELECT status,
               COUNT(*) AS count_opp,
               SUM(estimated_value_eur) AS total_value_eur,
               AVG(estimated_value_eur) AS avg_value_eur
        FROM commercial.opportunities
        WHERE is_active = 1 AND {rls_sql}
        GROUP BY status
        ORDER BY
          CASE status
            WHEN 'nueva' THEN 1 WHEN 'en_estudio' THEN 2
            WHEN 'ofertada' THEN 3 WHEN 'negociacion' THEN 4
            WHEN 'adjudicada' THEN 5 WHEN 'perdida' THEN 6
          END
    """
    funnel = db.execute_query(funnel_sql, list(rls_params))
    # Recent opportunities
    recent_sql = f"""
        SELECT TOP 10 o.*, c.customer_name
        FROM commercial.opportunities o
          JOIN engineering.customers c ON c.id = o.customer_id
        WHERE o.is_active = 1 AND {rls_sql_o}
        ORDER BY o.created_at DESC
    """
    recent = db.execute_query(recent_sql, list(rls_params_o))
    return {"funnel": funnel, "recent": recent}


@router.get("/order-tracking")
@handle_api_error
@catch_api_errors
def get_order_tracking(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vista de seguimiento de pedidos."""
    rls_sql, rls_params = rls_company_filter(current_user)
    sql = "SELECT * FROM commercial.v_order_tracking WHERE " + rls_sql
    params = list(rls_params)
    sql += " ORDER BY created_at DESC"
    return db.execute_query(sql, params)


# ══════════════════════════════════════════════════════════════════════════
# INTEGRATION: Create OF from confirmed order (Migration 110)
# ══════════════════════════════════════════════════════════════════════════

@router.post("/client-orders/{order_id}/create-of")
@handle_api_error
@catch_api_errors
def create_of_from_order(
    order_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Create manufacturing order (OF) from a confirmed client order.
    Calls commercial.sp_create_of_from_order and returns the new OF details."""
    try:
        result = db.execute_query(
            "EXEC commercial.sp_create_of_from_order @order_id=?, @created_by=?",
            (str(order_id), str(current_user.get('user_id', current_user.get('id', ''))))
        )
        if not result:
            raise HTTPException(500, "No se pudo crear la OF")
        return {
            "of_id": str(result[0].get("of_id", "")),
            "of_number": result[0].get("of_number", ""),
            "order_code": result[0].get("order_code", ""),
            "message": "OF creada correctamente",
        }
    except HTTPException:
        # Re-raise HTTP exceptions without modification
        raise
    except (KeyError, TypeError, IndexError) as e:
        logger.debug("Data structure error en create_of_from_order: %s", str(e))
        raise HTTPException(500, "El pedido no contiene datos necesarios para crear OF")
    except ValueError as e:
        error_msg = str(e).lower()
        if "confirmado" in error_msg:
            raise HTTPException(400, "El pedido debe estar en estado 'confirmado'")
        if "already has" in error_msg:
            raise HTTPException(400, "El pedido ya tiene una OF asignada")
        if "not found" in error_msg:
            raise HTTPException(404, "Pedido no encontrado")
        logger.debug("ValueError en create_of_from_order: %s", str(e))
        raise HTTPException(400, "Datos inválidos en el pedido")
    except Exception as e:
        logger.exception("Error inesperado en create_of_from_order")
        raise HTTPException(500, "Error interno del servidor")


@router.get("/traceability/{order_id}")
@handle_api_error
@catch_api_errors
def get_order_traceability(
    order_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Full traceability for an order: pedido -> OF -> runs -> measurements -> NCs -> albaran -> factura."""
    rows = db.execute_query(
        "SELECT * FROM quality.v_full_traceability WHERE order_id = ?",
        (str(order_id),)
    )
    return rows or []


@router.get("/profitability-auto")
@handle_api_error
@catch_api_errors
def get_profitability_auto(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Auto-calculated order profitability from real production data."""
    rls_sql, rls_params = rls_company_filter(current_user)
    rows = db.execute_query(
        "SELECT * FROM commercial.v_order_profitability_auto WHERE " + rls_sql + " ORDER BY order_date DESC",
        list(rls_params)
    )
    return rows or []


# ══════════════════════════════════════════════════════════════════════════
# MIGRATED FROM commercial.py (v1) — Endpoints served under /api/commercial
# via commercial_legacy.py. Duplicated here for eventual full v2 migration.
# ══════════════════════════════════════════════════════════════════════════

# ── Constantes de validacion (v1) ────────────────────────────────────────

_VALID_QUOTATION_TYPES = {
    "troquel_nuevo", "modificacion", "reparacion",
    "recambios", "produccion_piezas", "otro",
}
_VALID_QUOTATION_STATUSES = {
    "borrador", "enviada", "en_negociacion",
    "ganada", "perdida", "cancelada", "expirada",
}
_VALID_ORDER_STATUSES = {
    "confirmado", "en_diseno", "en_fabricacion", "en_pruebas",
    "entregado", "facturado", "cerrado", "cancelado",
}
_VALID_LINE_CONCEPTS = {
    "diseno", "mecanizado", "electroerosion", "rectificado",
    "tratamiento_termico", "tratamiento_superficie", "montaje",
    "ajuste", "material_troquel", "material_pieza",
    "componentes_normalizados", "subcontratacion", "transporte",
    "margen", "otro",
}
_VALID_CONTACT_TYPES = {
    "general", "comercial", "tecnico", "calidad",
    "logistica", "facturacion", "emergencia",
}
_VALID_ACTIVITY_TYPES = {
    "llamada", "email", "reunion", "visita",
    "envio_oferta", "negociacion", "seguimiento",
    "reclamacion", "feedback", "otro",
}
_VALID_ENTITY_TYPES = {"quotation", "order", "customer"}
_VALID_COMPLEXITIES = {"baja", "media", "alta", "muy_alta"}
_VALID_CE_STATUSES = {"draft", "approved", "closed"}


# ── Schemas (v1 centralizados en app.schemas.commercial) ─────────────────


# ── Helpers (v1) ─────────────────────────────────────────────────────────

@catch_api_errors
def _get_quotation_or_404(db: Database, quotation_id: UUID) -> dict:
    result = db.execute_query(
        "SELECT id, company_id, status FROM commercial.quotations WHERE id = ? AND is_active = 1",
        [str(quotation_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Oferta no encontrada")
    return result[0]


@catch_api_errors
def _get_order_or_404(db: Database, order_id: UUID) -> dict:
    result = db.execute_query(
        "SELECT id, company_id, status FROM commercial.orders WHERE id = ? AND is_active = 1",
        [str(order_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Pedido no encontrado")
    return result[0]


# ══════════════════════════════════════════════════════════════════════════
# OFERTAS v1 (Quotations) — migrado desde commercial.py
# ══════════════════════════════════════════════════════════════════════════

@router.get("/v1/quotations")
@handle_api_error
@catch_api_errors
def list_quotations_v1(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    customer_id: Optional[UUID] = None,
    quotation_type: Optional[str] = None,
    sales_rep_id: Optional[UUID] = None,
    q: Optional[str] = Query(None, description="Busqueda por texto"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar ofertas comerciales con filtros (RLS por company_id)."""
    conditions = ["q.is_active = 1"]
    params = []

    rls_sql, rls_params = rls_company_filter(current_user, "q.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        if status not in _VALID_QUOTATION_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no valido: {status}")
        conditions.append("q.status = ?")
        params.append(status)
    if customer_id:
        conditions.append("q.customer_id = ?")
        params.append(str(customer_id))
    if quotation_type:
        if quotation_type not in _VALID_QUOTATION_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo no valido: {quotation_type}")
        conditions.append("q.quotation_type = ?")
        params.append(quotation_type)
    if sales_rep_id:
        conditions.append("q.sales_rep_id = ?")
        params.append(str(sales_rep_id))
    if q:
        like = f"%{q}%"
        conditions.append("(q.quotation_number LIKE ? OR q.part_description LIKE ? OR c.customer_name LIKE ?)")
        params.extend([like, like, like])

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    # FIX 2.1: N+1 Query Optimization - use GROUP BY aggregation instead of subqueries
    sql = f"""
        SELECT q.id, q.quotation_number, q.revision, q.status, q.quotation_type,
               q.part_description, q.material_spec, q.annual_volume,
               q.estimated_cost_eur, q.selling_price_eur, q.margin_pct,
               q.quotation_date, q.valid_until, q.dna_match_score,
               q.created_at,
               c.customer_name, c.customer_code,
               CONCAT(s.first_name, ' ', s.last_name) AS comercial,
               comp.name AS empresa,
               ISNULL(ql_count.num_lineas, 0) AS num_lineas
        FROM commercial.quotations q
        JOIN engineering.customers c ON c.id = q.customer_id
        JOIN box00_adn.companies comp ON comp.id = q.company_id
        LEFT JOIN box00_adn.staff s ON s.id = q.sales_rep_id
        LEFT JOIN (
            SELECT quotation_id, COUNT(*) AS num_lineas
            FROM commercial.quotation_lines
            WHERE is_active = 1
            GROUP BY quotation_id
        ) ql_count ON ql_count.quotation_id = q.id
        WHERE {where}
        ORDER BY q.quotation_date DESC, q.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.get("/v1/quotations/{quotation_id}")
@handle_api_error
@catch_api_errors
def get_quotation_v1(
    quotation_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de oferta con lineas y DNA match."""
    rls_sql, rls_params = rls_company_filter(current_user, "q.")
    # FIX 2.3: Enumerate columns explicitly (not SELECT *)
    sql = f"""
        SELECT q.id, q.quotation_number, q.revision, q.customer_id, q.company_id,
               q.opportunity_id, q.status, q.quotation_type, q.part_description,
               q.material_spec, q.annual_volume, q.estimated_cost_eur,
               q.selling_price_eur, q.margin_pct, q.quotation_date, q.valid_until,
               q.dna_match_die_id, q.dna_match_score, q.customer_contact_name,
               q.customer_reference, q.product_id, q.part_drawing_ref,
               q.estimated_hours_total, q.payment_terms, q.delivery_weeks,
               q.notes, q.internal_notes, q.sales_rep_id,
               q.is_active, q.created_at, q.created_by, q.modified_at, q.modified_by,
               c.customer_name, c.customer_code, c.country AS customer_country,
               CONCAT(s.first_name, ' ', s.last_name) AS comercial,
               CONCAT(cr.first_name, ' ', cr.last_name) AS creado_por,
               comp.name AS empresa,
               p.name AS product_name, p.internal_code AS product_code,
               d.die_number AS dna_match_die_number,
               ISNULL(ql_agg.num_lineas, 0) AS num_lineas,
               ISNULL(ql_agg.coste_lineas, 0) AS coste_lineas
        FROM commercial.quotations q
        JOIN engineering.customers c ON c.id = q.customer_id
        JOIN box00_adn.companies comp ON comp.id = q.company_id
        LEFT JOIN box00_adn.staff s ON s.id = q.sales_rep_id
        LEFT JOIN box00_adn.staff cr ON cr.id = q.created_by
        LEFT JOIN engineering.products p ON p.id = q.product_id
        LEFT JOIN engineering.dies d ON d.id = q.dna_match_die_id
        LEFT JOIN (
            SELECT quotation_id,
                   COUNT(*) AS num_lineas,
                   ISNULL(SUM(total_cost_eur), 0) AS coste_lineas
            FROM commercial.quotation_lines
            WHERE is_active = 1
            GROUP BY quotation_id
        ) ql_agg ON ql_agg.quotation_id = q.id
        WHERE q.id = ? AND q.is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [str(quotation_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Oferta no encontrada")
    return result[0]


@router.post("/v1/quotations", status_code=201)
@handle_api_error
@catch_api_errors
def create_quotation_v1(
    data: QuotationV1Create,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Crear nueva oferta. Genera numero automatico QT-YYYY-NNNNN."""
    if data.quotation_type not in _VALID_QUOTATION_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo no valido: {data.quotation_type}")

    year = date.today().year
    seq_val = db.execute_scalar("SELECT NEXT VALUE FOR commercial.seq_quotation_number")
    quotation_number = f"QT-{year}-{seq_val:05d}"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, quotation_number NVARCHAR(50));
        INSERT INTO commercial.quotations
            (company_id, quotation_number, customer_id, part_description,
             quotation_type, material_spec, annual_volume,
             customer_contact_name, customer_reference,
             product_id, part_drawing_ref, sales_rep_id,
             validity_days, notes, created_by)
        OUTPUT INSERTED.id, INSERTED.quotation_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, quotation_number FROM @tmp;
    """
    params = [
        current_user["company_id"], quotation_number, str(data.customer_id),
        data.part_description, data.quotation_type,
        data.material_spec, data.annual_volume,
        data.customer_contact_name, data.customer_reference,
        str(data.product_id) if data.product_id else None,
        data.part_drawing_ref,
        str(data.sales_rep_id) if data.sales_rep_id else current_user["staff_id"],
        data.validity_days, data.notes,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info("Oferta creada: %s por %s", quotation_number, current_user["staff_id"])
    return {"id": result[0]["id"], "quotation_number": result[0]["quotation_number"]}


@router.put("/v1/quotations/{quotation_id}")
@handle_api_error
@catch_api_errors
def update_quotation_v1(
    quotation_id: UUID,
    data: QuotationV1Update,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Actualizar oferta."""
    _get_quotation_or_404(db, quotation_id)

    updates = []
    params = []

    _simple_fields = {
        "part_description", "material_spec", "annual_volume",
        "customer_contact_name", "customer_reference",
        "part_drawing_ref", "validity_days",
        "estimated_hours_total", "estimated_cost_eur",
        "selling_price_eur", "margin_pct",
        "notes", "internal_notes",
    }

    for field, value in data.model_dump(exclude_unset=True).items():
        if field == "quotation_type":
            if value not in _VALID_QUOTATION_TYPES:
                raise HTTPException(status_code=400, detail=f"Tipo no valido: {value}")
            updates.append("quotation_type = ?")
            params.append(value)
        elif field == "product_id":
            updates.append("product_id = ?")
            params.append(str(value) if value else None)
        elif field == "sales_rep_id":
            updates.append("sales_rep_id = ?")
            params.append(str(value) if value else None)
        elif field in _simple_fields:
            updates.append(f"{field} = ?")
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(quotation_id))

    sql = f"UPDATE commercial.quotations SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Oferta %s actualizada por %s", quotation_id, current_user["staff_id"])
    return {"message": "Oferta actualizada"}


@router.post("/v1/quotations/{quotation_id}/send")
@handle_api_error
@catch_api_errors
def send_quotation_v1(
    quotation_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Marcar oferta como enviada."""
    quot = _get_quotation_or_404(db, quotation_id)
    if quot["status"] not in ("borrador",):
        raise HTTPException(status_code=400, detail=f"Solo se puede enviar desde estado 'borrador', actual: '{quot['status']}'")

    sql = """
        UPDATE commercial.quotations
        SET status = 'enviada', modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(quotation_id)])
    logger.info("Oferta %s enviada por %s", quotation_id, current_user["staff_id"])
    return {"message": "Oferta marcada como enviada", "status": "enviada"}


@router.post("/v1/quotations/{quotation_id}/win")
@handle_api_error
@catch_api_errors
def win_quotation_v1(
    quotation_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Marcar oferta como ganada y crear pedido automaticamente."""
    quot = _get_quotation_or_404(db, quotation_id)
    if quot["status"] not in ("enviada", "en_negociacion"):
        raise HTTPException(status_code=400, detail=f"Solo se puede ganar desde 'enviada' o 'en_negociacion', actual: '{quot['status']}'")

    full = db.execute_query(
        """SELECT q.company_id, q.customer_id, q.selling_price_eur, q.product_id,
                  q.sales_rep_id, q.quotation_number
           FROM commercial.quotations q WHERE q.id = ? AND q.is_active = 1""",
        [str(quotation_id)]
    )
    if not full:
        raise HTTPException(status_code=404, detail="Oferta no encontrada")
    q_data = full[0]

    db.execute_non_query(
        """UPDATE commercial.quotations
           SET status = 'ganada', won_lost_date = CAST(SYSDATETIME() AS DATE),
               modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ? AND is_active = 1""",
        [current_user["staff_id"], str(quotation_id)]
    )

    year = date.today().year
    order_seq = db.execute_scalar("SELECT NEXT VALUE FOR commercial.seq_order_number")
    order_number = f"PO-{year}-{order_seq:05d}"

    order_value = q_data.get("selling_price_eur") or 0

    order_sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, order_number NVARCHAR(50));
        INSERT INTO commercial.orders
            (company_id, order_number, quotation_id, customer_id,
             product_id, order_value_eur, sales_rep_id, created_by)
        OUTPUT INSERTED.id, INSERTED.order_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, order_number FROM @tmp;
    """
    order_params = [
        q_data["company_id"], order_number, str(quotation_id),
        str(q_data["customer_id"]),
        str(q_data["product_id"]) if q_data.get("product_id") else None,
        order_value,
        str(q_data["sales_rep_id"]) if q_data.get("sales_rep_id") else None,
        current_user["staff_id"],
    ]
    order_result = db.execute_query(order_sql, order_params)
    logger.info(
        "Oferta %s ganada, pedido %s creado por %s",
        q_data["quotation_number"], order_number, current_user["staff_id"],
    )
    return {
        "message": "Oferta ganada y pedido creado",
        "quotation_status": "ganada",
        "order_id": order_result[0]["id"],
        "order_number": order_result[0]["order_number"],
    }


@router.post("/v1/quotations/{quotation_id}/lose")
@handle_api_error
@catch_api_errors
def lose_quotation_v1(
    quotation_id: UUID,
    data: LoseData,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Marcar oferta como perdida con motivo y competidor."""
    quot = _get_quotation_or_404(db, quotation_id)
    if quot["status"] not in ("enviada", "en_negociacion"):
        raise HTTPException(status_code=400, detail=f"Solo se puede perder desde 'enviada' o 'en_negociacion', actual: '{quot['status']}'")

    sql = """
        UPDATE commercial.quotations
        SET status = 'perdida',
            won_lost_date = CAST(SYSDATETIME() AS DATE),
            won_lost_reason = ?,
            competitor_name = ?,
            competitor_price_eur = ?,
            modified_at = SYSDATETIME(),
            modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        data.reason, data.competitor_name, data.competitor_price_eur,
        current_user["staff_id"], str(quotation_id),
    ])
    logger.info("Oferta %s perdida por %s", quotation_id, current_user["staff_id"])
    return {"message": "Oferta marcada como perdida", "status": "perdida"}


# ── Lineas de oferta (v1) ────────────────────────────────────────────────

@router.get("/v1/quotations/{quotation_id}/lines")
@handle_api_error
@catch_api_errors
def list_quotation_lines_v1(
    quotation_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar lineas de una oferta."""
    _get_quotation_or_404(db, quotation_id)

    sql = """
        SELECT ql.id, ql.line_number, ql.concept, ql.description,
               ql.estimated_hours, ql.cost_per_hour_eur,
               ql.material_cost_eur, ql.subcontract_cost_eur,
               ql.total_cost_eur, ql.selling_price_eur,
               ql.phase_type_id, ql.machine_type,
               ql.inherited_from_die_id, ql.inherited_adjustment_pct,
               ql.notes, ql.created_at
        FROM commercial.quotation_lines ql
        WHERE ql.quotation_id = ? AND ql.is_active = 1
        ORDER BY ql.line_number ASC
    """
    return db.execute_query(sql, [str(quotation_id)])


@router.post("/v1/quotations/{quotation_id}/lines", status_code=201)
@handle_api_error
@catch_api_errors
def create_quotation_line_v1(
    quotation_id: UUID,
    data: QuotationLineCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Anadir linea a una oferta."""
    _get_quotation_or_404(db, quotation_id)

    if data.concept not in _VALID_LINE_CONCEPTS:
        raise HTTPException(status_code=400, detail=f"Concepto no valido: {data.concept}")

    max_line = db.execute_scalar(
        "SELECT ISNULL(MAX(line_number), 0) FROM commercial.quotation_lines WHERE quotation_id = ? AND is_active = 1",
        [str(quotation_id)]
    )
    next_line = (max_line or 0) + 1

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, line_number INT);
        INSERT INTO commercial.quotation_lines
            (quotation_id, line_number, concept, description,
             estimated_hours, cost_per_hour_eur, material_cost_eur,
             subcontract_cost_eur, total_cost_eur, selling_price_eur,
             phase_type_id, machine_type, notes)
        OUTPUT INSERTED.id, INSERTED.line_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, line_number FROM @tmp;
    """
    params = [
        str(quotation_id), next_line, data.concept, data.description,
        data.estimated_hours, data.cost_per_hour_eur, data.material_cost_eur,
        data.subcontract_cost_eur, data.total_cost_eur, data.selling_price_eur,
        str(data.phase_type_id) if data.phase_type_id else None,
        data.machine_type, data.notes,
    ]
    result = db.execute_query(sql, params)
    logger.info("Linea %d anadida a oferta %s", next_line, quotation_id)
    return {"id": result[0]["id"], "line_number": result[0]["line_number"]}


@router.put("/v1/quotations/lines/{line_id}")
@handle_api_error
@catch_api_errors
def update_quotation_line_v1(
    line_id: UUID,
    data: QuotationLineUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Actualizar linea de oferta."""
    existing = db.execute_query(
        "SELECT id FROM commercial.quotation_lines WHERE id = ? AND is_active = 1",
        [str(line_id)]
    )
    if not existing:
        raise HTTPException(status_code=404, detail="Linea no encontrada")

    updates = []
    params = []

    for field, value in data.model_dump(exclude_unset=True).items():
        updates.append(f"{field} = ?")
        params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    params.append(str(line_id))
    sql = f"UPDATE commercial.quotation_lines SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    return {"message": "Linea actualizada"}


# ── DNA Match (v1) ───────────────────────────────────────────────────────

@router.post("/v1/quotations/{quotation_id}/dna-match")
@handle_api_error
@catch_api_errors
def execute_dna_match_v1(
    quotation_id: UUID,
    data: DnaMatchRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Ejecutar DNA Match: buscar troqueles similares en engineering.dies."""
    _get_quotation_or_404(db, quotation_id)

    if data.part_complexity and data.part_complexity not in _VALID_COMPLEXITIES:
        raise HTTPException(status_code=400, detail=f"Complejidad no valida: {data.part_complexity}")

    criteria_sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO commercial.dna_match_criteria
            (quotation_id, process_type, material_spec,
             num_stages_min, num_stages_max,
             strip_width_min_mm, strip_width_max_mm,
             part_complexity, searched_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    criteria_params = [
        str(quotation_id), data.process_type, data.material_spec,
        data.num_stages_min, data.num_stages_max,
        data.strip_width_min_mm, data.strip_width_max_mm,
        data.part_complexity, current_user["staff_id"],
    ]
    criteria_result = db.execute_query(criteria_sql, criteria_params)
    criteria_id = criteria_result[0]["id"]

    die_conditions = ["d.is_active = 1"]
    die_params = []

    if data.process_type:
        die_conditions.append("d.process_type = ?")
        die_params.append(data.process_type)
    if data.num_stages_min:
        die_conditions.append("d.num_stages >= ?")
        die_params.append(data.num_stages_min)
    if data.num_stages_max:
        die_conditions.append("d.num_stages <= ?")
        die_params.append(data.num_stages_max)
    if data.strip_width_min_mm:
        die_conditions.append("d.strip_width_mm >= ?")
        die_params.append(data.strip_width_min_mm)
    if data.strip_width_max_mm:
        die_conditions.append("d.strip_width_mm <= ?")
        die_params.append(data.strip_width_max_mm)

    where = " AND ".join(die_conditions)

    search_sql = f"""
        SELECT TOP 20 d.id, d.die_number, d.process_type, d.num_stages,
               d.strip_width_mm, d.description
        FROM engineering.dies d
        WHERE {where}
        ORDER BY d.created_at DESC
    """
    candidates = db.execute_query(search_sql, die_params)

    matches = []
    for cand in candidates:
        score = 0.0
        breakdown = {}

        if data.process_type and cand.get("process_type") == data.process_type:
            score += 40.0
            breakdown["process_type"] = 40.0

        if data.num_stages_min and data.num_stages_max and cand.get("num_stages"):
            target_mid = (data.num_stages_min + data.num_stages_max) / 2.0
            diff = abs(cand["num_stages"] - target_mid)
            stage_range = max((data.num_stages_max - data.num_stages_min) / 2.0, 1)
            stage_score = max(0, 30.0 * (1 - diff / stage_range))
            score += stage_score
            breakdown["num_stages"] = round(stage_score, 1)

        if data.strip_width_min_mm and data.strip_width_max_mm and cand.get("strip_width_mm"):
            target_mid = (data.strip_width_min_mm + data.strip_width_max_mm) / 2.0
            diff = abs(cand["strip_width_mm"] - target_mid)
            width_range = max((data.strip_width_max_mm - data.strip_width_min_mm) / 2.0, 1)
            width_score = max(0, 30.0 * (1 - diff / width_range))
            score += width_score
            breakdown["strip_width"] = round(width_score, 1)

        if score > 0:
            import json
            result_sql = """
                DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
                INSERT INTO commercial.dna_match_results
                    (criteria_id, die_id, match_score, score_breakdown_json)
                OUTPUT INSERTED.id INTO @tmp
                VALUES (?, ?, ?, ?)
                        SELECT id FROM @tmp;
            """
            db.execute_query(result_sql, [
                str(criteria_id), str(cand["id"]),
                round(score, 2), json.dumps(breakdown),
            ])
            matches.append({
                "die_id": cand["id"],
                "die_number": cand["die_number"],
                "process_type": cand.get("process_type"),
                "num_stages": cand.get("num_stages"),
                "strip_width_mm": cand.get("strip_width_mm"),
                "description": cand.get("description"),
                "match_score": round(score, 2),
                "score_breakdown": breakdown,
            })

    db.execute_non_query(
        "UPDATE commercial.dna_match_criteria SET matches_found = ? WHERE id = ?",
        [len(matches), str(criteria_id)]
    )

    if matches:
        best = max(matches, key=lambda m: m["match_score"])
        db.execute_non_query(
            """UPDATE commercial.quotations
               SET dna_match_die_id = ?, dna_match_score = ?,
                   modified_at = SYSDATETIME(), modified_by = ?
               WHERE id = ? AND is_active = 1""",
            [str(best["die_id"]), best["match_score"],
             current_user["staff_id"], str(quotation_id)]
        )

    matches.sort(key=lambda m: m["match_score"], reverse=True)

    logger.info("DNA Match en oferta %s: %d resultados por %s", quotation_id, len(matches), current_user["staff_id"])
    return {
        "criteria_id": criteria_id,
        "matches_found": len(matches),
        "results": matches,
    }


# ══════════════════════════════════════════════════════════════════════════
# PEDIDOS v1 (Orders) — migrado desde commercial.py
# ══════════════════════════════════════════════════════════════════════════

@router.get("/v1/orders")
@handle_api_error
@catch_api_errors
def list_orders_v1(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    status: Optional[str] = None,
    customer_id: Optional[UUID] = None,
    q: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar pedidos confirmados (RLS por company_id)."""
    conditions = ["o.is_active = 1"]
    params = []

    rls_sql, rls_params = rls_company_filter(current_user, "o.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        if status not in _VALID_ORDER_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no valido: {status}")
        conditions.append("o.status = ?")
        params.append(status)
    if customer_id:
        conditions.append("o.customer_id = ?")
        params.append(str(customer_id))
    if q:
        like = f"%{q}%"
        conditions.append("(o.order_number LIKE ? OR c.customer_name LIKE ? OR o.customer_po_number LIKE ?)")
        params.extend([like, like, like])

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT o.id, o.order_number, o.status, o.order_date,
               o.order_value_eur, o.customer_po_number,
               o.requested_delivery, o.confirmed_delivery, o.actual_delivery,
               o.created_at,
               c.customer_name, c.customer_code,
               q.quotation_number,
               CONCAT(s.first_name, ' ', s.last_name) AS comercial,
               CONCAT(pm.first_name, ' ', pm.last_name) AS project_manager,
               comp.name AS empresa,
               DATEDIFF(DAY, o.order_date, ISNULL(o.actual_delivery, GETDATE())) AS dias_transcurridos
        FROM commercial.orders o
        JOIN engineering.customers c ON c.id = o.customer_id
        JOIN box00_adn.companies comp ON comp.id = o.company_id
        LEFT JOIN commercial.quotations q ON q.id = o.quotation_id
        LEFT JOIN box00_adn.staff s ON s.id = o.sales_rep_id
        LEFT JOIN box00_adn.staff pm ON pm.id = o.project_manager_id
        WHERE {where}
        ORDER BY o.order_date DESC, o.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.get("/v1/orders/{order_id}")
@handle_api_error
@catch_api_errors
def get_order_v1(
    order_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de pedido."""
    rls_sql, rls_params = rls_company_filter(current_user, "o.")
    sql = f"""
        SELECT o.*,
               c.customer_name, c.customer_code, c.country AS customer_country,
               q.quotation_number, q.part_description,
               CONCAT(s.first_name, ' ', s.last_name) AS comercial,
               CONCAT(pm.first_name, ' ', pm.last_name) AS project_manager,
               CONCAT(cr.first_name, ' ', cr.last_name) AS creado_por,
               comp.name AS empresa,
               p.name AS product_name, p.internal_code AS product_code,
               d.die_number,
               DATEDIFF(DAY, o.order_date, ISNULL(o.actual_delivery, GETDATE())) AS dias_transcurridos
        FROM commercial.orders o
        JOIN engineering.customers c ON c.id = o.customer_id
        JOIN box00_adn.companies comp ON comp.id = o.company_id
        LEFT JOIN commercial.quotations q ON q.id = o.quotation_id
        LEFT JOIN box00_adn.staff s ON s.id = o.sales_rep_id
        LEFT JOIN box00_adn.staff pm ON pm.id = o.project_manager_id
        LEFT JOIN box00_adn.staff cr ON cr.id = o.created_by
        LEFT JOIN engineering.products p ON p.id = o.product_id
        LEFT JOIN engineering.dies d ON d.id = o.die_id
        WHERE o.id = ? AND o.is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [str(order_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Pedido no encontrado")
    return result[0]


@router.post("/v1/orders", status_code=201)
@handle_api_error
@catch_api_errors
def create_order_v1(
    data: OrderV1Create,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Crear pedido manual. Genera numero PO-YYYY-NNNNN."""
    year = date.today().year
    seq_val = db.execute_scalar("SELECT NEXT VALUE FOR commercial.seq_order_number")
    order_number = f"PO-{year}-{seq_val:05d}"

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, order_number NVARCHAR(50));
        INSERT INTO commercial.orders
            (company_id, order_number, quotation_id, customer_id,
             customer_po_number, product_id, die_id,
             order_value_eur, sales_rep_id, project_manager_id,
             payment_terms, requested_delivery, confirmed_delivery,
             notes, created_by)
        OUTPUT INSERTED.id, INSERTED.order_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, order_number FROM @tmp;
    """
    params = [
        current_user["company_id"], order_number,
        str(data.quotation_id) if data.quotation_id else None,
        str(data.customer_id),
        data.customer_po_number,
        str(data.product_id) if data.product_id else None,
        str(data.die_id) if data.die_id else None,
        data.order_value_eur,
        str(data.sales_rep_id) if data.sales_rep_id else current_user["staff_id"],
        str(data.project_manager_id) if data.project_manager_id else None,
        data.payment_terms, data.requested_delivery, data.confirmed_delivery,
        data.notes, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info("Pedido creado: %s por %s", order_number, current_user["staff_id"])
    return {"id": result[0]["id"], "order_number": result[0]["order_number"]}


@router.put("/v1/orders/{order_id}")
@handle_api_error
@catch_api_errors
def update_order_v1(
    order_id: UUID,
    data: OrderV1Update,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Actualizar pedido."""
    _get_order_or_404(db, order_id)

    updates = []
    params = []

    _simple_fields = {
        "customer_po_number", "payment_terms",
        "requested_delivery", "confirmed_delivery", "actual_delivery", "notes",
    }

    for field, value in data.model_dump(exclude_unset=True).items():
        if field == "status":
            if value not in _VALID_ORDER_STATUSES:
                raise HTTPException(status_code=400, detail=f"Estado no valido: {value}")
            updates.append("status = ?")
            params.append(value)
        elif field in ("die_id", "project_manager_id"):
            updates.append(f"{field} = ?")
            params.append(str(value) if value else None)
        elif field in _simple_fields:
            updates.append(f"{field} = ?")
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(order_id))

    sql = f"UPDATE commercial.orders SET {', '.join(updates)} WHERE id = ? AND is_active = 1"
    db.execute_non_query(sql, params)
    logger.info("Pedido %s actualizado por %s", order_id, current_user["staff_id"])
    return {"message": "Pedido actualizado"}


# ══════════════════════════════════════════════════════════════════════════
# CONTACTOS DE CLIENTE (v1) — migrado desde commercial.py
# ══════════════════════════════════════════════════════════════════════════

@router.get("/v1/contacts/{customer_id}")
@handle_api_error
@catch_api_errors
def list_contacts_v1(
    customer_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Contactos de un cliente."""
    sql = """
        SELECT cc.id, cc.first_name, cc.last_name, cc.position, cc.department,
               cc.email, cc.phone, cc.mobile, cc.contact_type,
               cc.is_primary, cc.is_emergency, cc.preferred_language,
               cc.notes, cc.created_at
        FROM commercial.customer_contacts cc
        WHERE cc.customer_id = ? AND cc.is_active = 1
        ORDER BY cc.is_primary DESC, cc.last_name ASC
    """
    return db.execute_query(sql, [str(customer_id)])


@router.post("/v1/contacts/{customer_id}", status_code=201)
@handle_api_error
@catch_api_errors
def create_contact_v1(
    customer_id: UUID,
    data: ContactCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Anadir contacto a un cliente."""
    if data.contact_type not in _VALID_CONTACT_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de contacto no valido: {data.contact_type}")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO commercial.customer_contacts
            (customer_id, first_name, last_name, position, department,
             email, phone, mobile, contact_type, is_primary,
             preferred_language, notes, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(customer_id), data.first_name, data.last_name,
        data.position, data.department, data.email,
        data.phone, data.mobile, data.contact_type,
        1 if data.is_primary else 0,
        data.preferred_language, data.notes,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info("Contacto creado para cliente %s por %s", customer_id, current_user["staff_id"])
    return {"id": result[0]["id"], "message": "Contacto creado"}


# ══════════════════════════════════════════════════════════════════════════
# ACTIVIDAD COMERCIAL (v1) — migrado desde commercial.py
# ══════════════════════════════════════════════════════════════════════════

@router.get("/v1/activity/{entity_type}/{entity_id}")
@handle_api_error
@catch_api_errors
def list_activity_v1(
    entity_type: str,
    entity_id: UUID,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=50),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actividad comercial de una entidad."""
    if entity_type not in _VALID_ENTITY_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de entidad no valido: {entity_type}")

    offset = (page - 1) * page_size
    sql = """
        SELECT al.id, al.activity_type, al.description, al.activity_date,
               al.next_action, al.next_action_date,
               CONCAT(s.first_name, ' ', s.last_name) AS performed_by_name,
               CONCAT(cc.first_name, ' ', cc.last_name) AS contact_name,
               al.created_at
        FROM commercial.activity_log al
        JOIN box00_adn.staff s ON s.id = al.performed_by
        LEFT JOIN commercial.customer_contacts cc ON cc.id = al.customer_contact_id
        WHERE al.entity_type = ? AND al.entity_id = ? AND al.is_active = 1
        ORDER BY al.activity_date DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    return db.execute_query(sql, [entity_type, str(entity_id), offset, page_size])


@router.post("/v1/activity", status_code=201)
@handle_api_error
@catch_api_errors
def create_activity_v1(
    data: ActivityCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Registrar actividad comercial."""
    if data.entity_type not in _VALID_ENTITY_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de entidad no valido: {data.entity_type}")
    if data.activity_type not in _VALID_ACTIVITY_TYPES:
        raise HTTPException(status_code=400, detail=f"Tipo de actividad no valido: {data.activity_type}")

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO commercial.activity_log
            (company_id, entity_type, entity_id, activity_type, description,
             performed_by, customer_contact_id, next_action, next_action_date)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        current_user["company_id"], data.entity_type, str(data.entity_id),
        data.activity_type, data.description,
        current_user["staff_id"],
        str(data.customer_contact_id) if data.customer_contact_id else None,
        data.next_action, data.next_action_date,
    ]
    result = db.execute_query(sql, params)
    logger.info("Actividad '%s' registrada en %s:%s por %s",
                data.activity_type, data.entity_type, data.entity_id, current_user["staff_id"])
    return {"id": result[0]["id"], "message": "Actividad registrada"}


# ══════════════════════════════════════════════════════════════════════════
# PIPELINE (v1) — migrado desde commercial.py
# ══════════════════════════════════════════════════════════════════════════

@router.get("/v1/pipeline")
@handle_api_error
@catch_api_errors
def get_pipeline_v1(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vista pipeline usando v_quotation_pipeline."""
    sql = """
        SELECT quotation_number, revision, status, estado_real,
               quotation_type, quotation_date, valid_until,
               estimated_cost_eur, selling_price_eur, margin_pct,
               dna_match_score, annual_volume, material_spec,
               customer_name, customer_code, customer_country,
               product_code, product_name, comercial, dna_match_die,
               empresa, num_lineas, coste_lineas
        FROM commercial.v_quotation_pipeline
        ORDER BY
            CASE status
                WHEN 'borrador' THEN 1
                WHEN 'enviada' THEN 2
                WHEN 'en_negociacion' THEN 3
                WHEN 'ganada' THEN 4
                WHEN 'perdida' THEN 5
                WHEN 'cancelada' THEN 6
                WHEN 'expirada' THEN 7
                ELSE 8
            END,
            quotation_date DESC
    """
    return db.execute_query(sql)


# ══════════════════════════════════════════════════════════════════════════
# ESCANDALLO DE OFERTA (v1) — migrado desde commercial.py
# ══════════════════════════════════════════════════════════════════════════

@router.post("/v1/cost-estimates", status_code=201)
@handle_api_error
@catch_api_errors
async def create_cost_estimate_v1(
    data: CostEstimateCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Crear escandallo de oferta."""
    async def perform_create_cost_estimate():
        result = db.execute_query("""
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, total_estimated_eur DECIMAL(18,2), status NVARCHAR(50));
            INSERT INTO commercial.cost_estimates
                (manufacturing_order_id, quotation_id, die_id,
                 material_cost_eur, labor_cost_eur, machining_cost_eur, subcontract_cost_eur,
                 overhead_pct, margin_pct, notes, created_by)
            OUTPUT INSERTED.id, INSERTED.total_estimated_eur, INSERTED.status INTO @tmp
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    SELECT id, total_estimated_eur, status FROM @tmp;
        """, [
            str(data.manufacturing_order_id) if data.manufacturing_order_id else None,
            str(data.quotation_id) if data.quotation_id else None,
            str(data.die_id) if data.die_id else None,
            data.material_cost_eur, data.labor_cost_eur,
            data.machining_cost_eur, data.subcontract_cost_eur,
            data.overhead_pct, data.margin_pct,
            data.notes, current_user.get("staff_id"),
        ])
        logger.info("Escandallo creado id=%s por %s", result[0]["id"], current_user.get("staff_id"))
        return result[0]

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_create_cost_estimate,
            operation_name="create_cost_estimate"
        )
    except DatabaseFailureError as e:
        logger.error(f"Cost estimate creation failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


@router.get("/v1/cost-estimates")
@handle_api_error
@catch_api_errors
def list_cost_estimates_v1(
    of_id: Optional[UUID] = None,
    die_id: Optional[UUID] = None,
    status: Optional[str] = None,
    limit: int = Query(50, ge=1, le=200),
    offset: int = Query(0, ge=0),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar escandallos con filtros opcionales."""
    if status and status not in _VALID_CE_STATUSES:
        raise HTTPException(400, f"Estado no valido: {status}")
    conditions = []
    params: list = []
    if of_id:
        conditions.append("ce.manufacturing_order_id = ?")
        params.append(str(of_id))
    if die_id:
        conditions.append("ce.die_id = ?")
        params.append(str(die_id))
    if status:
        conditions.append("ce.status = ?")
        params.append(status)
    where_clause = "WHERE " + " AND ".join(conditions) if conditions else ""
    params.extend([offset, limit])
    sql_v2_estimates = (
        "SELECT"
        " ce.id, ce.status,"
        " mo.of_number, d.die_number,"
        " ce.material_cost_eur, ce.labor_cost_eur,"
        " ce.machining_cost_eur, ce.subcontract_cost_eur,"
        " ce.overhead_pct, ce.margin_pct,"
        " ce.total_estimated_eur, ce.total_real_eur, ce.variance_pct,"
        " CASE"
        " WHEN ce.variance_pct > 20 THEN 'critical'"
        " WHEN ce.variance_pct > 10 THEN 'warning'"
        " WHEN ce.variance_pct IS NULL THEN 'pending'"
        " ELSE 'ok'"
        " END AS variance_status,"
        " CONCAT(s.first_name, ' ', s.last_name) AS created_by_name,"
        " ce.created_at, ce.approved_at, ce.closed_at"
        " FROM commercial.cost_estimates ce"
        " LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = ce.manufacturing_order_id"
        " LEFT JOIN engineering.dies d ON d.id = ce.die_id"
        " LEFT JOIN box00_adn.staff s ON s.id = ce.created_by"
        " " + where_clause +
        " ORDER BY ce.created_at DESC"
        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    )
    return db.execute_query(sql_v2_estimates, params)


@router.get("/v1/cost-estimates/{estimate_id}")
@handle_api_error
@catch_api_errors
def get_cost_estimate_v1(
    estimate_id: UUID,
    response: Response,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de un escandallo con varianza."""
    rows = db.execute_query("""
        SELECT
            ce.*,
            mo.of_number, d.die_number,
            CONCAT(s.first_name, ' ', s.last_name) AS created_by_name,
            CASE
                WHEN ce.variance_pct > 20 THEN 'critical'
                WHEN ce.variance_pct > 10 THEN 'warning'
                WHEN ce.variance_pct IS NULL THEN 'pending'
                ELSE 'ok'
            END AS variance_status
        FROM commercial.cost_estimates ce
        LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = ce.manufacturing_order_id
        LEFT JOIN engineering.dies d ON d.id = ce.die_id
        LEFT JOIN box00_adn.staff s ON s.id = ce.created_by
        WHERE ce.id = ?
    """, [str(estimate_id)])
    if not rows:
        raise HTTPException(404, "Escandallo no encontrado")
    return set_etag_from_row(response, rows[0], "row_version")


@router.put("/v1/cost-estimates/{estimate_id}")
@handle_api_error
@catch_api_errors
async def update_cost_estimate_v1(
    estimate_id: UUID,
    data: CostEstimateUpdate,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Actualizar campos de un escandallo (solo en estado draft)."""
    validate_if_match_for(request, db, "commercial.cost_estimates", str(estimate_id))
    existing = db.execute_query(
        "SELECT status FROM commercial.cost_estimates WHERE id = ?", [str(estimate_id)]
    )
    if not existing:
        raise HTTPException(404, "Escandallo no encontrado")
    if existing[0]["status"] != "draft":
        raise HTTPException(400, "Solo se puede editar un escandallo en estado draft")

    async def perform_update_estimate():
        updates, params = [], []
        field_map = {
            "material_cost_eur": data.material_cost_eur,
            "labor_cost_eur": data.labor_cost_eur,
            "machining_cost_eur": data.machining_cost_eur,
            "subcontract_cost_eur": data.subcontract_cost_eur,
            "overhead_pct": data.overhead_pct,
            "margin_pct": data.margin_pct,
            "notes": data.notes,
        }
        for field, value in field_map.items():
            if value is not None:
                updates.append(f"{field} = ?")
                params.append(value)
        if not updates:
            raise HTTPException(400, "Sin campos a actualizar")
        params.append(str(estimate_id))
        db.execute_non_query(
            f"UPDATE commercial.cost_estimates SET {', '.join(updates)} WHERE id = ?", params
        )
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["cost_estimates", "commercial", "UPDATE", str(estimate_id), current_user.get("email", "system"),
             current_user.get("staff_id"), "Cost estimate updated"]
        )
        return {"updated": True}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_update_estimate,
            operation_name="update_cost_estimate"
        )
    except DatabaseFailureError as e:
        logger.error(f"Cost estimate update failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


@router.put("/v1/cost-estimates/{estimate_id}/approve")
@handle_api_error
@catch_api_errors
async def approve_cost_estimate_v1(
    estimate_id: UUID,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Aprobar un escandallo (draft -> approved)."""
    validate_if_match_for(request, db, "commercial.cost_estimates", str(estimate_id))
    existing = db.execute_query(
        "SELECT status FROM commercial.cost_estimates WHERE id = ?", [str(estimate_id)]
    )
    if not existing:
        raise HTTPException(404, "Escandallo no encontrado")
    if existing[0]["status"] != "draft":
        raise HTTPException(400, "Solo se puede aprobar un escandallo en estado draft")

    async def perform_approve_estimate():
        db.execute_non_query(
            "UPDATE commercial.cost_estimates SET status='approved', approved_at=GETUTCDATE() WHERE id=?",
            [str(estimate_id)],
        )
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["cost_estimates", "commercial", "APPROVE", str(estimate_id), current_user.get("email", "system"),
             current_user.get("staff_id"), "Cost estimate approved"]
        )
        logger.info("Escandallo %s aprobado por %s", estimate_id, current_user.get("staff_id"))
        return {"approved": True}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_approve_estimate,
            operation_name="approve_cost_estimate"
        )
    except DatabaseFailureError as e:
        logger.error(f"Cost estimate approval failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


@router.put("/v1/cost-estimates/{estimate_id}/close")
@handle_api_error
@catch_api_errors
async def close_cost_estimate_v1(
    estimate_id: UUID,
    data: CostEstimateClose,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Cerrar escandallo registrando coste real (approved -> closed)."""
    validate_if_match_for(request, db, "commercial.cost_estimates", str(estimate_id))
    existing = db.execute_query(
        "SELECT status FROM commercial.cost_estimates WHERE id = ?", [str(estimate_id)]
    )
    if not existing:
        raise HTTPException(404, "Escandallo no encontrado")
    if existing[0]["status"] not in ("draft", "approved"):
        raise HTTPException(400, "Solo se puede cerrar un escandallo en estado draft o approved")

    async def perform_close_estimate():
        params = [data.total_real_eur, str(estimate_id)]
        notes_sql = ""
        if data.notes:
            notes_sql = ", notes = ?"
            params.insert(1, data.notes)
        db.execute_non_query(
            f"UPDATE commercial.cost_estimates SET status='closed', total_real_eur=?, closed_at=GETUTCDATE(){notes_sql} WHERE id=?",
            params,
        )
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["cost_estimates", "commercial", "CLOSE", str(estimate_id), current_user.get("email", "system"),
             current_user.get("staff_id"), f"Cost estimate closed. Real={data.total_real_eur:.2f} EUR"]
        )
        logger.info("Escandallo %s cerrado. Real=%.2f EUR", estimate_id, data.total_real_eur)
        return {"closed": True, "total_real_eur": data.total_real_eur}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_close_estimate,
            operation_name="close_cost_estimate"
        )
    except DatabaseFailureError as e:
        logger.error(f"Cost estimate closure failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result


@router.get("/v1/cost-variance")
@handle_api_error
@catch_api_errors
def get_cost_variance_v1(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vista v_cost_variance: escandallos con varianza estimado vs real."""
    return db.execute_query("""
        SELECT * FROM commercial.v_cost_variance
        ORDER BY created_at DESC
    """)
