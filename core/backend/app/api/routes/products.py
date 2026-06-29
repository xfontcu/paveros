"""
Rutas API para Módulo Pieza/Producto — PaverBD v27 (Migración 31)
Departamento: Ingeniería

Incluye CRUD para:
  - Customers (clientes Odette/EDI)
  - Products (pieza con internal_code, customer_part_number)
  - Product Versions (genoma técnico: change_level, planos, CAD, peso)
  - Raw Materials (materia prima 1:1 con versión)
  - Packaging Specs (embalaje multi-cliente)
  - Die Production Map (troquel→producto: cavidades, pitch, spm)

Temporal Tables: products y product_versions soportan FOR SYSTEM_TIME (Mig 33).
"""

import logging
import os
import re
import tempfile
from typing import Any, Optional
from uuid import UUID, uuid4
from datetime import date

from fastapi import APIRouter, HTTPException, Query, Depends, UploadFile, File
from pydantic import BaseModel, Field

logger = logging.getLogger(__name__)

from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter, require_security_level
from app.api.pagination import PaginationParams, get_pagination, paginated_response
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()

# ═══════════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ═══════════════════════════════════════════════════════════════════════════════

# ── Customers ─────────────────────────────────────────────────────────────────

class CustomerCreate(BaseModel):
    customer_code: str = Field(..., max_length=20)
    customer_name: str = Field(..., max_length=200)
    trade_name: Optional[str] = None
    tax_id: Optional[str] = None
    country: Optional[str] = Field(None, max_length=3)
    city: Optional[str] = None
    address: Optional[str] = None
    postal_code: Optional[str] = None
    contact_name: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    delivery_terms: Optional[str] = None
    default_currency: str = Field("EUR", max_length=3)
    payment_terms_days: Optional[int] = None
    odette_code: Optional[str] = None
    duns_number: Optional[str] = None
    edi_enabled: bool = False
    customer_type: str = Field("oem", pattern=r"^(oem|tier1|tier2|distributor|internal)$")
    customer_tier: Optional[str] = None
    is_active_supplier: bool = False
    company_id: int

class CustomerUpdate(BaseModel):
    customer_name: Optional[str] = None
    trade_name: Optional[str] = None
    tax_id: Optional[str] = None
    country: Optional[str] = None
    city: Optional[str] = None
    address: Optional[str] = None
    postal_code: Optional[str] = None
    contact_name: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    delivery_terms: Optional[str] = None
    default_currency: Optional[str] = None
    payment_terms_days: Optional[int] = None
    odette_code: Optional[str] = None
    duns_number: Optional[str] = None
    edi_enabled: Optional[bool] = None
    customer_type: Optional[str] = None
    customer_tier: Optional[str] = None
    is_active_supplier: Optional[bool] = None

# ── Products ──────────────────────────────────────────────────────────────────

class ProductCreate(BaseModel):
    internal_code: str = Field(..., max_length=30)
    customer_part_number: str = Field(..., max_length=50)
    drawing_number: Optional[str] = None
    name: str = Field(..., max_length=200)
    description: Optional[str] = None
    project_code: Optional[str] = None
    customer_id: UUID
    product_family: Optional[str] = None
    product_type: str = Field("stamped_part", pattern=r"^(stamped_part|bought_part|subassembly|welded_assembly|other)$")
    image_url: Optional[str] = None
    company_id: Optional[Any] = None

class ProductUpdate(BaseModel):
    name: Optional[str] = None
    description: Optional[str] = None
    project_code: Optional[str] = None
    customer_id: Optional[UUID] = None
    product_family: Optional[str] = None
    product_type: Optional[str] = None
    status: Optional[str] = None
    image_url: Optional[str] = None

# ── Product Versions ──────────────────────────────────────────────────────────

class VersionCreate(BaseModel):
    change_level: str = Field(..., max_length=20)
    valid_from: date
    valid_to: Optional[date] = None
    drawing_url: Optional[str] = None
    cad_file_url: Optional[str] = None
    spec_sheet_url: Optional[str] = None
    weight_net_gr: Optional[float] = None
    weight_gross_gr: Optional[float] = None
    tolerances_json: Optional[str] = None
    approval_status: str = Field("draft", pattern=r"^(draft|pending|approved|rejected|obsolete)$")
    change_reason: Optional[str] = None
    ecn_number: Optional[str] = None
    change_origin: str = Field("paver", pattern=r"^(paver|customer|regulatory|cost_optimization)$")
    die_impact_notes: Optional[str] = None
    price_impact_notes: Optional[str] = None
    die_cost_delta_eur: Optional[float] = None
    piece_price_delta_eur: Optional[float] = None

class VersionUpdate(BaseModel):
    valid_to: Optional[date] = None
    drawing_url: Optional[str] = None
    cad_file_url: Optional[str] = None
    spec_sheet_url: Optional[str] = None
    weight_net_gr: Optional[float] = None
    weight_gross_gr: Optional[float] = None
    tolerances_json: Optional[str] = None
    approval_status: Optional[str] = None
    change_reason: Optional[str] = None
    ecn_number: Optional[str] = None
    is_current: Optional[bool] = None
    change_origin: Optional[str] = None
    die_impact_notes: Optional[str] = None
    price_impact_notes: Optional[str] = None
    die_cost_delta_eur: Optional[float] = None
    piece_price_delta_eur: Optional[float] = None

# ── Raw Materials ─────────────────────────────────────────────────────────────

class RawMaterialCreate(BaseModel):
    material_norm: str = Field(..., max_length=50)
    material_grade: Optional[str] = None
    material_type: str = Field("steel", pattern=r"^(steel|stainless|aluminum|copper|brass|other)$")
    thickness_mm: Optional[float] = None
    width_mm: Optional[float] = None
    coil_inner_diameter_mm: Optional[float] = None
    coating: Optional[str] = None
    surface_finish: Optional[str] = None
    hardness_spec: Optional[str] = None
    tensile_strength_mpa_min: Optional[float] = None
    tensile_strength_mpa_max: Optional[float] = None
    yield_strength_mpa_min: Optional[float] = None
    elongation_pct_min: Optional[float] = None
    density_g_cm3: Optional[float] = None
    cost_eur_per_kg: Optional[float] = None
    supplier_id: Optional[UUID] = None

