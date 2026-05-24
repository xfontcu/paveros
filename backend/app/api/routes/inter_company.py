"""Rutas API para modelo interempresarial troquel/produccion - PaverBD v27 (Migracion 130)

Modelo:
  - Cada troquel tiene empresa PROPIETARIA (factura al cliente final)
  - Cada OF puede ser PRODUCIDA por empresa diferente
  - Si owner != producer => factura interna automatica
  - Margen = precio_cliente - coste_produccion - coste_material

Endpoints:
  GET  /inter-company/companies          — Empresas del grupo para dropdowns
  GET  /inter-company/summary            — Resumen produccion interempresarial
  GET  /inter-company/margin-by-company  — Margen por empresa

  GET    /internal-invoices/              — Listar facturas internas
  GET    /internal-invoices/{id}          — Detalle factura interna
  POST   /internal-invoices/              — Crear factura interna
  POST   /internal-invoices/auto-generate/{of_id} — Auto-generar desde OF
  PUT    /internal-invoices/{id}          — Actualizar factura interna
  POST   /internal-invoices/{id}/send     — Marcar como enviada
  POST   /internal-invoices/{id}/accept   — Aceptar
  POST   /internal-invoices/{id}/pay      — Marcar como pagada
"""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, status, Depends, Query
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ═══════════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ═══════════════════════════════════════════════════════════════════════════════

class InternalInvoiceCreate(BaseModel):
    """Datos para crear una factura interna."""
    from_company_id: str
    to_company_id: str
    of_id: Optional[str] = None
    concept: str = Field(..., pattern=r'^(produccion|materia_prima|subcontratacion|uso_troquel)$')
    description: Optional[str] = None
    quantity: Optional[int] = Field(None, gt=0)
    unit_price_eur: Optional[float] = Field(None, ge=0)
    subtotal_eur: float = Field(..., ge=0)
    tax_rate: float = Field(21.00, ge=0, le=100)
    cost_breakdown: Optional[str] = None

class InternalInvoiceUpdate(BaseModel):
    """Campos actualizables de una factura interna (solo en borrador)."""
    concept: Optional[str] = Field(None, pattern=r'^(produccion|materia_prima|subcontratacion|uso_troquel)$')
    description: Optional[str] = None
    quantity: Optional[int] = Field(None, gt=0)
    unit_price_eur: Optional[float] = Field(None, ge=0)
    subtotal_eur: Optional[float] = Field(None, ge=0)
    tax_rate: Optional[float] = Field(None, ge=0, le=100)
    cost_breakdown: Optional[str] = None

# ═══════════════════════════════════════════════════════════════════════════════
# INTER-COMPANY ENDPOINTS
# ═══════════════════════════════════════════════════════════════════════════════

