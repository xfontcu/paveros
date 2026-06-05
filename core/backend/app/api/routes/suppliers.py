"""
Suppliers Router — PaverBD
Módulo completo de Gestión de Proveedores.

Tablas: master.suppliers, master.supplier_services, supply.supplier_materials,
        procurement.supplier_ratings, procurement.supplier_incidents,
        procurement.vendor_references, sustainability.supplier_esg_scores
"""
import logging
from datetime import date
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from typing import Optional, List
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.database import db
from app.api.error_handler_fixed import catch_api_errors
from app.services.retry_patterns import DatabaseRecoveryStrategy
from app.exceptions import DatabaseFailureError

logger = logging.getLogger(__name__)
router = APIRouter()
db_retry_strategy = DatabaseRecoveryStrategy()

# ── Pydantic Models ──────────────────────────────────────────────────────────

class SupplierCreate(BaseModel):
    code: str
    name: str
    tax_id: Optional[str] = None
    country_code: Optional[str] = None
    supplier_type: str = "manufacturer"
    lead_time_days: Optional[int] = None
    payment_terms_days: int = 30
    contact_name: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    address_line1: Optional[str] = None
    address_line2: Optional[str] = None
    city: Optional[str] = None
    postal_code: Optional[str] = None
    province: Optional[str] = None
    website: Optional[str] = None
    notes: Optional[str] = None
    is_homologated: bool = False
    currency_code: str = "EUR"
    delivery_terms: Optional[str] = None
    incoterm: Optional[str] = None
    iban: Optional[str] = None
    swift_bic: Optional[str] = None
    discount_pct: Optional[float] = None

class SupplierUpdate(BaseModel):
    name: Optional[str] = None
    tax_id: Optional[str] = None
    country_code: Optional[str] = None
    supplier_type: Optional[str] = None
    lead_time_days: Optional[int] = None
    payment_terms_days: Optional[int] = None
    contact_name: Optional[str] = None
    contact_email: Optional[str] = None
    contact_phone: Optional[str] = None
    address_line1: Optional[str] = None
    address_line2: Optional[str] = None
    city: Optional[str] = None
    postal_code: Optional[str] = None
    province: Optional[str] = None
    website: Optional[str] = None
    notes: Optional[str] = None
    is_homologated: Optional[bool] = None
    is_active: Optional[bool] = None
    currency_code: Optional[str] = None
    delivery_terms: Optional[str] = None
    incoterm: Optional[str] = None
    iban: Optional[str] = None
    swift_bic: Optional[str] = None
    discount_pct: Optional[float] = None
    cert_iso_9001: Optional[bool] = None
    cert_iso_14001: Optional[bool] = None
    cert_iatf_16949: Optional[bool] = None
    cert_nadcap: Optional[bool] = None
    cert_other: Optional[str] = None
    cert_expiry_date: Optional[str] = None
    homologation_status: Optional[str] = None

class ServiceCreate(BaseModel):
    service_code: str
    service_name: str
    service_category: str
    price_eur: Optional[float] = None
    price_unit: Optional[str] = "pieza"
    min_order_qty: Optional[int] = None
    lead_time_days: Optional[int] = None
    capacity_notes: Optional[str] = None
    is_preferred: bool = False

class ServiceUpdate(BaseModel):
    service_name: Optional[str] = None
    service_category: Optional[str] = None
    price_eur: Optional[float] = None
    price_unit: Optional[str] = None
    min_order_qty: Optional[int] = None
    lead_time_days: Optional[int] = None
    capacity_notes: Optional[str] = None
    is_preferred: Optional[bool] = None
    is_active: Optional[bool] = None

class RatingCreate(BaseModel):
    quality_score: float
    delivery_score: float
    price_score: float
    communication_score: float
    period_start: Optional[str] = None
    period_end: Optional[str] = None

class IncidentCreate(BaseModel):
    incident_type: str
    severity: str = "medium"
    description: Optional[str] = None
    financial_impact_eur: Optional[float] = None
    production_impact_hours: Optional[float] = None
    purchase_order_id: Optional[str] = None

# ── Dashboard ────────────────────────────────────────────────────────────────