# ── Packaging Specs ───────────────────────────────────────────────────────────

class PackagingCreate(BaseModel):
    customer_id: Optional[UUID] = None
    container_type: str = Field(..., max_length=30)
    container_code: Optional[str] = None
    container_dimensions: Optional[str] = None
    parts_per_layer: int
    layers_per_container: int
    stackability: bool = True
    max_stack_height: Optional[int] = None
    tare_weight_kg: Optional[float] = None
    gross_weight_kg: Optional[float] = None
    label_type: Optional[str] = None
    odette_label_code: Optional[str] = None
    galia_label_code: Optional[str] = None
    packing_diagram_url: Optional[str] = None
    instructions: Optional[str] = None
    is_default: bool = False

# ── Die Production Map ────────────────────────────────────────────────────────

class DieMapCreate(BaseModel):
    die_id: UUID
    cavities: int
    cavities_description: Optional[str] = None
    strokes_per_minute_target: Optional[int] = None
    pitch_mm: Optional[float] = None
    parts_per_stroke: int = 1
    is_primary: bool = False
    valid_from: Optional[date] = None
    valid_to: Optional[date] = None

# ═══════════════════════════════════════════════════════════════════════════════
# CUSTOMERS
# ═══════════════════════════════════════════════════════════════════════════════

_CUSTOMER_UPDATE_FIELDS = {
    "customer_name", "trade_name", "tax_id", "country", "city", "address",
    "postal_code", "contact_name", "contact_email", "contact_phone",
    "delivery_terms", "default_currency", "payment_terms_days",
    "odette_code", "duns_number", "edi_enabled", "customer_type",
    "customer_tier", "is_active_supplier",
}