@router.get("/inter-company/companies")
@catch_api_errors
def list_companies(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar empresas del grupo para dropdowns."""
    rows = db.execute_query("""
        SELECT id, name, trade_name, tax_id, is_active
        FROM box00_adn.companies
        WHERE is_active = 1
        ORDER BY name
    """)
    return [
        {
            "id": str(r["id"]),
            "name": r["name"],
            "trade_name": r.get("trade_name"),
            "tax_id": r.get("tax_id"),
        }
        for r in rows
    ]

@router.get("/inter-company/summary")
@catch_api_errors
def inter_company_summary(
    status_filter: Optional[str] = Query(None, alias="status"),
    owner_company_id: Optional[str] = None,
    producer_company_id: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Resumen de produccion interempresarial (vista v_inter_company_summary)."""
    sql = "SELECT * FROM commercial.v_inter_company_summary WHERE 1=1"
    params = []

    if status_filter:
        sql += " AND status = ?"
        params.append(status_filter)
    if owner_company_id:
        sql += " AND owner_company_id = ?"
        params.append(owner_company_id)
    if producer_company_id:
        sql += " AND producer_company_id = ?"
        params.append(producer_company_id)

    sql += " ORDER BY created_at DESC"

    q += f" AND {rls_sql}"
    params.extend(rls_params)
    rows = db.execute_query(sql, params)
    return [
        {
            "of_id": str(r["of_id"]),
            "of_number": r.get("of_number"),
            "owner_company": r.get("owner_company"),
            "owner_company_id": str(r["owner_company_id"]) if r.get("owner_company_id") else None,
            "producer_company": r.get("producer_company"),
            "producer_company_id": str(r["producer_company_id"]) if r.get("producer_company_id") else None,
            "material_supplier": r.get("material_supplier"),
            "material_company": r.get("material_company"),
            "die_number": r.get("die_number"),
            "quantity": r.get("quantity"),
            "status": r.get("status"),
            "internal_invoice_required": bool(r.get("internal_invoice_required")),
            "production_cost_internal": float(r.get("production_cost_internal") or 0),
            "material_cost_internal": float(r.get("material_cost_internal") or 0),
            "total_internal_cost": float(r.get("total_internal_cost") or 0),
        }
        for r in rows
    ]

@router.get("/inter-company/margin-by-company")
@catch_api_errors
def margin_by_company(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Margen por empresa (vista v_margin_by_company)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(f"SELECT * FROM commercial.v_margin_by_company WHERE {rls_sql}", rls_params)
    return [
        {
            "company_id": str(r["company_id"]),
            "company": r["company"],
            "total_ofs": r.get("total_ofs", 0),
            "completed": r.get("completed", 0),
            "active": r.get("active", 0),
            "total_internal_cost": float(r.get("total_internal_cost") or 0),
            "total_invoiced_to_others": float(r.get("total_invoiced_to_others") or 0),
            "total_paid_to_others": float(r.get("total_paid_to_others") or 0),
        }
        for r in rows
    ]

# ═══════════════════════════════════════════════════════════════════════════════
# INTERNAL INVOICES CRUD
# ═══════════════════════════════════════════════════════════════════════════════

@catch_api_errors
def _get_invoice_or_404(db: Database, invoice_id: UUID) -> dict:
    """Obtiene factura interna activa o lanza 404."""
    result = db.execute_query(
        """SELECT id, invoice_code, of_id, concept, quantity, unit_price_eur, total_eur, status,
               notes, created_at, created_by, is_active, company_id, from_company_id, to_company_id
        FROM commercial.internal_invoices WHERE id = ? AND is_active = 1""",
        [str(invoice_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Factura interna no encontrada")
    return result[0]

@router.get("/internal-invoices/")
@catch_api_errors
def list_internal_invoices(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    from_company_id: Optional[str] = None,
    to_company_id: Optional[str] = None,
    status_filter: Optional[str] = Query(None, alias="status"),
    of_id: Optional[str] = None,
    concept: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ii.")
    f"""Listar facturas internas con filtros y paginacion."""
    where = ["ii.is_active = 1"]
    params = []

    if from_company_id:
        where.append("ii.from_company_id = ?")
        params.append(from_company_id)
    if to_company_id:
        where.append("ii.to_company_id = ?")
        params.append(to_company_id)
    if status_filter:
        where.append("ii.status = ?")
        params.append(status_filter)
    if of_id:
        where.append("ii.of_id = ?")
        params.append(of_id)
    if concept:
        where.append("ii.concept = ?")
        params.append(concept)

    where_clause = " AND ".join(where)

    # Count
    count_sql = f"SELECT COUNT(*) AS total FROM commercial.internal_invoices ii WHERE {where_clause}"
    where.append(rls_sql)
    params.extend(rls_params)
    total = db.execute_scalar(count_sql, params) or 0

    # Data
    offset = (page - 1) * page_size
    data_sql = f"""
        SELECT ii.*,
               fc.name AS from_company_name,
               tc.name AS to_company_name,
               mo.of_number
        FROM commercial.internal_invoices ii
        LEFT JOIN box00_adn.companies fc ON fc.id = ii.from_company_id
        LEFT JOIN box00_adn.companies tc ON tc.id = ii.to_company_id
        LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = ii.of_id
        WHERE {where_clause}
        ORDER BY ii.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params_data = params + [offset, page_size]
    rows = db.execute_query(data_sql, params_data)

    items = []
    for r in rows:
        items.append({
            "id": str(r["id"]),
            "invoice_code": r["invoice_code"],
            "from_company_id": str(r["from_company_id"]),
            "from_company_name": r.get("from_company_name"),
            "to_company_id": str(r["to_company_id"]),
            "to_company_name": r.get("to_company_name"),
            "of_id": str(r["of_id"]) if r.get("of_id") else None,
            "of_number": r.get("of_number"),
            "concept": r["concept"],
            "description": r.get("description"),
            "quantity": r.get("quantity"),
            "unit_price_eur": float(r["unit_price_eur"]) if r.get("unit_price_eur") is not None else None,
            "subtotal_eur": float(r["subtotal_eur"]),
            "tax_rate": float(r["tax_rate"]),
            "tax_eur": float(r.get("tax_eur") or 0),
            "total_eur": float(r.get("total_eur") or 0),
            "status": r["status"],
            "issued_at": str(r["issued_at"]) if r.get("issued_at") else None,
            "accepted_at": str(r["accepted_at"]) if r.get("accepted_at") else None,
            "paid_at": str(r["paid_at"]) if r.get("paid_at") else None,
            "created_at": str(r["created_at"]),
        })

    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/internal-invoices/{invoice_id}")
@catch_api_errors
def get_internal_invoice(
    invoice_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Detalle de una factura interna."""
    r = _get_invoice_or_404(db, invoice_id)
    # RLS: verify user has access to this invoice's companies
    if rls_sql != "1=1":
        user_company = current_user.get("company_id")
        if str(r.get("from_company_id")) != str(user_company) and str(r.get("to_company_id")) != str(user_company):
            raise HTTPException(status_code=403, detail="Sin acceso a esta factura")
    # Enrich with company names
    from_name = db.execute_scalar(
        "SELECT name FROM box00_adn.companies WHERE id = ?", [str(r["from_company_id"])]
    )
    to_name = db.execute_scalar(
        "SELECT name FROM box00_adn.companies WHERE id = ?", [str(r["to_company_id"])]
    )
    of_number = None
    if r.get("of_id"):
        of_number = db.execute_scalar(
            "SELECT of_number FROM maintenance.manufacturing_orders WHERE id = ?", [str(r["of_id"])]
        )

    return {
        "id": str(r["id"]),
        "invoice_code": r["invoice_code"],
        "from_company_id": str(r["from_company_id"]),
        "from_company_name": from_name,
        "to_company_id": str(r["to_company_id"]),
        "to_company_name": to_name,
        "of_id": str(r["of_id"]) if r.get("of_id") else None,
        "of_number": of_number,
        "concept": r["concept"],
        "description": r.get("description"),
        "quantity": r.get("quantity"),
        "unit_price_eur": float(r["unit_price_eur"]) if r.get("unit_price_eur") is not None else None,
        "subtotal_eur": float(r["subtotal_eur"]),
        "tax_rate": float(r["tax_rate"]),
        "tax_eur": float(r.get("tax_eur") or 0),
        "total_eur": float(r.get("total_eur") or 0),
        "cost_breakdown": r.get("cost_breakdown"),
        "status": r["status"],
        "issued_at": str(r["issued_at"]) if r.get("issued_at") else None,
        "accepted_at": str(r["accepted_at"]) if r.get("accepted_at") else None,
        "paid_at": str(r["paid_at"]) if r.get("paid_at") else None,
        "created_at": str(r["created_at"]),
        "created_by": str(r["created_by"]) if r.get("created_by") else None,
    }

@router.post("/internal-invoices/", status_code=status.HTTP_201_CREATED)
@catch_api_errors
def create_internal_invoice(
    body: InternalInvoiceCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Crear factura interna."""
    # Generate invoice code
    seq_val = db.execute_scalar("SELECT NEXT VALUE FOR commercial.seq_internal_invoice")
    invoice_code = f"FI-{seq_val:06d}"

    db.execute_non_query("""
        INSERT INTO commercial.internal_invoices
            (invoice_code, from_company_id, to_company_id, of_id, concept, description,
             quantity, unit_price_eur, subtotal_eur, tax_rate, cost_breakdown, created_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    """, [
        invoice_code,
        body.from_company_id,
        body.to_company_id,
        body.of_id,
        body.concept,
        body.description,
        body.quantity,
        body.unit_price_eur,
        body.subtotal_eur,
        body.tax_rate,
        body.cost_breakdown,
        current_user.get("staff_id"),
    ])

    result = db.execute_query(
        "SELECT id FROM commercial.internal_invoices WHERE invoice_code = ?",
        [invoice_code]
    )
    logger.info("Factura interna %s creada por %s", invoice_code, current_user.get("email"))
    return {"id": str(result[0]["id"]), "invoice_code": invoice_code}

@router.post("/internal-invoices/auto-generate/{of_id}", status_code=status.HTTP_201_CREATED)
@catch_api_errors
def auto_generate_internal_invoice(
    of_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Auto-generar factura interna desde datos de la OF.
    Requiere owner_company_id != producer_company_id."""
    mo = db.execute_query("""
        SELECT mo.id, mo.of_number, mo.owner_company_id, mo.producer_company_id,
               mo.material_supplier, mo.batch_size, mo.estimated_cost,
               oc.name AS owner_name, pc.name AS producer_name
        FROM maintenance.manufacturing_orders mo
        LEFT JOIN box00_adn.companies oc ON oc.id = mo.owner_company_id
        LEFT JOIN box00_adn.companies pc ON pc.id = mo.producer_company_id
        WHERE mo.id = ? AND mo.is_active = 1
    """, [str(of_id)])

    if not mo:
        raise HTTPException(status_code=404, detail="OF no encontrada")

    mo = mo[0]
    if not mo.get("owner_company_id") or not mo.get("producer_company_id"):
        raise HTTPException(status_code=400, detail="La OF no tiene empresas propietaria y productora asignadas")

    if str(mo["owner_company_id"]) == str(mo["producer_company_id"]):
        raise HTTPException(status_code=400, detail="Owner y producer son la misma empresa, no se requiere factura interna")

    # Check if invoice already exists for this OF+concept
    existing = db.execute_scalar("""
        SELECT COUNT(*) FROM commercial.internal_invoices
        WHERE of_id = ? AND concept = 'produccion' AND is_active = 1
    """, [str(of_id)])

    if existing and existing > 0:
        raise HTTPException(status_code=409, detail="Ya existe una factura interna de produccion para esta OF")

    # Generate
    seq_val = db.execute_scalar("SELECT NEXT VALUE FOR commercial.seq_internal_invoice")
    invoice_code = f"FI-{seq_val:06d}"
    subtotal = float(mo.get("estimated_cost") or 0)

    description = f"Produccion OF {mo.get('of_number', '')} - {mo.get('producer_name', '')} para {mo.get('owner_name', '')}"

    db.execute_non_query("""
        INSERT INTO commercial.internal_invoices
            (invoice_code, from_company_id, to_company_id, of_id, concept, description,
             quantity, subtotal_eur, created_by)
        VALUES (?, ?, ?, ?, 'produccion', ?, ?, ?, ?)
    """, [
        invoice_code,
        str(mo["producer_company_id"]),   # producer invoices
        str(mo["owner_company_id"]),       # owner pays
        str(of_id),
        description,
        mo.get("batch_size"),
        subtotal,
        current_user.get("staff_id"),
    ])

    result = db.execute_query(
        "SELECT id FROM commercial.internal_invoices WHERE invoice_code = ?",
        [invoice_code]
    )
    logger.info("Factura interna auto-generada %s para OF %s", invoice_code, mo.get("of_number"))
    return {"id": str(result[0]["id"]), "invoice_code": invoice_code}

@router.put("/internal-invoices/{invoice_id}")
@catch_api_errors
def update_internal_invoice(
    invoice_id: UUID,
    body: InternalInvoiceUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Actualizar factura interna (solo en estado borrador)."""
    inv = _get_invoice_or_404(db, invoice_id)
    if inv["status"] != "borrador":
        raise HTTPException(status_code=400, detail="Solo se pueden editar facturas en estado borrador")

    updates = []
    params = []
    data = body.model_dump(exclude_unset=True)
    allowed = {"concept", "description", "quantity", "unit_price_eur", "subtotal_eur", "tax_rate", "cost_breakdown"}

    for field, value in data.items():
        if field in allowed:
            updates.append(f"{field} = ?")
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    params.append(str(invoice_id))
    db.execute_non_query(
        f"UPDATE commercial.internal_invoices SET {', '.join(updates)} WHERE id = ?",
        params
    )
    logger.info("Factura interna %s actualizada por %s", inv["invoice_code"], current_user.get("email"))
    return {"status": "updated", "id": str(invoice_id)}

@router.post("/internal-invoices/{invoice_id}/send")
@catch_api_errors
def send_internal_invoice(
    invoice_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Marcar factura interna como enviada."""
    inv = _get_invoice_or_404(db, invoice_id)
    if inv["status"] != "borrador":
        raise HTTPException(status_code=400, detail=f"No se puede enviar desde estado '{inv['status']}'. Debe ser borrador.")

    db.execute_non_query("""
        UPDATE commercial.internal_invoices
        SET status = 'enviada', issued_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [str(invoice_id)])
    logger.info("Factura interna %s enviada", inv["invoice_code"])
    return {"status": "enviada", "id": str(invoice_id)}

@router.post("/internal-invoices/{invoice_id}/accept")
@catch_api_errors
def accept_internal_invoice(
    invoice_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Aceptar factura interna."""
    inv = _get_invoice_or_404(db, invoice_id)
    if inv["status"] != "enviada":
        raise HTTPException(status_code=400, detail=f"No se puede aceptar desde estado '{inv['status']}'. Debe ser enviada.")

    db.execute_non_query("""
        UPDATE commercial.internal_invoices
        SET status = 'aceptada', accepted_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [str(invoice_id)])
    logger.info("Factura interna %s aceptada por %s", inv["invoice_code"], current_user.get("email"))
    return {"status": "aceptada", "id": str(invoice_id)}

@router.post("/internal-invoices/{invoice_id}/pay")
@catch_api_errors
def pay_internal_invoice(
    invoice_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Marcar factura interna como pagada."""
    inv = _get_invoice_or_404(db, invoice_id)
    if inv["status"] != "aceptada":
        raise HTTPException(status_code=400, detail=f"No se puede pagar desde estado '{inv['status']}'. Debe ser aceptada.")

    db.execute_non_query("""
        UPDATE commercial.internal_invoices
        SET status = 'pagada', paid_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [str(invoice_id)])
    logger.info("Factura interna %s pagada", inv["invoice_code"])
    return {"status": "pagada", "id": str(invoice_id)}
