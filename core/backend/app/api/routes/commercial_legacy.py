"""Rutas API para Módulo Comercial - PaverBD v27
Gestión de ofertas, pedidos, DNA Match, contactos de cliente y actividad comercial.
Pipeline de ventas con escandallo inteligente y herencia de costes por similitud."""
import logging
from datetime import date
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, Request, Response
from app.utils.optimistic_locking import set_etag_from_row, validate_if_match_for
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.error_handler_fixed import catch_api_errors
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.schemas.commercial import (
    QuotationCreate, QuotationUpdate, QuotationLineCreate, QuotationLineUpdate,
    LoseData, OrderCreate, OrderUpdate, ContactCreate, ActivityCreate,
    DnaMatchRequest, CostEstimateCreate, CostEstimateUpdate, CostEstimateClose,
)

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Constantes de validación ──────────────────────────────────────────────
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


# ── Schemas (centralizados en app.schemas.commercial) ─────────────────────


# ── Helpers ───────────────────────────────────────────────────────────────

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
# OFERTAS (Quotations)
# ══════════════════════════════════════════════════════════════════════════

@router.get("/quotations")
@catch_api_errors
def list_quotations(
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

    sql = f"""
        SELECT q.id, q.quotation_number, q.revision, q.status, q.quotation_type,
               q.part_description, q.material_spec, q.annual_volume,
               q.estimated_cost_eur, q.selling_price_eur, q.margin_pct,
               q.quotation_date, q.valid_until, q.dna_match_score,
               q.created_at,
               c.customer_name, c.customer_code,
               CONCAT(s.first_name, ' ', s.last_name) AS comercial,
               comp.name AS empresa,
               (SELECT COUNT(*) FROM commercial.quotation_lines ql
                WHERE ql.quotation_id = q.id AND ql.is_active = 1) AS num_lineas
        FROM commercial.quotations q
        JOIN engineering.customers c ON c.id = q.customer_id
        JOIN box00_adn.companies comp ON comp.id = q.company_id
        LEFT JOIN box00_adn.staff s ON s.id = q.sales_rep_id
        WHERE {where}
        ORDER BY q.quotation_date DESC, q.created_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.get("/quotations/{quotation_id}")
@catch_api_errors
def get_quotation(
    quotation_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detalle de oferta con lineas y DNA match."""
    rls_sql, rls_params = rls_company_filter(current_user, "q.")
    sql = f"""
        SELECT q.*,
               c.customer_name, c.customer_code, c.country AS customer_country,
               CONCAT(s.first_name, ' ', s.last_name) AS comercial,
               CONCAT(cr.first_name, ' ', cr.last_name) AS creado_por,
               comp.name AS empresa,
               p.name AS product_name, p.internal_code AS product_code,
               d.die_number AS dna_match_die_number,
               (SELECT COUNT(*) FROM commercial.quotation_lines ql
                WHERE ql.quotation_id = q.id AND ql.is_active = 1) AS num_lineas,
               (SELECT ISNULL(SUM(ql2.total_cost_eur), 0) FROM commercial.quotation_lines ql2
                WHERE ql2.quotation_id = q.id AND ql2.is_active = 1) AS coste_lineas
        FROM commercial.quotations q
        JOIN engineering.customers c ON c.id = q.customer_id
        JOIN box00_adn.companies comp ON comp.id = q.company_id
        LEFT JOIN box00_adn.staff s ON s.id = q.sales_rep_id
        LEFT JOIN box00_adn.staff cr ON cr.id = q.created_by
        LEFT JOIN engineering.products p ON p.id = q.product_id
        LEFT JOIN engineering.dies d ON d.id = q.dna_match_die_id
        WHERE q.id = ? AND q.is_active = 1 AND {rls_sql}
    """
    result = db.execute_query(sql, [str(quotation_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Oferta no encontrada")
    return result[0]


@router.post("/quotations", status_code=201)
@catch_api_errors
def create_quotation(
    data: QuotationCreate,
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


@router.put("/quotations/{quotation_id}")
@catch_api_errors
def update_quotation(
    quotation_id: UUID,
    data: QuotationUpdate,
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


@router.post("/quotations/{quotation_id}/send")
@catch_api_errors
def send_quotation(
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


@router.post("/quotations/{quotation_id}/win")
@catch_api_errors
def win_quotation(
    quotation_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Marcar oferta como ganada y crear pedido automaticamente."""
    quot = _get_quotation_or_404(db, quotation_id)
    if quot["status"] not in ("enviada", "en_negociacion"):
        raise HTTPException(status_code=400, detail=f"Solo se puede ganar desde 'enviada' o 'en_negociacion', actual: '{quot['status']}'")

    # Obtener datos completos de la oferta
    full = db.execute_query(
        """SELECT q.company_id, q.customer_id, q.selling_price_eur, q.product_id,
                  q.sales_rep_id, q.quotation_number
           FROM commercial.quotations q WHERE q.id = ? AND q.is_active = 1""",
        [str(quotation_id)]
    )
    if not full:
        raise HTTPException(status_code=404, detail="Oferta no encontrada")
    q_data = full[0]

    # Marcar como ganada
    db.execute_non_query(
        """UPDATE commercial.quotations
           SET status = 'ganada', won_lost_date = CAST(SYSDATETIME() AS DATE),
               modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ? AND is_active = 1""",
        [current_user["staff_id"], str(quotation_id)]
    )

    # Crear pedido automaticamente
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


@router.post("/quotations/{quotation_id}/lose")
@catch_api_errors
def lose_quotation(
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


# ── Lineas de oferta ──────────────────────────────────────────────────────

@router.get("/quotations/{quotation_id}/lines")
@catch_api_errors
def list_quotation_lines(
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


@router.post("/quotations/{quotation_id}/lines", status_code=201)
@catch_api_errors
def create_quotation_line(
    quotation_id: UUID,
    data: QuotationLineCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Anadir linea a una oferta."""
    _get_quotation_or_404(db, quotation_id)

    if data.concept not in _VALID_LINE_CONCEPTS:
        raise HTTPException(status_code=400, detail=f"Concepto no valido: {data.concept}")

    # Obtener siguiente numero de linea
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


@router.put("/quotations/lines/{line_id}")
@catch_api_errors
def update_quotation_line(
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


# ── DNA Match ─────────────────────────────────────────────────────────────

@router.post("/quotations/{quotation_id}/dna-match")
@catch_api_errors
def execute_dna_match(
    quotation_id: UUID,
    data: DnaMatchRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Ejecutar DNA Match: buscar troqueles similares en engineering.dies."""
    _get_quotation_or_404(db, quotation_id)

    if data.part_complexity and data.part_complexity not in _VALID_COMPLEXITIES:
        raise HTTPException(status_code=400, detail=f"Complejidad no valida: {data.part_complexity}")

    # 1) Registrar criterios de busqueda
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

    # 2) Buscar troqueles similares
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

    # SCHEMA FIX (Group D): Remove non-existent columns from engineering.dies
    # process_type and description don't exist in the actual table schema
    search_sql = f"""
        SELECT TOP 20 d.id, d.die_number, d.num_stages,
               d.strip_width_mm
        FROM engineering.dies d
        WHERE {where}
        ORDER BY d.created_at DESC
    """
    candidates = db.execute_query(search_sql, die_params)

    # 3) Calcular score y guardar resultados
    matches = []
    for cand in candidates:
        score = 0.0
        breakdown = {}

        # Process type match: 40 puntos (skipped - column not available in schema)
        if False and data.process_type and cand.get("process_type") == data.process_type:
            score += 40.0
            breakdown["process_type"] = 40.0

        # Num stages match: 30 puntos (proporcional)
        if data.num_stages_min and data.num_stages_max and cand.get("num_stages"):
            target_mid = (data.num_stages_min + data.num_stages_max) / 2.0
            diff = abs(cand["num_stages"] - target_mid)
            stage_range = max((data.num_stages_max - data.num_stages_min) / 2.0, 1)
            stage_score = max(0, 30.0 * (1 - diff / stage_range))
            score += stage_score
            breakdown["num_stages"] = round(stage_score, 1)

        # Strip width match: 30 puntos (proporcional)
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
                "num_stages": cand.get("num_stages"),
                "strip_width_mm": cand.get("strip_width_mm"),
                "match_score": round(score, 2),
                "score_breakdown": breakdown,
            })

    # Actualizar conteo de matches
    db.execute_non_query(
        "UPDATE commercial.dna_match_criteria SET matches_found = ? WHERE id = ?",
        [len(matches), str(criteria_id)]
    )

    # Si hay mejor match, actualizar la oferta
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

    # Ordenar por score descendente
    matches.sort(key=lambda m: m["match_score"], reverse=True)

    logger.info("DNA Match en oferta %s: %d resultados por %s", quotation_id, len(matches), current_user["staff_id"])
    return {
        "criteria_id": criteria_id,
        "matches_found": len(matches),
        "results": matches,
    }


# ══════════════════════════════════════════════════════════════════════════
# PEDIDOS (Orders)
# ══════════════════════════════════════════════════════════════════════════

@router.get("/orders")
@catch_api_errors
def list_orders(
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


@router.get("/orders/{order_id}")
@catch_api_errors
def get_order(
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


@router.post("/orders", status_code=201)
@catch_api_errors
def create_order(
    data: OrderCreate,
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


@router.put("/orders/{order_id}")
@catch_api_errors
def update_order(
    order_id: UUID,
    data: OrderUpdate,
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
# CONTACTOS DE CLIENTE
# ══════════════════════════════════════════════════════════════════════════

@router.get("/contacts/{customer_id}")
@catch_api_errors
def list_contacts(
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


@router.post("/contacts/{customer_id}", status_code=201)
@catch_api_errors
def create_contact(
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
# ACTIVIDAD COMERCIAL
# ══════════════════════════════════════════════════════════════════════════

@router.get("/activity/{entity_type}/{entity_id}")
@catch_api_errors
def list_activity(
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


@router.post("/activity", status_code=201)
@catch_api_errors
def create_activity(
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
# PIPELINE
# ══════════════════════════════════════════════════════════════════════════

@router.get("/pipeline")
@catch_api_errors
def get_pipeline(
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
# ESCANDALLO DE OFERTA (cost_estimates)
# ══════════════════════════════════════════════════════════════════════════

# CostEstimate schemas centralizados en app.schemas.commercial


_VALID_CE_STATUSES = {"draft", "approved", "closed"}


@router.post("/cost-estimates", status_code=201)
@catch_api_errors
def create_cost_estimate(
    data: CostEstimateCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Crear escandallo de oferta."""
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


@router.get("/cost-estimates")
@catch_api_errors
def list_cost_estimates(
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
        raise HTTPException(400, f"Estado no válido: {status}")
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
    sql_cost_estimates = (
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
    return db.execute_query(sql_cost_estimates, params)


@router.get("/cost-estimates/{estimate_id}")
@catch_api_errors
def get_cost_estimate(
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


@router.put("/cost-estimates/{estimate_id}")
@catch_api_errors
def update_cost_estimate(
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
    return {"updated": True}


@router.put("/cost-estimates/{estimate_id}/approve")
@catch_api_errors
def approve_cost_estimate(
    estimate_id: UUID,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Aprobar un escandallo (draft → approved)."""
    validate_if_match_for(request, db, "commercial.cost_estimates", str(estimate_id))
    existing = db.execute_query(
        "SELECT status FROM commercial.cost_estimates WHERE id = ?", [str(estimate_id)]
    )
    if not existing:
        raise HTTPException(404, "Escandallo no encontrado")
    if existing[0]["status"] != "draft":
        raise HTTPException(400, "Solo se puede aprobar un escandallo en estado draft")
    db.execute_non_query(
        "UPDATE commercial.cost_estimates SET status='approved', approved_at=GETUTCDATE() WHERE id=?",
        [str(estimate_id)],
    )
    logger.info("Escandallo %s aprobado por %s", estimate_id, current_user.get("staff_id"))
    return {"approved": True}


@router.put("/cost-estimates/{estimate_id}/close")
@catch_api_errors
def close_cost_estimate(
    estimate_id: UUID,
    data: CostEstimateClose,
    request: Request,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("commercial.write")),
):
    """Cerrar escandallo registrando coste real (approved → closed)."""
    validate_if_match_for(request, db, "commercial.cost_estimates", str(estimate_id))
    existing = db.execute_query(
        "SELECT status FROM commercial.cost_estimates WHERE id = ?", [str(estimate_id)]
    )
    if not existing:
        raise HTTPException(404, "Escandallo no encontrado")
    if existing[0]["status"] not in ("draft", "approved"):
        raise HTTPException(400, "Solo se puede cerrar un escandallo en estado draft o approved")
    params = [data.total_real_eur, str(estimate_id)]
    notes_sql = ""
    if data.notes:
        notes_sql = ", notes = ?"
        params.insert(1, data.notes)
    db.execute_non_query(
        f"UPDATE commercial.cost_estimates SET status='closed', total_real_eur=?, closed_at=GETUTCDATE(){notes_sql} WHERE id=?",
        params,
    )
    logger.info("Escandallo %s cerrado. Real=%.2f EUR", estimate_id, data.total_real_eur)
    return {"closed": True, "total_real_eur": data.total_real_eur}


@router.get("/cost-variance")
@catch_api_errors
def get_cost_variance(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vista v_cost_variance: escandallos con varianza estimado vs real."""
    return db.execute_query("""
        SELECT * FROM commercial.v_cost_variance
        ORDER BY created_at DESC
    """)