@router.get("/customers")
@catch_api_errors
def list_customers(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    search: Optional[str] = None,
    customer_type: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar clientes con paginación y filtros (RLS por company_id)."""
    conditions = ["c.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "c.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if search:
        conditions.append("(c.customer_code LIKE ? OR c.customer_name LIKE ? OR c.odette_code LIKE ?)")
        params.extend([f"%{search}%"] * 3)
    if customer_type:
        conditions.append("c.customer_type = ?")
        params.append(customer_type)

    where = " AND ".join(conditions)
    total = db.execute_scalar(f"SELECT COUNT(*) FROM engineering.customers c WHERE {where}", params)

    offset = (page - 1) * page_size
    sql = f"""
        SELECT c.id, c.customer_code, c.customer_name, c.trade_name,
               c.country, c.customer_type, c.customer_tier,
               c.odette_code, c.edi_enabled, c.is_active_supplier,
               c.company_id, c.created_at, c.modified_at,
               (SELECT COUNT(*) FROM engineering.products p
                WHERE p.customer_id = c.id AND p.is_active = 1) AS products_count
        FROM engineering.customers c
        WHERE {where}
        ORDER BY c.customer_code
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    items = db.execute_query(sql, params)
    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/customers/{customer_id}")
@catch_api_errors
def get_customer(customer_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "p.")
    f"""Detalle de un cliente con productos asociados."""
    row = db.execute_query(
        """SELECT id, customer_code, customer_name, trade_name, tax_id, country, city, address,
               postal_code, contact_name, contact_email, contact_phone, delivery_terms,
               default_currency, payment_terms_days, odette_code, duns_number, edi_enabled,
               customer_type, customer_tier, is_active_supplier, created_at, created_by,
               modified_at, modified_by, is_active, company_id
        FROM engineering.customers WHERE id = ? AND is_active = 1""", [str(customer_id)]
    )
    if not row:
        raise HTTPException(404, "Cliente no encontrado")
    customer = row[0]

    rls_sql_p, rls_params_p = rls_company_filter(current_user, "p.")
    products = db.execute_query(
        f"""SELECT p.id, p.internal_code, p.customer_part_number, p.name, p.status, p.product_family
           FROM engineering.products p
           WHERE p.customer_id = ? AND p.is_active = 1
           AND {rls_sql_p}
           ORDER BY p.internal_code""",
        [str(customer_id)] + rls_params_p,
    )
    customer["products"] = products
    return customer

@router.post("/customers", status_code=201)
@catch_api_errors
def create_customer(data: CustomerCreate, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Crear un nuevo cliente."""
    new_id = str(uuid4())
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, customer_code NVARCHAR(50));
        INSERT INTO engineering.customers (
            id, customer_code, customer_name, trade_name, tax_id,
            country, city, address, postal_code,
            contact_name, contact_email, contact_phone,
            delivery_terms, default_currency, payment_terms_days,
            odette_code, duns_number, edi_enabled,
            customer_type, customer_tier, is_active_supplier,
            company_id, created_by
        ) OUTPUT INSERTED.id, INSERTED.customer_code INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, customer_code FROM @tmp;
    """
    params = [
        new_id, data.customer_code, data.customer_name, data.trade_name, data.tax_id,
        data.country, data.city, data.address, data.postal_code,
        data.contact_name, data.contact_email, data.contact_phone,
        data.delivery_terms, data.default_currency, data.payment_terms_days,
        data.odette_code, data.duns_number, data.edi_enabled,
        data.customer_type, data.customer_tier, data.is_active_supplier,
        current_user["company_id"], current_user.get("staff_id"),
    ]
    result = db.execute_query(sql, params)
    return result[0] if result else {"id": new_id}

@router.put("/customers/{customer_id}", dependencies=[Depends(require_security_level(3))])
@catch_api_errors
def update_customer(customer_id: UUID, data: CustomerUpdate, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Actualizar un cliente existente."""
    sets, params = [], []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _CUSTOMER_UPDATE_FIELDS:
            continue
        sets.append(f"{field} = ?")
        params.append(value)
    if not sets:
        raise HTTPException(400, "No hay campos para actualizar")
    sets.append("modified_at = SYSDATETIME()")
    sets.append("modified_by = ?")
    params.append(current_user.get("staff_id"))
    params.append(str(customer_id))
    affected = db.execute_non_query(
        f"UPDATE engineering.customers SET {', '.join(sets)} WHERE id = ? AND is_active = 1", params
    )
    if affected == 0:
        raise HTTPException(404, "Cliente no encontrado")
    return {"updated": True, "id": str(customer_id)}

@router.delete("/customers/{customer_id}", dependencies=[Depends(require_security_level(4))])
@catch_api_errors
def deactivate_customer(customer_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Soft-delete de un cliente."""
    affected = db.execute_non_query(
        "UPDATE engineering.customers SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ? WHERE id = ? AND is_active = 1",
        [current_user.get("staff_id"), str(customer_id)],
    )
    if affected == 0:
        raise HTTPException(404, "Cliente no encontrado")
    return {"deactivated": True}

# ═══════════════════════════════════════════════════════════════════════════════
# PRODUCTS
# ═══════════════════════════════════════════════════════════════════════════════

_PRODUCT_UPDATE_FIELDS = {
    "name", "description", "project_code", "customer_id",
    "product_family", "product_type", "status", "image_url",
}

@router.get("/")
@catch_api_errors
def list_products(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    search: Optional[str] = None,
    status: Optional[str] = None,
    customer_id: Optional[UUID] = None,
    product_family: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar productos con paginación y filtros."""
    conditions = ["p.is_active = 1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "p.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if search:
        conditions.append("(p.internal_code LIKE ? OR p.customer_part_number LIKE ? OR p.name LIKE ?)")
        params.extend([f"%{search}%"] * 3)
    if status:
        conditions.append("p.status = ?")
        params.append(status)
    if customer_id:
        conditions.append("p.customer_id = ?")
        params.append(str(customer_id))
    if product_family:
        conditions.append("p.product_family = ?")
        params.append(product_family)

    where = " AND ".join(conditions)
    total = db.execute_scalar(f"SELECT COUNT(*) FROM engineering.products p WHERE {where}", params)

    offset = (page - 1) * page_size
    sql = f"""
        SELECT p.id, p.internal_code, p.customer_part_number, p.drawing_number,
               p.name, p.product_family, p.product_type, p.status, p.image_url,
               p.company_id, p.project_code,
               c.customer_code, c.customer_name,
               co.name AS company_name,
               (SELECT COUNT(*) FROM engineering.product_versions pv
                WHERE pv.product_id = p.id AND pv.is_active = 1) AS versions_count,
               (SELECT COUNT(*) FROM engineering.die_production_map dm
                WHERE dm.product_id = p.id AND dm.is_active = 1) AS dies_count,
               (SELECT STRING_AGG(d.die_number, ', ')
                FROM engineering.die_production_map dm2
                JOIN engineering.dies d ON d.id = dm2.die_id
                WHERE dm2.product_id = p.id AND dm2.is_active = 1
               ) AS die_numbers,
               (SELECT STRING_AGG(CAST(d.id AS VARCHAR(36)), ',')
                FROM engineering.die_production_map dm3
                JOIN engineering.dies d ON d.id = dm3.die_id
                WHERE dm3.product_id = p.id AND dm3.is_active = 1
               ) AS die_ids,
               (SELECT TOP 1 pv2.change_level
                FROM engineering.product_versions pv2
                WHERE pv2.product_id = p.id AND pv2.is_active = 1
                ORDER BY pv2.created_at DESC
               ) AS current_change_level,
               p.created_at, p.modified_at
        FROM engineering.products p
        JOIN engineering.customers c ON c.id = p.customer_id
        LEFT JOIN box00_adn.companies co ON co.id = p.company_id
        WHERE {where}
        ORDER BY p.internal_code
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    items = db.execute_query(sql, params)
    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/families")
@catch_api_errors
def list_product_families(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """List distinct product families from existing products."""
    # RLS: filtra familias por company_id del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        f"""SELECT DISTINCT product_family FROM engineering.products
            WHERE product_family IS NOT NULL AND product_family != ''
              AND is_active = 1 AND {rls_sql}
            ORDER BY product_family""",
        rls_params,
    )
    return [r["product_family"] for r in rows]


@router.get("/projects")
@catch_api_errors
def list_product_projects(db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """List projects available for product assignment."""
    # RLS: filtra proyectos por company_id del usuario
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        f"""SELECT id, project_code, project_name AS description
            FROM commercial.projects
            WHERE is_active = 1 AND {rls_sql}
            ORDER BY project_code""",
        rls_params,
    )
    return rows


@router.get("/{product_id}")
@catch_api_errors
def get_product(product_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Ficha de Vida del producto — detalle completo con versiones, material, packaging, troqueles."""
    # RLS: company_id filter aplicado en la query base del producto.
    # Las sub-queries filtran por product_id (ya validado company_id en la base).
    rls_sql, rls_params = rls_company_filter(current_user, "p.")
    # Producto base + cliente (con RLS)
    row = db.execute_query(
        f"""SELECT p.*, c.customer_code, c.customer_name, c.odette_code AS customer_odette
            FROM engineering.products p
            JOIN engineering.customers c ON c.id = p.customer_id
            WHERE p.id = ? AND p.is_active = 1 AND {rls_sql}""",
        [str(product_id), *rls_params],
    )
    if not row:
        raise HTTPException(404, "Producto no encontrado")
    product = row[0]

    # Versiones (más reciente primero) — product_id ya validado por RLS arriba
    product["versions"] = db.execute_query(
        """SELECT pv.id, pv.change_level, pv.version_number, pv.is_current,
                  pv.valid_from, pv.valid_to, pv.drawing_url, pv.cad_file_url,
                  pv.weight_net_gr, pv.weight_gross_gr, pv.approval_status,
                  pv.ecn_number, pv.change_reason, pv.created_at
           FROM engineering.product_versions pv
           WHERE pv.product_id = ? AND pv.is_active = 1
           ORDER BY pv.version_number DESC""",
        [str(product_id)],
    )

    # Materia prima de la versión current
    product["raw_material"] = db.execute_query(
        """SELECT rm.*
           FROM engineering.raw_materials rm
           JOIN engineering.product_versions pv ON pv.id = rm.product_version_id
           WHERE pv.product_id = ? AND pv.is_current = 1 AND pv.is_active = 1 AND rm.is_active = 1""",
        [str(product_id)],
    )

    # Packaging specs
    product["packaging"] = db.execute_query(
        """SELECT ps.*, c2.customer_code AS packaging_customer_code
           FROM engineering.packaging_specs ps
           LEFT JOIN engineering.customers c2 ON c2.id = ps.customer_id
           WHERE ps.product_id = ? AND ps.is_active = 1
           ORDER BY ps.is_default DESC, c2.customer_code""",
        [str(product_id)],
    )

    # Die production map
    product["dies"] = db.execute_query(
        """SELECT dm.id, dm.die_id, d.die_number, d.status AS die_status,
                  dm.cavities, dm.parts_per_stroke, dm.strokes_per_minute_target,
                  dm.pitch_mm, dm.is_primary, dm.valid_from, dm.valid_to
           FROM engineering.die_production_map dm
           JOIN engineering.dies d ON d.id = dm.die_id
           WHERE dm.product_id = ? AND dm.is_active = 1
           ORDER BY dm.is_primary DESC, d.die_number""",
        [str(product_id)],
    )

    # Customer product history (lifecycle events)
    product["history"] = db.execute_query(
        """SELECT cph.id, cph.event_type, cph.event_date, cph.description,
                  cph.reference_number, cph.performed_by_name
           FROM engineering.customer_product_history cph
           WHERE cph.product_id = ? AND cph.is_active = 1
           ORDER BY cph.event_date DESC""",
        [str(product_id)],
    )

    return product

@router.get("/{product_id}/timeline")
@catch_api_errors
def product_timeline(
    product_id: UUID,
    as_of: Optional[str] = Query(None, description="Fecha ISO para time-travel (YYYY-MM-DD)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Time-travel: ver estado del producto en una fecha pasada (Temporal Tables)."""
    if not as_of:
        raise HTTPException(400, "Parámetro 'as_of' requerido (formato: YYYY-MM-DD)")
    # RLS: company_id filter (sin alias, engineering.products directo en FOR SYSTEM_TIME)
    rls_sql, rls_params = rls_company_filter(current_user, "")

    row = db.execute_query(
        f"""SELECT id, internal_code, customer_part_number, drawing_number, name, description,
               project_code, customer_id, product_family, product_type, status, image_url,
               created_at, created_by, modified_at, modified_by, is_active,
               primary_material_id, primary_material_spec, primary_material_thickness_mm,
               primary_material_width_mm, primary_material_supplier_id, primary_material_norm,
               confidentiality_level, company_id
            FROM engineering.products
            FOR SYSTEM_TIME AS OF ?
            WHERE id = ? AND {rls_sql}""",
        [as_of + "T23:59:59", str(product_id), *rls_params],
    )
    if not row:
        raise HTTPException(404, f"Producto no encontrado a fecha {as_of}")

    product = row[0]
    product["as_of"] = as_of
    product["note"] = "Snapshot temporal — datos históricos, no editables"
    return product

@router.post("/extract-from-drawing")
@catch_api_errors
async def extract_from_drawing(
    file: UploadFile = File(...),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Extract product metadata from a drawing file (PDF, DXF, STEP, image).

    Parses title blocks, headers, and text to auto-fill product creation fields.
    Returns suggested field values that the frontend can use to pre-populate the form.
    """
    ext = os.path.splitext(file.filename or "")[1].lower()
    allowed = {".pdf", ".dxf", ".dwg", ".step", ".stp", ".jpg", ".jpeg", ".png", ".tiff", ".bmp"}
    if ext not in allowed:
        raise HTTPException(400, f"Formato no soportado: {ext}. Permitidos: {', '.join(sorted(allowed))}")

    with tempfile.NamedTemporaryFile(delete=False, suffix=ext) as tmp:
        content = await file.read()
        tmp.write(content)
        tmp_path = tmp.name

    extracted: dict = {"source_file": file.filename, "fields": {}}

    try:
        text = ""
        image_b64 = ""

        if ext == ".pdf":
            try:
                import fitz  # PyMuPDF
                doc = fitz.open(tmp_path)
                for page in doc:
                    text += page.get_text() + "\n"
                doc.close()
            except (ImportError, ValueError, TypeError, KeyError):
                logger.debug("PDF extraction: data/library error")
            except Exception as e:
                logger.exception("PDF extraction: unexpected error")

        elif ext in (".step", ".stp"):
            try:
                with open(tmp_path, "r", encoding="utf-8", errors="ignore") as f:
                    for line in f:
                        if line.startswith("FILE_NAME") or line.startswith("PRODUCT_DEFINITION"):
                            text += line + "\n"
                        if len(text) > 5000:
                            break
            except (IOError, OSError, ValueError, TypeError):
                logger.debug("STEP parsing: file read/encoding error")
            except Exception as e:
                logger.exception("STEP parsing: unexpected error")

        elif ext == ".dxf":
            try:
                with open(tmp_path, "r", encoding="utf-8", errors="ignore") as f:
                    dxf_text = f.read(50000)
                text = dxf_text
            except (IOError, OSError, ValueError, TypeError):
                logger.debug("DXF parsing: file read/encoding error")
            except Exception as e:
                logger.exception("DXF parsing: unexpected error")

        elif ext in (".jpg", ".jpeg", ".png", ".tiff", ".bmp"):
            # For images: try OCR first, then try vision model
            try:
                import pytesseract
                from PIL import Image
                img = Image.open(tmp_path)
                text = pytesseract.image_to_string(img, lang="spa+eng")
            except (ImportError, ValueError, TypeError, KeyError):
                logger.debug("OCR extraction: library/image format error")
            except Exception as e:
                logger.exception("OCR extraction: unexpected error")
            # Prepare base64 for vision model
            try:
                import base64
                with open(tmp_path, "rb") as img_f:
                    image_b64 = base64.b64encode(img_f.read()).decode("utf-8")
            except (IOError, OSError, ValueError, TypeError):
                logger.debug("base64 encoding: file read/encoding error")
            except Exception as e:
                logger.debug("base64 encoding: unexpected error, skipping image encoding")

        # --- IA Local analysis (Ollama) ---
        fields = {}
        ai_used = False

        # If we have an image, try vision model first
        if image_b64:
            try:
                fields = await _extract_with_vision(image_b64, file.filename or "")
                ai_used = bool(fields)
            except (httpx.ConnectError, httpx.HTTPError, KeyError, TypeError, ValueError) as e:
                logger.debug("Vision extraction data error: %s", str(e))
            except Exception as e:
                logger.warning("Vision extraction failed: %s", e)

        # If we have text, try text AI model
        if text and not ai_used:
            try:
                fields = await _extract_with_ollama(text, file.filename or "")
                ai_used = bool(fields)
            except (httpx.ConnectError, httpx.HTTPError, KeyError, TypeError, ValueError) as e:
                logger.debug("Ollama text extraction data error: %s", str(e))
            except Exception as e:
                logger.warning("Ollama text extraction failed: %s", e)

        # Fallback: regex-based extraction
        if not ai_used:
            fields = _parse_drawing_text(text, file.filename or "")

        extracted["fields"] = fields
        extracted["ai_used"] = ai_used
        extracted["raw_text_preview"] = text[:2000] if text else ""

        # Try to match customer from extracted text
        customer_hint = fields.get("customer_hint") or fields.get("customer_name_hint")
        if customer_hint:
            cust = db.execute_query(
                "SELECT TOP 1 id, customer_code, customer_name FROM engineering.customers WHERE customer_name LIKE ? OR customer_code LIKE ?",
                [f"%{customer_hint}%", f"%{customer_hint}%"],
            )
            if cust:
                row = cust[0] if isinstance(cust, list) else cust
                fields["customer_id"] = str(row["id"])
                fields["customer_name"] = row["customer_name"]

        # Try to match die from text
        die_hint = fields.get("die_hint") or fields.get("die_number")
        if die_hint:
            die = db.execute_query(
                "SELECT TOP 1 id, die_number, project_title FROM engineering.dies WHERE die_number LIKE ?",
                [f"%{die_hint}%"],
            )
            if die:
                row = die[0] if isinstance(die, list) else die
                fields["die_id"] = str(row["id"])
                fields["die_number"] = row["die_number"]
                fields["die_title"] = row.get("project_title")

    finally:
        try:
            os.remove(tmp_path)
        except OSError:
            pass

    return extracted


OLLAMA_BASE = "http://127.0.0.1:11434"

@catch_api_errors
async def _extract_with_ollama(text: str, filename: str) -> dict:
    """Use local Ollama AI to extract product metadata from drawing text."""
    import httpx

    # Truncate to avoid exceeding context
    text_truncated = text[:4000]

    prompt = f"""Eres un experto en planos técnicos de estampación y troquelería.
Analiza el siguiente texto extraído de un plano técnico (archivo: {filename}) y extrae los campos que encuentres.

TEXTO DEL PLANO:
---
{text_truncated}
---

Responde SOLO con un JSON válido con estos campos (omite los que no encuentres):
{{
  "internal_code": "código interno de la pieza (REF, PART, código alfanumérico)",
  "customer_part_number": "referencia del cliente o drawing number",
  "name": "nombre/denominación de la pieza",
  "material_hint": "material (ej: DC04, AISI 304, St37-2)",
  "customer_hint": "nombre del cliente",
  "project_code": "código de proyecto",
  "die_hint": "número de troquel si aparece (M-NNNN o C-NNNN)",
  "product_family": "familia (connector, clip, shield, terminal, bracket, housing, spring, contact)",
  "product_type": "tipo (stamped, machined, assembled, injection)"
}}

JSON:"""

    try:
        async with httpx.AsyncClient(timeout=60) as client:
            resp = await client.post(f"{OLLAMA_BASE}/api/chat", json={
                "model": "paverbd-experts:7b",
                "messages": [{"role": "user", "content": prompt}],
                "stream": False,
                "options": {"temperature": 0.1, "num_predict": 512},
            })
            if resp.status_code != 200:
                # Fallback to qwen
                resp = await client.post(f"{OLLAMA_BASE}/api/chat", json={
                    "model": "qwen2.5-coder:7b",
                    "messages": [{"role": "user", "content": prompt}],
                    "stream": False,
                    "options": {"temperature": 0.1, "num_predict": 512},
                })
            if resp.status_code == 200:
                content = resp.json().get("message", {}).get("content", "")
                return _parse_ai_json(content)
    except (httpx.ConnectError, httpx.HTTPError, KeyError, TypeError, ValueError, IndexError) as e:
        logger.debug("Ollama call data error: %s", str(e))
    except Exception as e:
        logger.warning("Ollama call failed: %s", e)
    return {}


@catch_api_errors
async def _extract_with_vision(image_b64: str, filename: str) -> dict:
    """Use Ollama vision model to extract product metadata from drawing image."""
    import httpx

    prompt = f"""Analyze this technical drawing image (file: {filename}).
Extract product metadata and respond ONLY with valid JSON:
{{
  "internal_code": "part reference code",
  "customer_part_number": "customer reference or drawing number",
  "name": "part name/description",
  "material_hint": "material specification",
  "customer_hint": "customer name if visible",
  "die_hint": "die number if visible (M-NNNN or C-NNNN)",
  "product_family": "family (connector, clip, shield, terminal, bracket, housing, spring, contact)",
  "product_type": "type (stamped, machined, assembled)"
}}
Omit fields not found. JSON:"""

    try:
        async with httpx.AsyncClient(timeout=180) as client:
            resp = await client.post(f"{OLLAMA_BASE}/api/chat", json={
                "model": "llama3.2-vision:latest",
                "messages": [{"role": "user", "content": prompt, "images": [image_b64]}],
                "stream": False,
                "options": {"temperature": 0.1, "num_predict": 512},
            })
            if resp.status_code == 200:
                content = resp.json().get("message", {}).get("content", "")
                return _parse_ai_json(content)
    except (httpx.ConnectError, httpx.HTTPError, KeyError, TypeError, ValueError, IndexError) as e:
        logger.debug("Vision model call data error: %s", str(e))
    except Exception as e:
        logger.warning("Vision model call failed: %s", e)
    return {}


@catch_api_errors
def _parse_ai_json(content: str) -> dict:
    """Extract JSON from AI response (handles markdown code blocks)."""
    import json as json_mod
    # Strip markdown code fences
    content = content.strip()
    if content.startswith("```"):
        lines = content.split("\n")
        lines = [l for l in lines if not l.strip().startswith("```")]
        content = "\n".join(lines)
    # Find JSON object
    start = content.find("{")
    end = content.rfind("}") + 1
    if start >= 0 and end > start:
        try:
            data = json_mod.loads(content[start:end])
            # Only keep non-empty string values
            return {k: v for k, v in data.items() if isinstance(v, str) and v.strip()}
        except json_mod.JSONDecodeError:
            pass
    return {}


@catch_api_errors
def _parse_drawing_text(text: str, filename: str) -> dict:
    """Parse drawing text/filename for product metadata patterns."""
    fields: dict = {}
    text_upper = text.upper()

    # Part number patterns: REF-xxx, PART-xxx, Pieza:, Nr., N°, etc.
    for pattern in [
        r"(?:REF|PART|PIEZA|REFERENCIA|N[°ºr]\.?\s*)[:\s-]*([A-Z0-9][\w\-\.]{2,20})",
        r"(?:INTERNAL\s*CODE|CÓDIGO\s*INTERNO)[:\s-]*([A-Z0-9][\w\-\.]{2,20})",
    ]:
        m = re.search(pattern, text_upper)
        if m:
            fields["internal_code"] = m.group(1).strip()
            break

    # Customer part number
    for pattern in [
        r"(?:CUSTOMER\s*(?:PART|REF)|REF\.?\s*CLIENTE|DRAWING\s*N[°ºr]?)[:\s-]*([A-Z0-9][\w\-\.]{2,30})",
    ]:
        m = re.search(pattern, text_upper)
        if m:
            fields["customer_part_number"] = m.group(1).strip()
            break

    # Product name / description
    for pattern in [
        r"(?:DENOMINACIÓN|DENOMINACION|DESIGNATION|DESCRIPTION|NOMBRE|PIEZA)[:\s-]*([^\n]{5,60})",
    ]:
        m = re.search(pattern, text, re.IGNORECASE)
        if m:
            fields["name"] = m.group(1).strip()
            break

    # Material
    for pattern in [
        r"(?:MATERIAL|MATERIA\s*PRIMA|MAT\.?)[:\s-]*([A-Z0-9][\w\-\.\s/]{2,40})",
    ]:
        m = re.search(pattern, text_upper)
        if m:
            val = m.group(1).strip()
            if len(val) > 3:
                fields["material_hint"] = val
            break

    # Customer name
    for pattern in [
        r"(?:CLIENTE|CUSTOMER|CLIENT)[:\s-]*([^\n]{3,40})",
    ]:
        m = re.search(pattern, text, re.IGNORECASE)
        if m:
            fields["customer_hint"] = m.group(1).strip()
            break

    # Project code
    for pattern in [
        r"(?:PROJECT|PROYECTO|PROJECTE|PRJ)[:\s-]*([A-Z0-9][\w\-]{2,20})",
    ]:
        m = re.search(pattern, text_upper)
        if m:
            fields["project_code"] = m.group(1).strip()
            break

    # Try filename as fallback for part number
    if "internal_code" not in fields and filename:
        name_no_ext = os.path.splitext(filename)[0]
        # Clean common prefixes
        clean = re.sub(r"^(plano|drawing|pieza|part)[_\-\s]*", "", name_no_ext, flags=re.IGNORECASE)
        if clean and len(clean) >= 3:
            fields["internal_code"] = clean[:30]

    return fields


@router.post("/", status_code=201)
@catch_api_errors
def create_product(data: ProductCreate, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Crear un nuevo producto. El trigger auto-asigna drawing_number si no se provee."""
    new_id = str(uuid4())
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, internal_code NVARCHAR(100), drawing_number NVARCHAR(100));
        INSERT INTO engineering.products (
            id, internal_code, customer_part_number, drawing_number,
            name, description, project_code, customer_id,
            product_family, product_type, image_url,
            company_id, created_by
        ) OUTPUT INSERTED.id, INSERTED.internal_code, INSERTED.drawing_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, internal_code, drawing_number FROM @tmp;
    """
    params = [
        new_id, data.internal_code, data.customer_part_number, data.drawing_number,
        data.name, data.description, data.project_code, str(data.customer_id),
        data.product_family, data.product_type, data.image_url,
        current_user["company_id"], current_user.get("staff_id"),
    ]
    result = db.execute_query(sql, params)
    return result[0] if result else {"id": new_id}

@router.put("/{product_id}", dependencies=[Depends(require_security_level(3))])
@catch_api_errors
def update_product(product_id: UUID, data: ProductUpdate, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Actualizar un producto (temporal: el estado anterior se archiva automáticamente)."""
    sets, params = [], []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _PRODUCT_UPDATE_FIELDS:
            continue
        if field == "customer_id" and value is not None:
            value = str(value)
        sets.append(f"{field} = ?")
        params.append(value)
    if not sets:
        raise HTTPException(400, "No hay campos para actualizar")
    sets.append("modified_at = SYSDATETIME()")
    sets.append("modified_by = ?")
    params.append(current_user.get("staff_id"))
    params.append(str(product_id))
    affected = db.execute_non_query(
        f"UPDATE engineering.products SET {', '.join(sets)} WHERE id = ? AND is_active = 1", params
    )
    if affected == 0:
        raise HTTPException(404, "Producto no encontrado")
    return {"updated": True, "id": str(product_id)}

@router.delete("/{product_id}", dependencies=[Depends(require_security_level(4))])
@catch_api_errors
def deactivate_product(product_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Soft-delete de un producto."""
    affected = db.execute_non_query(
        "UPDATE engineering.products SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ? WHERE id = ? AND is_active = 1",
        [current_user.get("staff_id"), str(product_id)],
    )
    if affected == 0:
        raise HTTPException(404, "Producto no encontrado")
    return {"deactivated": True}

# ═══════════════════════════════════════════════════════════════════════════════
# PRODUCT VERSIONS
# ═══════════════════════════════════════════════════════════════════════════════

_VERSION_UPDATE_FIELDS = {
    "valid_to", "drawing_url", "cad_file_url", "spec_sheet_url",
    "weight_net_gr", "weight_gross_gr", "tolerances_json",
    "approval_status", "change_reason", "ecn_number", "is_current",
    "change_origin", "die_impact_notes", "price_impact_notes",
    "die_cost_delta_eur", "piece_price_delta_eur",
}

@router.get("/{product_id}/versions")
@catch_api_errors
def list_versions(
    product_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "pv.")
    f"""Listar versiones de un producto con paginacion."""
    pid = str(product_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.product_versions WHERE product_id = ? AND is_active = 1",
        [pid],
    ) or 0
    items = db.execute_query(
        f"""SELECT pv.*, rm.material_norm, rm.thickness_mm, rm.width_mm, rm.coating
           FROM engineering.product_versions pv
           LEFT JOIN engineering.raw_materials rm ON rm.product_version_id = pv.id AND rm.is_active = 1
           WHERE pv.product_id = ? AND pv.is_active = 1
           AND {rls_sql}
           ORDER BY pv.version_number DESC
           {pagination.sql_clause}""",
        [pid],
    )
    return paginated_response(items, total, pagination)


@router.get("/{product_id}/levels-complete")
@catch_api_errors
def get_levels_complete(
    product_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener todos los niveles de una pieza con info completa:
    versión + material + cotización + troquel + impacto."""
    rls_sql, _ = rls_company_filter(current_user, "lc.")
    items = db.execute_query(
        f"""SELECT lc.*
           FROM engineering.v_product_level_complete lc
           WHERE lc.product_id = ?
           AND {rls_sql}
           ORDER BY lc.version_number DESC""",
        [str(product_id)],
    )
    return {"items": items, "total": len(items)}


@router.post("/{product_id}/versions", status_code=201)
@catch_api_errors
def create_version(product_id: UUID, data: VersionCreate, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Crear nueva versión de producto. Trigger auto-desactiva versiones current previas."""
    # Obtener siguiente version_number
    max_ver = db.execute_scalar(
        "SELECT ISNULL(MAX(version_number), 0) FROM engineering.product_versions WHERE product_id = ?",
        [str(product_id)],
    )
    new_ver = int(max_ver) + 1
    new_id = str(uuid4())

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, version_number INT, is_current BIT);
        INSERT INTO engineering.product_versions (
            id, product_id, change_level, version_number,
            valid_from, valid_to, is_current,
            drawing_url, cad_file_url, spec_sheet_url,
            weight_net_gr, weight_gross_gr, tolerances_json,
            approval_status, change_reason, ecn_number,
            change_origin, die_impact_notes, price_impact_notes,
            die_cost_delta_eur, piece_price_delta_eur,
            created_by
        ) OUTPUT INSERTED.id, INSERTED.version_number, INSERTED.is_current INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id, version_number, is_current FROM @tmp;
    """
    params = [
        new_id, str(product_id), data.change_level, new_ver,
        str(data.valid_from), str(data.valid_to) if data.valid_to else None,
        data.drawing_url, data.cad_file_url, data.spec_sheet_url,
        data.weight_net_gr, data.weight_gross_gr, data.tolerances_json,
        data.approval_status, data.change_reason, data.ecn_number,
        data.change_origin, data.die_impact_notes, data.price_impact_notes,
        data.die_cost_delta_eur, data.piece_price_delta_eur,
        current_user.get("staff_id"),
    ]
    result = db.execute_query(sql, params)
    return result[0] if result else {"id": new_id, "version_number": new_ver}

@router.put("/{product_id}/versions/{version_id}", dependencies=[Depends(require_security_level(3))])
@catch_api_errors
def update_version(product_id: UUID, version_id: UUID, data: VersionUpdate, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Actualizar versión. Si is_current=True, el trigger desactiva las demás."""
    sets, params = [], []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _VERSION_UPDATE_FIELDS:
            continue
        sets.append(f"{field} = ?")
        params.append(value)
    if not sets:
        raise HTTPException(400, "No hay campos para actualizar")
    sets.append("modified_at = SYSDATETIME()")
    params.extend([str(version_id), str(product_id)])
    affected = db.execute_non_query(
        f"UPDATE engineering.product_versions SET {', '.join(sets)} WHERE id = ? AND product_id = ? AND is_active = 1",
        params,
    )
    if affected == 0:
        raise HTTPException(404, "Versión no encontrada")
    return {"updated": True}

# ═══════════════════════════════════════════════════════════════════════════════
# RAW MATERIALS (1:1 con versión)
# ═══════════════════════════════════════════════════════════════════════════════

@router.get("/{product_id}/versions/{version_id}/material")
@catch_api_errors
def get_raw_material(product_id: UUID, version_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Obtener materia prima de una versión específica."""
    row = db.execute_query(
        f"""SELECT id, product_version_id, material_norm, material_grade, thickness_mm, width_mm,
               coating, coating_weight, yield_strength_mpa, tensile_strength_mpa, elongation_pct,
               hardness_hv, preferred_supplier, supplier_grade_code, cost_eur_per_kg,
               density_kg_m3, created_at, modified_at, is_active, shear_strength_mpa
        FROM engineering.raw_materials WHERE product_version_id = ? AND is_active = 1 AND {rls_sql}""",
        [str(version_id)],
    )
    if not row:
        raise HTTPException(404, "Material no definido para esta versión")
    return row[0]

@router.post("/{product_id}/versions/{version_id}/material", status_code=201)
@catch_api_errors
def set_raw_material(product_id: UUID, version_id: UUID, data: RawMaterialCreate, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Crear/reemplazar materia prima para una versión (relación 1:1)."""
    # Soft-delete anterior si existe
    db.execute_non_query(
        "UPDATE engineering.raw_materials SET is_active = 0 WHERE product_version_id = ? AND is_active = 1",
        [str(version_id)],
    )
    new_id = str(uuid4())
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.raw_materials (
            id, product_version_id, material_norm, material_grade, material_type,
            thickness_mm, width_mm, coil_inner_diameter_mm,
            coating, surface_finish, hardness_spec,
            tensile_strength_mpa_min, tensile_strength_mpa_max,
            yield_strength_mpa_min, elongation_pct_min,
            density_g_cm3, cost_eur_per_kg, supplier_id
        ) OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        new_id, str(version_id), data.material_norm, data.material_grade, data.material_type,
        data.thickness_mm, data.width_mm, data.coil_inner_diameter_mm,
        data.coating, data.surface_finish, data.hardness_spec,
        data.tensile_strength_mpa_min, data.tensile_strength_mpa_max,
        data.yield_strength_mpa_min, data.elongation_pct_min,
        data.density_g_cm3, data.cost_eur_per_kg,
        str(data.supplier_id) if data.supplier_id else None,
    ]
    result = db.execute_query(sql, params)
    return result[0] if result else {"id": new_id}

# ═══════════════════════════════════════════════════════════════════════════════
# PACKAGING SPECS
# ═══════════════════════════════════════════════════════════════════════════════

@router.get("/{product_id}/packaging")
@catch_api_errors
def list_packaging(
    product_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "ps.")
    f"""Listar specs de packaging para un producto con paginacion."""
    pid = str(product_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.packaging_specs WHERE product_id = ? AND is_active = 1",
        [pid],
    ) or 0
    items = db.execute_query(
        f"""SELECT ps.*, c.customer_code, c.customer_name
           FROM engineering.packaging_specs ps
           LEFT JOIN engineering.customers c ON c.id = ps.customer_id
           WHERE ps.product_id = ? AND ps.is_active = 1
           AND {rls_sql}
           ORDER BY ps.is_default DESC, c.customer_code
           {pagination.sql_clause}""",
        [pid],
    )
    return paginated_response(items, total, pagination)

@router.post("/{product_id}/packaging", status_code=201)
@catch_api_errors
def create_packaging(product_id: UUID, data: PackagingCreate, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Crear spec de packaging."""
    total_qty = data.parts_per_layer * data.layers_per_container
    new_id = str(uuid4())
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.packaging_specs (
            id, product_id, customer_id, container_type, container_code,
            container_dimensions, parts_per_layer, layers_per_container, total_qty,
            stackability, max_stack_height, tare_weight_kg, gross_weight_kg,
            label_type, odette_label_code, galia_label_code,
            packing_diagram_url, instructions, is_default
        ) OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        new_id, str(product_id),
        str(data.customer_id) if data.customer_id else None,
        data.container_type, data.container_code, data.container_dimensions,
        data.parts_per_layer, data.layers_per_container, total_qty,
        data.stackability, data.max_stack_height, data.tare_weight_kg, data.gross_weight_kg,
        data.label_type, data.odette_label_code, data.galia_label_code,
        data.packing_diagram_url, data.instructions, data.is_default,
    ]
    result = db.execute_query(sql, params)
    return result[0] if result else {"id": new_id}

@router.delete("/{product_id}/packaging/{packaging_id}", dependencies=[Depends(require_security_level(4))])
@catch_api_errors
def deactivate_packaging(product_id: UUID, packaging_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Soft-delete de una spec de packaging."""
    affected = db.execute_non_query(
        "UPDATE engineering.packaging_specs SET is_active = 0, modified_at = SYSDATETIME() WHERE id = ? AND product_id = ? AND is_active = 1",
        [str(packaging_id), str(product_id)],
    )
    if affected == 0:
        raise HTTPException(404, "Packaging spec no encontrada")
    return {"deactivated": True}

# ═══════════════════════════════════════════════════════════════════════════════
# DIE PRODUCTION MAP
# ═══════════════════════════════════════════════════════════════════════════════

@router.get("/{product_id}/dies")
@catch_api_errors
def list_die_map(
    product_id: UUID,
    pagination: PaginationParams = Depends(get_pagination),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "dm.")
    f"""Listar troqueles asociados a un producto con paginacion."""
    pid = str(product_id)
    total = db.execute_scalar(
        "SELECT COUNT(*) FROM engineering.die_production_map WHERE product_id = ? AND is_active = 1",
        [pid],
    ) or 0
    items = db.execute_query(
        f"""SELECT dm.*, d.die_number, d.status AS die_status,
                  d.current_strokes, d.total_strokes_lifetime
           FROM engineering.die_production_map dm
           JOIN engineering.dies d ON d.id = dm.die_id
           WHERE dm.product_id = ? AND dm.is_active = 1
           AND {rls_sql}
           ORDER BY dm.is_primary DESC, d.die_number
           {pagination.sql_clause}""",
        [pid],
    )
    return paginated_response(items, total, pagination)

@router.post("/{product_id}/dies", status_code=201)
@catch_api_errors
def create_die_map(product_id: UUID, data: DieMapCreate, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Asociar un troquel a un producto."""
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO engineering.die_production_map (
            die_id, product_id, company_id, cavities, cavities_description,
            strokes_per_minute_target, pitch_mm, parts_per_stroke,
            is_primary, valid_from, valid_to, created_by
        ) OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
        SELECT id FROM @tmp;
    """
    params = [
        str(data.die_id), str(product_id), current_user["company_id"],
        data.cavities, data.cavities_description,
        data.strokes_per_minute_target, data.pitch_mm, data.parts_per_stroke,
        data.is_primary,
        str(data.valid_from) if data.valid_from else None,
        str(data.valid_to) if data.valid_to else None,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    if not result:
        raise HTTPException(500, "Error al crear vínculo troquel→producto")
    return result[0]

@router.delete("/{product_id}/dies/{map_id}", dependencies=[Depends(require_security_level(4))])
@catch_api_errors
def deactivate_die_map(product_id: UUID, map_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    """Soft-delete de una asociación troquel→producto."""
    affected = db.execute_non_query(
        "UPDATE engineering.die_production_map SET is_active = 0, modified_at = SYSDATETIME() WHERE id = ? AND product_id = ? AND is_active = 1",
        [str(map_id), str(product_id)],
    )
    if affected == 0:
        raise HTTPException(404, "Asociación troquel-producto no encontrada")
    return {"deactivated": True}

# ═══════════════════════════════════════════════════════════════════════════════
# FICHA DE VIDA — Vista completa (v_product_detail)
# ═══════════════════════════════════════════════════════════════════════════════

@router.get("/{product_id}/ficha-vida")
@catch_api_errors
def ficha_vida(product_id: UUID, db: Database = Depends(get_db), current_user: dict = Depends(get_current_user)):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Ficha de Vida completa desde la vista materializada v_product_detail."""
    row = db.execute_query(
        f"SELECT * FROM engineering.v_product_detail WHERE product_id = ? AND {rls_sql}",
        [str(product_id)] + rls_params,
    )
    if not row:
        raise HTTPException(404, "Producto no encontrado en vista de detalle")
    return row[0]