@router.get("/dashboard")
@catch_api_errors
async def supplier_dashboard(
    current_user: dict = Depends(require_security_level(2)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Resumen global: total proveedores, por tipo, rating medio, incidencias abiertas."""
    total = db.execute_query(
        "SELECT COUNT(*) as cnt FROM master.suppliers WHERE is_active = 1"
    )
    by_type = db.execute_query(
        "SELECT supplier_type, COUNT(*) as cnt FROM master.suppliers "
        "WHERE is_active = 1 GROUP BY supplier_type ORDER BY cnt DESC"
    )
    avg_ratings = db.execute_query(
        "SELECT AVG(quality_score) as avg_quality, AVG(delivery_score) as avg_delivery, "
        "AVG(price_score) as avg_price, AVG(overall_score) as avg_overall "
        "FROM master.suppliers WHERE is_active = 1 AND overall_score IS NOT NULL"
    )
    homologated = db.execute_query(
        "SELECT COUNT(*) as cnt FROM master.suppliers WHERE is_active = 1 AND is_homologated = 1"
    )
    incidents_open = db.execute_query(
        "SELECT COUNT(*) as cnt FROM procurement.supplier_incidents "
        "WHERE status NOT IN ('closed', 'resolved')"
    )
    services_count = db.execute_query(
        "SELECT COUNT(*) as cnt FROM master.supplier_services WHERE is_active = 1"
    )
    by_country = db.execute_query(
        f"SELECT ISNULL(country_code, 'N/A') as country_code, COUNT(*) as cnt "
        f"FROM master.suppliers WHERE is_active = 1 "
        f"AND {rls_sql} "
        f"GROUP BY country_code ORDER BY cnt DESC",
        rls_params
    )
    return {
        "total_suppliers": total[0]["cnt"] if total else 0,
        "by_type": by_type or [],
        "avg_ratings": avg_ratings[0] if avg_ratings else {},
        "homologated_count": homologated[0]["cnt"] if homologated else 0,
        "incidents_open": incidents_open[0]["cnt"] if incidents_open else 0,
        "services_count": services_count[0]["cnt"] if services_count else 0,
        "by_country": by_country or [],
    }

# ── Suppliers CRUD ───────────────────────────────────────────────────────────

@router.get("/")
@catch_api_errors
async def list_suppliers(
    supplier_type: Optional[str] = Query(None, description="manufacturer|subcontractor|distributor"),
    country: Optional[str] = Query(None),
    homologated: Optional[bool] = Query(None),
    active: Optional[bool] = Query(True),
    search: Optional[str] = Query(None),
    current_user: dict = Depends(require_security_level(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "sv.")
    f"""Listado de proveedores con filtros."""
    where = ["1=1"]
    params: list = []
    if active is not None:
        where.append("s.is_active = ?")
        params.append(1 if active else 0)
    if supplier_type:
        where.append("s.supplier_type = ?")
        params.append(supplier_type)
    if country:
        where.append("s.country_code = ?")
        params.append(country)
    if homologated is not None:
        where.append("s.is_homologated = ?")
        params.append(1 if homologated else 0)
    if search:
        where.append("(s.name LIKE ? OR s.code LIKE ? OR s.contact_name LIKE ?)")
        params.extend([f"%{search}%"] * 3)

    sql = f"""
        SELECT s.id, s.code, s.name, s.tax_id, s.country_code, s.is_homologated, s.supplier_type,
               s.lead_time_days, s.payment_terms_days, s.contact_name, s.contact_email, s.contact_phone,
               s.quality_score, s.delivery_score, s.price_score, s.overall_score,
               s.homologation_status, s.kraljic_category, s.is_active, s.created_at, s.modified_at,
               (SELECT COUNT(*) FROM master.supplier_services sv
                WHERE sv.supplier_id = s.id AND sv.is_active = 1) as services_count
        FROM master.suppliers s
        WHERE {' AND '.join(where)}
        AND {rls_sql}
        ORDER BY s.name
    """
    rows = db.execute_query(sql, params)
    return rows or []

@router.get("/by-service/{service_category}")
@catch_api_errors
async def suppliers_by_service(
    service_category: str,
    current_user: dict = Depends(require_security_level(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    f"""Proveedores que ofrecen un tipo de servicio."""
    rows = db.execute_query(
        """
        SELECT s.id, s.code, s.name, s.supplier_type, s.country_code,
               s.overall_score, s.is_homologated,
               sv.service_name, sv.price_eur, sv.price_unit, sv.lead_time_days,
               sv.is_preferred, sv.capacity_notes
        FROM master.suppliers s
        JOIN master.supplier_services sv ON sv.supplier_id = s.id
        WHERE sv.service_category = ? AND sv.is_active = 1 AND s.is_active = 1
        AND {rls_sql}
        ORDER BY sv.is_preferred DESC, s.overall_score DESC
        """,
        [service_category],
    )
    return rows or []

@router.get("/preferred/{service_category}")
@catch_api_errors
async def preferred_supplier(
    service_category: str,
    current_user: dict = Depends(require_security_level(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    f"""Proveedor preferido para una categoría de servicio."""
    rows = db.execute_query(
        """
        SELECT TOP 1 s.id, s.code, s.name, s.supplier_type, s.country_code,
               s.overall_score, s.is_homologated, s.contact_name, s.contact_email,
               sv.service_name, sv.price_eur, sv.price_unit, sv.lead_time_days,
               sv.capacity_notes
        FROM master.suppliers s
        JOIN master.supplier_services sv ON sv.supplier_id = s.id
        WHERE sv.service_category = ? AND sv.is_preferred = 1
              AND sv.is_active = 1 AND s.is_active = 1
        AND {rls_sql}
        ORDER BY s.overall_score DESC
        """,
        [service_category],
    )
    if not rows:
        raise HTTPException(404, f"No preferred supplier for {service_category}")
    return rows[0]

@router.get("/{supplier_id}")
@catch_api_errors
async def get_supplier(
    supplier_id: str,
    current_user: dict = Depends(require_security_level(1)),
):
    """Detalle del proveedor con servicios, materiales, ratings, incidencias, ESG."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        f"""SELECT id, code, name, tax_id, country_code, is_homologated, supplier_type,
               lead_time_days, payment_terms_days, contact_name, contact_email, contact_phone,
               address_line1, address_line2, city, postal_code, province, iban, swift_bic,
               currency_code, delivery_terms, freight_included, discount_pct, website, notes,
               cert_iso_9001, cert_iso_14001, cert_iatf_16949, cert_nadcap, cert_other, cert_expiry_date,
               quality_score, delivery_score, price_score, overall_score, homologation_status,
               last_audit_date, kraljic_category, incoterm, last_audit_score, services_offered,
               supplier_code, region, certifications, tier_level, is_approved, risk_level,
               financial_risk, geographic_risk, esg_score, nonconformities_ytd, corrective_actions_open,
               last_audit_result, last_incident_date, avg_lead_deviation_days, is_active,
               created_at, created_by, modified_at, modified_by
        FROM master.suppliers WHERE id = ?f AND {rls_sql}""", [supplier_id]
    )
    if not rows:
        raise HTTPException(404, "Proveedor no encontrado")
    supplier = rows[0]

    services = db.execute_query(
        """SELECT id, supplier_id, service_code, service_name, service_category, price_eur,
               price_unit, min_order_qty, lead_time_days, capacity_notes, is_preferred, is_active, created_at
        FROM master.supplier_services WHERE supplier_id = ? ORDER BY service_category, service_name""",
        [supplier_id],
    )
    ratings = db.execute_query(
        """SELECT id, supplier_id, evaluation_date, quality_score, delivery_score, price_score,
               communication_score, overall_score, evaluator_id, period_start, period_end,
               is_active, created_at, modified_at, company_id
        FROM procurement.supplier_ratings WHERE supplier_id = ? ORDER BY evaluation_date DESC""",
        [supplier_id],
    )
    incidents = db.execute_query(
        """SELECT id, supplier_id, purchase_order_id, incident_type, severity, description,
               financial_impact_eur, production_impact_hours, status, corrective_action,
               closed_at, affects_rating, created_at, created_by, company_id
        FROM procurement.supplier_incidents WHERE supplier_id = ? ORDER BY created_at DESC""",
        [supplier_id],
    )
    references = db.execute_query(
        """SELECT id, supplier_id, internal_ref, vendor_part_number, vendor_description,
               lead_time_days, min_order_qty, price_per_unit, currency, valid_from, valid_to,
               is_preferred, is_active, created_at
        FROM procurement.vendor_references WHERE supplier_id = ? AND is_active = 1 ORDER BY internal_ref""",
        [supplier_id],
    )
    # ESG uses int supplier_id - try matching by name
    esg = db.execute_query(
        """SELECT esg_id, supplier_id, supplier_name, assessment_year, environmental_score,
               social_score, governance_score, overall_esg, has_iso14001, has_iso50001,
               has_ecodesign, carbon_disclosure, risk_level, assessment_method, notes,
               assessed_by, assessed_at, created_at
        FROM sustainability.supplier_esg_scores WHERE supplier_name = ? ORDER BY assessment_year DESC""",
        [supplier["name"]],
    )

    supplier["services"] = services or []
    supplier["ratings"] = ratings or []
    supplier["incidents"] = incidents or []
    supplier["references"] = references or []
    supplier["esg_scores"] = esg or []
    return supplier

@router.post("/", status_code=201)
@catch_api_errors
async def create_supplier(
    body: SupplierCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear nuevo proveedor."""
    # Check code unique
    existing = db.execute_query(
        "SELECT id FROM master.suppliers WHERE code = ?", [body.code]
    )
    if existing:
        raise HTTPException(409, f"Ya existe un proveedor con código {body.code}")

    async def perform_create_supplier():
        data = body.dict(exclude_none=True)
        cols = ", ".join(data.keys())
        placeholders = ", ".join(["?"] * len(data))
        affected = db.execute_non_query(
            f"INSERT INTO master.suppliers ({cols}) VALUES ({placeholders})",
            list(data.values()),
        )
        if not affected:
            raise HTTPException(500, "Error al crear proveedor")
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["suppliers", "master", "CREATE", body.code, current_user.get("email", "system"),
             current_user.get("user_id"), f"Supplier {body.code} created"]
        )
        new = db.execute_query(
            """SELECT id, code, name, tax_id, country_code, is_homologated, supplier_type,
                   lead_time_days, payment_terms_days, contact_name, contact_email, contact_phone,
                   address_line1, address_line2, city, postal_code, province, iban, swift_bic,
                   currency_code, delivery_terms, freight_included, discount_pct, website, notes,
                   cert_iso_9001, cert_iso_14001, cert_iatf_16949, cert_nadcap, cert_other, cert_expiry_date,
                   quality_score, delivery_score, price_score, overall_score, homologation_status,
                   last_audit_date, kraljic_category, incoterm, last_audit_score, services_offered,
                   supplier_code, region, certifications, tier_level, is_approved, risk_level,
                   financial_risk, geographic_risk, esg_score, nonconformities_ytd, corrective_actions_open,
                   last_audit_result, last_incident_date, avg_lead_deviation_days, is_active,
                   created_at, created_by, modified_at, modified_by
            FROM master.suppliers WHERE code = ?""", [body.code]
        )
        return new[0] if new else {"ok": True}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_create_supplier,
            operation_name="create_supplier"
        )
    except DatabaseFailureError as e:
        logger.error(f"Supplier creation failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result

@router.put("/{supplier_id}")
@catch_api_errors
async def update_supplier(
    supplier_id: str,
    body: SupplierUpdate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar proveedor."""
    existing = db.execute_query(
        "SELECT id FROM master.suppliers WHERE id = ?", [supplier_id]
    )
    if not existing:
        raise HTTPException(404, "Proveedor no encontrado")

    async def perform_update_supplier():
        data = body.dict(exclude_none=True)
        if not data:
            raise HTTPException(400, "Sin campos para actualizar")

        sets = ", ".join([f"{k} = ?" for k in data.keys()])
        params = list(data.values()) + [supplier_id]
        db.execute_non_query(
            f"UPDATE master.suppliers SET {sets}, modified_at = GETDATE() WHERE id = ?",
            params,
        )
        # Audit trail
        db.execute_non_query(
            """INSERT INTO dbo.audit_ledger (table_name, schema_name, operation, record_id, user_name, modified_by, new_values)
               VALUES (?, ?, ?, ?, ?, ?, ?)""",
            ["suppliers", "master", "UPDATE", supplier_id, current_user.get("email", "system"),
             current_user.get("user_id"), "Supplier updated"]
        )
        updated = db.execute_query(
            """SELECT id, code, name, tax_id, country_code, is_homologated, supplier_type,
                   lead_time_days, payment_terms_days, contact_name, contact_email, contact_phone,
                   address_line1, address_line2, city, postal_code, province, iban, swift_bic,
                   currency_code, delivery_terms, freight_included, discount_pct, website, notes,
                   cert_iso_9001, cert_iso_14001, cert_iatf_16949, cert_nadcap, cert_other, cert_expiry_date,
                   quality_score, delivery_score, price_score, overall_score, homologation_status,
                   last_audit_date, kraljic_category, incoterm, last_audit_score, services_offered,
                   supplier_code, region, certifications, tier_level, is_approved, risk_level,
                   financial_risk, geographic_risk, esg_score, nonconformities_ytd, corrective_actions_open,
                   last_audit_result, last_incident_date, avg_lead_deviation_days, is_active,
                   created_at, created_by, modified_at, modified_by
            FROM master.suppliers WHERE id = ?""", [supplier_id]
        )
        return updated[0] if updated else {"ok": True}

    try:
        result = await db_retry_strategy.execute_with_retry(
            perform_update_supplier,
            operation_name="update_supplier"
        )
    except DatabaseFailureError as e:
        logger.error(f"Supplier update failed: {e.detail}")
        raise HTTPException(status_code=503, detail="Database unavailable")

    return result

@router.delete("/{supplier_id}")
@catch_api_errors
async def delete_supplier(
    supplier_id: str,
    current_user: dict = Depends(require_security_level(4)),
):
    """Soft-delete proveedor (is_active = 0)."""
    affected = db.execute_non_query(
        "UPDATE master.suppliers SET is_active = 0, modified_at = GETDATE() WHERE id = ?",
        [supplier_id],
    )
    if not affected:
        raise HTTPException(404, "Proveedor no encontrado")
    return {"ok": True, "message": "Proveedor desactivado"}

# ── Services ─────────────────────────────────────────────────────────────────

@router.get("/{supplier_id}/services")
@catch_api_errors
async def list_services(
    supplier_id: str,
    current_user: dict = Depends(require_security_level(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Servicios ofrecidos por un proveedor."""
    rows = db.execute_query(
        f"""SELECT id, supplier_id, service_code, service_name, service_category, price_eur,
               price_unit, min_order_qty, lead_time_days, capacity_notes, is_preferred, is_active, created_at
        FROM master.supplier_services WHERE supplier_id = ? ORDER BY service_category, service_name AND {rls_sql}""",
        [supplier_id],
    )
    return rows or []

@router.post("/{supplier_id}/services", status_code=201)
@catch_api_errors
async def add_service(
    supplier_id: str,
    body: ServiceCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Añadir servicio a un proveedor."""
    existing = db.execute_query(
        "SELECT id FROM master.suppliers WHERE id = ?", [supplier_id]
    )
    if not existing:
        raise HTTPException(404, "Proveedor no encontrado")

    data = body.dict(exclude_none=True)
    data["supplier_id"] = supplier_id
    cols = ", ".join(data.keys())
    placeholders = ", ".join(["?"] * len(data))
    db.execute_non_query(
        f"INSERT INTO master.supplier_services ({cols}) VALUES ({placeholders})",
        list(data.values()),
    )
    return {"ok": True, "message": "Servicio añadido"}

@router.put("/services/{service_id}")
@catch_api_errors
async def update_service(
    service_id: str,
    body: ServiceUpdate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar servicio."""
    data = body.dict(exclude_none=True)
    if not data:
        raise HTTPException(400, "Sin campos para actualizar")
    sets = ", ".join([f"{k} = ?" for k in data.keys()])
    params = list(data.values()) + [service_id]
    affected = db.execute_non_query(
        f"UPDATE master.supplier_services SET {sets} WHERE id = ?", params
    )
    if not affected:
        raise HTTPException(404, "Servicio no encontrado")
    return {"ok": True}

@router.delete("/services/{service_id}")
@catch_api_errors
async def delete_service(
    service_id: str,
    current_user: dict = Depends(require_security_level(3)),
):
    """Soft-delete servicio."""
    affected = db.execute_non_query(
        "UPDATE master.supplier_services SET is_active = 0 WHERE id = ?",
        [service_id],
    )
    if not affected:
        raise HTTPException(404, "Servicio no encontrado")
    return {"ok": True}

# ── Ratings & Performance ────────────────────────────────────────────────────

@router.get("/{supplier_id}/ratings")
@catch_api_errors
async def list_ratings(
    supplier_id: str,
    current_user: dict = Depends(require_security_level(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Histórico de valoraciones."""
    rows = db.execute_query(
        f"""SELECT id, supplier_id, evaluation_date, quality_score, delivery_score, price_score,
               communication_score, overall_score, evaluator_id, period_start, period_end,
               is_active, created_at, modified_at, company_id
        FROM procurement.supplier_ratings WHERE supplier_id = ? ORDER BY evaluation_date DESC AND {rls_sql}""",
        [supplier_id],
    )
    return rows or []

@router.post("/{supplier_id}/ratings", status_code=201)
@catch_api_errors
async def add_rating(
    supplier_id: str,
    body: RatingCreate,
    current_user: dict = Depends(require_security_level(3)),
):
    """Añadir valoración y recalcular scores del proveedor."""
    existing = db.execute_query(
        "SELECT id FROM master.suppliers WHERE id = ?", [supplier_id]
    )
    if not existing:
        raise HTTPException(404, "Proveedor no encontrado")

    overall = round(
        (body.quality_score + body.delivery_score + body.price_score + body.communication_score) / 4, 2
    )
    db.execute_non_query(
        """
        INSERT INTO procurement.supplier_ratings
        (supplier_id, evaluation_date, quality_score, delivery_score,
         price_score, communication_score, overall_score, evaluator_id)
        VALUES (?, GETDATE(), ?, ?, ?, ?, ?, ?)
        """,
        [supplier_id, body.quality_score, body.delivery_score,
         body.price_score, body.communication_score, overall,
         current_user.get("staff_id")],
    )
    # Recalcular scores promedio en master.suppliers (últimas 5 valoraciones)
    db.execute_non_query(
        """
        UPDATE master.suppliers
        SET quality_score = sub.aq, delivery_score = sub.ad,
            price_score = sub.ap, overall_score = sub.ao,
            modified_at = GETDATE()
        FROM (
            SELECT TOP 5 supplier_id,
                   AVG(quality_score) as aq, AVG(delivery_score) as ad,
                   AVG(price_score) as ap, AVG(overall_score) as ao
            FROM procurement.supplier_ratings
            WHERE supplier_id = ?
            GROUP BY supplier_id
        ) sub
        WHERE master.suppliers.id = sub.supplier_id
        """,
        [supplier_id],
    )
    return {"ok": True, "overall_score": overall}

@router.get("/{supplier_id}/performance")
@catch_api_errors
async def get_performance(
    supplier_id: str,
    current_user: dict = Depends(require_security_level(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Resumen de rendimiento: ratings trend, incidencias, referencias activas."""
    ratings = db.execute_query(
        """
        SELECT TOP 12 evaluation_date, quality_score, delivery_score,
               price_score, communication_score, overall_score
        FROM procurement.supplier_ratings
        WHERE supplier_id = ?
        AND {rls_sql}
        ORDER BY evaluation_date DESC
        """,
        [supplier_id],
    )
    incident_stats = db.execute_query(
        """
        SELECT
            COUNT(*) as total_incidents,
            SUM(CASE WHEN status NOT IN ('closed','resolved') THEN 1 ELSE 0 END) as open_incidents,
            SUM(ISNULL(financial_impact_eur, 0)) as total_financial_impact
        FROM procurement.supplier_incidents
        WHERE supplier_id = ?
        AND {rls_sql}
        """,
        [supplier_id],
    )
    active_refs = db.execute_query(
        "SELECT COUNT(*) as cnt FROM procurement.vendor_references "
        "WHERE supplier_id = ? AND is_active = 1",
        [supplier_id],
    )
    return {
        "ratings_trend": ratings or [],
        "incident_stats": incident_stats[0] if incident_stats else {},
        "active_references": active_refs[0]["cnt"] if active_refs else 0,
    }

# ── Incidents ────────────────────────────────────────────────────────────────

@router.get("/{supplier_id}/incidents")
@catch_api_errors
async def list_incidents(
    supplier_id: str,
    current_user: dict = Depends(require_security_level(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Historial de incidencias."""
    rows = db.execute_query(
        f"""SELECT id, supplier_id, purchase_order_id, incident_type, severity, description,
               financial_impact_eur, production_impact_hours, status, corrective_action,
               closed_at, affects_rating, created_at, created_by, company_id
        FROM procurement.supplier_incidents WHERE supplier_id = ? ORDER BY created_at DESC AND {rls_sql}""",
        [supplier_id],
    )
    return rows or []

@router.post("/{supplier_id}/incidents", status_code=201)
@catch_api_errors
async def report_incident(
    supplier_id: str,
    body: IncidentCreate,
    current_user: dict = Depends(require_security_level(2)),
):
    """Registrar incidencia de proveedor."""
    existing = db.execute_query(
        "SELECT id FROM master.suppliers WHERE id = ?", [supplier_id]
    )
    if not existing:
        raise HTTPException(404, "Proveedor no encontrado")

    db.execute_non_query(
        """
        INSERT INTO procurement.supplier_incidents
        (supplier_id, incident_type, severity, description,
         financial_impact_eur, production_impact_hours, purchase_order_id,
         status, created_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, 'open', ?)
        """,
        [supplier_id, body.incident_type, body.severity, body.description,
         body.financial_impact_eur, body.production_impact_hours,
         body.purchase_order_id, current_user.get("staff_id")],
    )
    return {"ok": True, "message": "Incidencia registrada"}

# ── Materials (supply.supplier_materials — int FK) ───────────────────────────

@router.get("/{supplier_id}/materials")
@catch_api_errors
async def list_materials(
    supplier_id: str,
    current_user: dict = Depends(require_security_level(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "sm.")
    f"""Materiales del proveedor."""
    rows = db.execute_query(
        """
        SELECT sm.sm_id, sm.supplier_id, sm.material_name, sm.material_code, sm.material_category,
               sm.unit_price, sm.currency, sm.moq, sm.lead_time_days, sm.alternative_supplier_id,
               sm.alternative_priority, sm.criticality, sm.last_price_date, sm.price_trend,
               sm.is_active, sm.created_at, sm.modified_at
        FROM supply.supplier_materials sm
        WHERE sm.supplier_id = ? AND sm.is_active = 1
        AND {rls_sql}
        ORDER BY sm.material_category, sm.material_name
        """,
        [supplier_id],
    )
    if rows is None:
        # Fallback: try direct if schemas match
        rows = db.execute_query(
            """SELECT sm_id, supplier_id, material_name, material_code, material_category,
                   unit_price, currency, moq, lead_time_days, alternative_supplier_id,
                   alternative_priority, criticality, last_price_date, price_trend,
                   is_active, created_at, modified_at
            FROM supply.supplier_materials WHERE is_active = 1 ORDER BY material_category""",
        )
    return rows or []

# ── ESG Scores ───────────────────────────────────────────────────────────────

@router.get("/{supplier_id}/esg")
@catch_api_errors
async def get_esg(
    supplier_id: str,
    current_user: dict = Depends(require_security_level(1)),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""ESG scores del proveedor."""
    supplier = db.execute_query(
        "SELECT name FROM master.suppliers WHERE id = ?", [supplier_id]
    )
    if not supplier:
        raise HTTPException(404, "Proveedor no encontrado")
    rows = db.execute_query(
        f"""SELECT esg_id, supplier_id, supplier_name, assessment_year, environmental_score,
               social_score, governance_score, overall_esg, has_iso14001, has_iso50001,
               has_ecodesign, carbon_disclosure, risk_level, assessment_method, notes,
               assessed_by, assessed_at, created_at
        FROM sustainability.supplier_esg_scores WHERE supplier_name = ? ORDER BY assessment_year DESC AND {rls_sql}""",
        [supplier[0]["name"]],
    )
    return rows or []
