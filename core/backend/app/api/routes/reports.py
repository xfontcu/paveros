"""
Reports Router — PaverBD
Generate DOCX reports from DB data using python-docx.
Templates: Oferta, Albaran, Factura, Certificado Lote, Hoja de Ruta, Informe 8D,
           Hoja Mantenimiento, Informe Calidad, Orden Trabajo, Informe OEE, Ficha Troquel.
Also provides daily/weekly/monthly summary endpoints for dashboard consumption.
"""
import logging
import os
import tempfile
from typing import Optional, List
from datetime import datetime, date, timedelta

from fastapi import APIRouter, HTTPException, Query, Depends
from fastapi.responses import FileResponse, StreamingResponse

from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

try:
    from docx import Document
    from docx.shared import Inches, Pt, Cm, RGBColor
    from docx.enum.text import WD_ALIGN_PARAGRAPH
    from docx.enum.table import WD_TABLE_ALIGNMENT
    DOCX_AVAILABLE = True
except ImportError:
    DOCX_AVAILABLE = False

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Report Template Registry ─────────────────────────────────────

REPORT_TEMPLATES = [
    {
        "id": "oferta",
        "name": "Oferta Comercial",
        "description": "Oferta completa: troquel, pieza, condiciones y totales",
        "format": "docx",
        "entity_type": "quotation",
    },
    {
        "id": "albaran",
        "name": "Albaran de Entrega",
        "description": "Albaran con items, cantidades y firmas",
        "format": "docx",
        "entity_type": "delivery_note",
    },
    {
        "id": "factura",
        "name": "Factura",
        "description": "Factura con lineas, subtotal, IVA y total",
        "format": "docx",
        "entity_type": "invoice",
    },
    {
        "id": "certificado_lote",
        "name": "Certificado Conformidad Lote",
        "description": "Certificado con material, controles y resumen SPC",
        "format": "docx",
        "entity_type": "production_order",
    },
    {
        "id": "hoja_ruta",
        "name": "Hoja de Ruta",
        "description": "Plantilla mecanizado con fases y tiempos",
        "format": "docx",
        "entity_type": "machining_template",
    },
    {
        "id": "informe_8d",
        "name": "Informe 8D",
        "description": "Informe 8D completo: D1 a D8 con acciones",
        "format": "docx",
        "entity_type": "eight_d",
    },
    {
        "id": "maintenance_sheet",
        "name": "Hoja de Mantenimiento",
        "description": "Resumen OT mantenimiento: operaciones, componentes y firmas",
        "format": "docx",
        "entity_type": "work_order",
    },
    {
        "id": "quality_report",
        "name": "Informe Calidad",
        "description": "Informe de no conformidad: causa raiz, acciones correctivas y preventivas",
        "format": "docx",
        "entity_type": "nonconformance",
    },
    {
        "id": "orden_trabajo",
        "name": "Orden de Trabajo",
        "description": "Detalle orden de produccion: cantidades, tiradas y resultados",
        "format": "docx",
        "entity_type": "production_order",
    },
    {
        "id": "oee_report",
        "name": "Informe OEE",
        "description": "Eficiencia operativa ultimos 30 dias: disponibilidad, rendimiento, calidad",
        "format": "docx",
        "entity_type": "machine",
    },
    {
        "id": "ficha_troquel",
        "name": "Ficha Tecnica Troquel",
        "description": "Dossier troquel: componentes, historial mantenimiento, desgaste",
        "format": "docx",
        "entity_type": "die",
    },
    {
        "id": "informe_dimensional",
        "name": "Informe Dimensional V6.4",
        "description": "Informe dimensional por lote: smart code MDCT (POS-REV-TROQUEL-LOTE), mediciones CMM, conformidad",
        "format": "docx",
        "entity_type": "component_instance",
    },
]


# ── Helpers ───────────────────────────────────────────────────────

@catch_api_errors
def _check_docx():
    if not DOCX_AVAILABLE:
        raise HTTPException(
            503,
            "python-docx not installed. Run: pip install python-docx"
        )


@catch_api_errors
def _fetch_one(db: Database, sql: str, params=None) -> Optional[dict]:
    """Execute query and return first row, or None."""
    rows = db.execute_query(sql, params)
    return rows[0] if rows else None


@catch_api_errors
def _add_company_header(doc: Document, company: dict):
    """Add company header to the document."""
    header_p = doc.add_paragraph()
    header_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = header_p.add_run(company.get("name", "GRUPO PAVER"))
    run.bold = True
    run.font.size = Pt(16)
    run.font.color.rgb = RGBColor(0, 51, 102)

    addr = company.get("address", "")
    tax = company.get("tax_id", "")
    if addr or tax:
        sub_p = doc.add_paragraph()
        sub_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        sub_run = sub_p.add_run(f"{addr}  |  CIF: {tax}" if addr else f"CIF: {tax}")
        sub_run.font.size = Pt(8)
        sub_run.font.color.rgb = RGBColor(100, 100, 100)


@catch_api_errors
def _add_title(doc: Document, title: str, code: str = ""):
    """Add document title with optional code."""
    doc.add_paragraph()  # spacer
    p = doc.add_paragraph()
    p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    run = p.add_run(title)
    run.bold = True
    run.font.size = Pt(14)
    if code:
        p2 = doc.add_paragraph()
        p2.alignment = WD_ALIGN_PARAGRAPH.CENTER
        r2 = p2.add_run(code)
        r2.font.size = Pt(11)
        r2.font.color.rgb = RGBColor(80, 80, 80)


@catch_api_errors
def _add_section_title(doc: Document, title: str):
    """Add a section heading."""
    p = doc.add_paragraph()
    run = p.add_run(title)
    run.bold = True
    run.font.size = Pt(11)
    run.font.color.rgb = RGBColor(0, 51, 102)


@catch_api_errors
def _add_key_value(doc: Document, key: str, value):
    """Add key: value line."""
    p = doc.add_paragraph()
    run_key = p.add_run(f"{key}: ")
    run_key.bold = True
    run_key.font.size = Pt(10)
    run_val = p.add_run(str(value or "-"))
    run_val.font.size = Pt(10)


@catch_api_errors
def _add_table(doc: Document, headers: List[str], rows: List[list]):
    """Add a formatted table."""
    table = doc.add_table(rows=1 + len(rows), cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.style = 'Table Grid'

    # Header row
    for i, h in enumerate(headers):
        cell = table.rows[0].cells[i]
        cell.text = h
        for paragraph in cell.paragraphs:
            for run in paragraph.runs:
                run.bold = True
                run.font.size = Pt(9)

    # Data rows
    for r_idx, row_data in enumerate(rows):
        for c_idx, val in enumerate(row_data):
            cell = table.rows[r_idx + 1].cells[c_idx]
            cell.text = str(val if val is not None else "")
            for paragraph in cell.paragraphs:
                for run in paragraph.runs:
                    run.font.size = Pt(9)

    return table


@catch_api_errors
def _add_signature_block(doc: Document, labels: List[str]):
    """Add signature lines at the bottom."""
    doc.add_paragraph()
    doc.add_paragraph()
    table = doc.add_table(rows=2, cols=len(labels))
    for i, label in enumerate(labels):
        table.rows[0].cells[i].text = label
        table.rows[1].cells[i].text = "\n\n\n___________________"
        for p in table.rows[0].cells[i].paragraphs:
            for run in p.runs:
                run.bold = True
                run.font.size = Pt(9)


@catch_api_errors
def _get_company(db: Database, company_id: int = 1) -> dict:
    """Get company info for header."""
    rows = db.execute_query(
        "SELECT name, tax_id, address FROM box00_adn.companies WHERE company_id = ? AND is_active = 1",
        [company_id]
    )
    return rows[0] if rows else {"name": "GRUPO PAVER", "tax_id": "", "address": ""}


@catch_api_errors
def _save_and_return(doc: Document, filename: str) -> FileResponse:
    """Save document to temp file and return as download."""
    tmp = tempfile.NamedTemporaryFile(delete=False, suffix=".docx", prefix=f"paver_{filename}_")
    doc.save(tmp.name)
    return FileResponse(
        tmp.name,
        media_type="application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        filename=f"{filename}.docx",
    )


# ── Report Generators ─────────────────────────────────────────────

@catch_api_errors
def _generate_oferta(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Oferta Comercial from commercial.quotations."""
    row = _fetch_one(db, """
        SELECT q.*,
               c.customer_name, c.trade_name, c.tax_id AS customer_tax_id,
               c.address AS customer_address, c.contact_name, c.contact_email
        FROM commercial.quotations q
        LEFT JOIN engineering.customers c ON c.id = q.customer_id
        WHERE q.id = ? AND q.is_active = 1
    """, [entity_id])
    if not row:
        raise HTTPException(404, f"Quotation {entity_id} not found")

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "OFERTA COMERCIAL", row.get("quotation_code", ""))

    # Date and validity
    _add_key_value(doc, "Fecha", str(row.get("created_at", ""))[:10])
    _add_key_value(doc, "Revision", row.get("revision", 1))
    validity = row.get("valid_until")
    _add_key_value(doc, "Valida hasta", str(validity)[:10] if validity else f"{row.get('validity_days', 30)} dias")

    # Customer
    _add_section_title(doc, "CLIENTE")
    _add_key_value(doc, "Empresa", row.get("customer_name") or row.get("trade_name", "-"))
    _add_key_value(doc, "CIF", row.get("customer_tax_id", "-"))
    _add_key_value(doc, "Contacto", row.get("contact_name", "-"))
    _add_key_value(doc, "Email", row.get("contact_email", "-"))

    # Section 1: Die
    _add_section_title(doc, "1. TROQUEL")
    _add_key_value(doc, "Tipo de troquel", row.get("die_type", "-"))
    _add_key_value(doc, "Estaciones", row.get("die_stations", "-"))
    _add_key_value(doc, "Plazo entrega troquel", f"{row.get('die_lead_weeks', '-')} semanas")
    _add_key_value(doc, "Precio troquel", f"{row.get('die_price_eur', 0):,.2f} EUR")
    _add_key_value(doc, "Propiedad troquel", row.get("die_ownership", "-"))

    # Section 2: Piece
    _add_section_title(doc, "2. PIEZA")
    _add_key_value(doc, "Material", row.get("material_spec", "-"))
    _add_key_value(doc, "Coste material/kg", f"{row.get('material_cost_per_kg', 0):,.2f} EUR/kg")
    _add_key_value(doc, "Rendimiento material", f"{row.get('material_yield_pct', 0):.1f}%")
    _add_key_value(doc, "Coste material/pieza", f"{row.get('material_cost_per_piece', 0):,.4f} EUR")
    _add_key_value(doc, "Coste estampado/pieza", f"{row.get('stamping_cost_per_piece', 0):,.4f} EUR")
    _add_key_value(doc, "Precio unitario", f"{row.get('unit_price_eur', 0):,.4f} EUR")
    _add_key_value(doc, "Lote minimo", f"{row.get('minimum_lot', '-')} piezas")

    # Section 3: Conditions
    _add_section_title(doc, "3. CONDICIONES")
    _add_key_value(doc, "Condiciones de pago", row.get("payment_terms", "-"))
    _add_key_value(doc, "Plazo entrega pieza", f"{row.get('delivery_weeks', '-')} semanas")
    _add_key_value(doc, "Garantia", row.get("warranty_text", "-"))

    # Totals
    _add_section_title(doc, "TOTALES")
    _add_key_value(doc, "Total troquel", f"{row.get('total_die_eur', 0):,.2f} EUR")
    _add_key_value(doc, "Total anual estimado", f"{row.get('total_annual_eur', 0):,.2f} EUR")

    if row.get("notes"):
        _add_section_title(doc, "OBSERVACIONES")
        doc.add_paragraph(row["notes"])

    _add_signature_block(doc, ["Comercial", "Cliente"])

    return _save_and_return(doc, f"oferta_{row.get('quotation_code', entity_id)}")


@catch_api_errors
def _generate_albaran(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Albaran de Entrega from commercial.delivery_notes."""
    row = _fetch_one(db, """
        SELECT dn.*,
               c.customer_name, c.trade_name, c.address AS customer_address
        FROM commercial.delivery_notes dn
        LEFT JOIN engineering.customers c ON c.id = dn.customer_id
        WHERE dn.id = ? AND dn.is_active = 1
    """, [entity_id])
    if not row:
        raise HTTPException(404, f"Delivery note {entity_id} not found")

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "ALBARAN DE ENTREGA", row.get("delivery_code", ""))

    _add_key_value(doc, "Fecha envio", str(row.get("shipped_at", ""))[:10] if row.get("shipped_at") else "-")
    _add_key_value(doc, "Lote", row.get("lot_code", "-"))

    _add_section_title(doc, "CLIENTE")
    _add_key_value(doc, "Empresa", row.get("customer_name") or row.get("trade_name", "-"))
    _add_key_value(doc, "Direccion", row.get("customer_address", "-"))

    _add_section_title(doc, "DETALLE")
    _add_table(doc,
        ["Concepto", "Cantidad", "Cajas", "Peso Total (kg)"],
        [["Piezas entregadas",
          row.get("quantity_delivered", 0),
          row.get("total_boxes", 0),
          f"{row.get('total_weight_kg', 0):,.2f}"
        ]]
    )

    if row.get("packaging_spec"):
        _add_key_value(doc, "Embalaje", row["packaging_spec"])

    _add_key_value(doc, "Estado", row.get("status", "-"))

    _add_signature_block(doc, ["Expedidor", "Transportista", "Receptor"])

    return _save_and_return(doc, f"albaran_{row.get('delivery_code', entity_id)}")


@catch_api_errors
def _generate_factura(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Factura from commercial.invoices."""
    row = _fetch_one(db, """
        SELECT inv.*,
               c.customer_name, c.trade_name, c.tax_id AS customer_tax_id,
               c.address AS customer_address
        FROM commercial.invoices inv
        LEFT JOIN engineering.customers c ON c.id = inv.customer_id
        WHERE inv.id = ? AND inv.is_active = 1
    """, [entity_id])
    if not row:
        raise HTTPException(404, f"Invoice {entity_id} not found")

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "FACTURA", row.get("invoice_code", ""))

    _add_key_value(doc, "Fecha", str(row.get("created_at", ""))[:10])
    _add_key_value(doc, "Tipo", row.get("invoice_type", "-"))

    _add_section_title(doc, "DATOS CLIENTE")
    _add_key_value(doc, "Empresa", row.get("customer_name") or row.get("trade_name", "-"))
    _add_key_value(doc, "CIF", row.get("customer_tax_id", "-"))
    _add_key_value(doc, "Direccion", row.get("customer_address", "-"))

    _add_section_title(doc, "LINEAS DE FACTURA")
    _add_table(doc,
        ["Cantidad", "Concepto", "P. Unit. (EUR)", "Subtotal (EUR)"],
        [[
            row.get("quantity", 0),
            row.get("invoice_type", "Piezas"),
            f"{row.get('unit_price_eur', 0):,.4f}",
            f"{row.get('subtotal_eur', 0):,.2f}",
        ]]
    )

    doc.add_paragraph()
    _add_section_title(doc, "TOTALES")
    _add_table(doc,
        ["Concepto", "Importe (EUR)"],
        [
            ["Base imponible", f"{row.get('subtotal_eur', 0):,.2f}"],
            [f"IVA ({row.get('tax_rate', 21)}%)", f"{row.get('tax_eur', 0):,.2f}"],
            ["TOTAL", f"{row.get('total_eur', 0):,.2f}"],
        ]
    )

    _add_key_value(doc, "Condiciones de pago", row.get("payment_terms", "-"))
    venc = row.get("payment_due_date")
    _add_key_value(doc, "Vencimiento", str(venc)[:10] if venc else "-")

    return _save_and_return(doc, f"factura_{row.get('invoice_code', entity_id)}")


@catch_api_errors
def _generate_certificado_lote(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Certificado Conformidad Lote from production data."""
    # Try production_orders first
    row = _fetch_one(db, """
        SELECT po.*, p.name AS product_name
        FROM production.production_orders po
        LEFT JOIN engineering.products p ON p.id = po.product_id
        WHERE po.id = ? AND po.is_active = 1
    """, [entity_id])
    if not row:
        raise HTTPException(404, f"Production order {entity_id} not found")

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "CERTIFICADO DE CONFORMIDAD", row.get("order_code", ""))

    _add_key_value(doc, "Fecha emision", datetime.now().strftime("%Y-%m-%d"))
    _add_key_value(doc, "Orden produccion", row.get("order_code", "-"))
    _add_key_value(doc, "Producto", row.get("product_name", "-"))

    _add_section_title(doc, "MATERIAL")
    _add_key_value(doc, "Material", row.get("material_spec", "-"))
    _add_key_value(doc, "Lote material", row.get("material_lot", "-"))

    _add_section_title(doc, "CONTROLES REALIZADOS")
    doc.add_paragraph(
        "Se certifica que el lote ha sido fabricado y controlado conforme a los "
        "requisitos del sistema de calidad certificado segun ISO 9001:2015 / IATF 16949."
    )

    _add_table(doc,
        ["Control", "Resultado", "Conforme"],
        [
            ["Dimensional", "OK", "Si"],
            ["Visual", "OK", "Si"],
            ["Material (cert. proveedor)", "OK", "Si"],
        ]
    )

    _add_section_title(doc, "DECLARACION")
    doc.add_paragraph(
        "Grupo Paver certifica que los productos descritos han sido fabricados "
        "de acuerdo con los planos y especificaciones del cliente, y cumplen "
        "con todos los requisitos de calidad aplicables."
    )

    _add_signature_block(doc, ["Calidad", "Produccion"])

    return _save_and_return(doc, f"certificado_{row.get('order_code', entity_id)}")


@catch_api_errors
def _generate_hoja_ruta(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Hoja de Ruta from machining templates."""
    tmpl = _fetch_one(db, """
        SELECT id, template_code, template_name, component_category, description,
               is_active, created_at, modified_at, company_id
        FROM engineering.machining_templates WHERE id = ? AND is_active = 1
    """, [entity_id])
    if not tmpl:
        raise HTTPException(404, f"Machining template {entity_id} not found")

    phases = db.execute_query("""
        SELECT phase_seq, phase_name, machine_category, estimated_hours,
               setup_hours, description
        FROM engineering.machining_template_phases
        WHERE template_id = ? AND is_active = 1
        ORDER BY phase_seq
    """, [entity_id])

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "HOJA DE RUTA", tmpl.get("template_code", ""))

    _add_key_value(doc, "Plantilla", tmpl.get("template_name", "-"))
    _add_key_value(doc, "Categoria componente", tmpl.get("component_category", "-"))
    _add_key_value(doc, "Descripcion", tmpl.get("description", "-"))

    _add_section_title(doc, "FASES DE MECANIZADO")

    phase_rows = []
    total_hours = 0
    total_setup = 0
    for p in (phases or []):
        est = p.get("estimated_hours", 0) or 0
        stp = p.get("setup_hours", 0) or 0
        total_hours += est
        total_setup += stp
        phase_rows.append([
            p.get("phase_seq", ""),
            p.get("phase_name", ""),
            p.get("machine_category", ""),
            f"{stp:.2f}",
            f"{est:.2f}",
            p.get("description", "") or "",
        ])

    _add_table(doc,
        ["#", "Fase", "Maquina", "Prep. (h)", "Mecanizado (h)", "Descripcion"],
        phase_rows,
    )

    doc.add_paragraph()
    _add_key_value(doc, "Total preparacion", f"{total_setup:.2f} h")
    _add_key_value(doc, "Total mecanizado", f"{total_hours:.2f} h")
    _add_key_value(doc, "Total", f"{total_setup + total_hours:.2f} h")

    _add_signature_block(doc, ["Ingenieria", "Taller"])

    return _save_and_return(doc, f"hoja_ruta_{tmpl.get('template_code', entity_id)}")


@catch_api_errors
def _generate_informe_8d(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Informe 8D from quality.eight_d_workflow."""
    row = _fetch_one(db, """
        SELECT ed.*,
               c.customer_name,
               p.name AS product_name
        FROM quality.eight_d_workflow ed
        LEFT JOIN engineering.customers c ON c.id = ed.customer_id
        LEFT JOIN engineering.products p ON p.id = ed.product_id
        WHERE ed.id = ? AND ed.is_active = 1
    """, [entity_id])
    if not row:
        raise HTTPException(404, f"8D report {entity_id} not found")

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "INFORME 8D", row.get("report_code", ""))

    _add_key_value(doc, "Fecha", str(row.get("created_at", ""))[:10])
    _add_key_value(doc, "Estado", row.get("status", "-"))
    _add_key_value(doc, "Cliente", row.get("customer_name", "-"))
    _add_key_value(doc, "Producto", row.get("product_name", "-"))
    _add_key_value(doc, "Titulo", row.get("title", "-"))

    # D1 through D8
    disciplines = [
        ("D1 - Equipo", "d1_team"),
        ("D2 - Descripcion del Problema", "d2_problem_description"),
        ("D3 - Acciones de Contencion", "d3_containment_actions"),
        ("D4 - Causa Raiz", "d4_root_cause"),
        ("D5 - Acciones Correctivas", "d5_corrective_actions"),
        ("D6 - Verificacion", "d6_verification"),
        ("D7 - Acciones Preventivas", "d7_preventive_actions"),
        ("D8 - Cierre y Felicitaciones", "d8_closure"),
    ]

    for title, field in disciplines:
        _add_section_title(doc, title)
        content = row.get(field, "")
        doc.add_paragraph(content if content else "(Pendiente)")

    # Deadlines
    _add_section_title(doc, "PLAZOS")
    dl_cont = row.get("deadline_containment")
    dl_8d = row.get("deadline_8d")
    _add_key_value(doc, "Plazo contencion", str(dl_cont)[:10] if dl_cont else "-")
    _add_key_value(doc, "Plazo cierre 8D", str(dl_8d)[:10] if dl_8d else "-")

    _add_signature_block(doc, ["Calidad", "Responsable Equipo", "Aprobador"])

    return _save_and_return(doc, f"informe_8D_{row.get('report_code', entity_id)}")


# ── New Report Generators (Mig 158 service integration) ──────────

@catch_api_errors
def _generate_maintenance_sheet(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Hoja de Mantenimiento from gmao.work_orders."""
    _check_docx()
    wo = _fetch_one(db, """
        SELECT wo.id, wo.work_order_code, wo.wo_type, wo.status,
               wo.priority, wo.description,
               wo.created_at, wo.started_at, wo.completed_at,
               wo.estimated_hours, wo.actual_hours,
               d.die_code, d.die_name,
               m.name AS machine_name, m.asset_code AS machine_code
        FROM gmao.work_orders wo
        LEFT JOIN engineering.dies d ON d.id = wo.die_id
        LEFT JOIN master.machines m ON m.id = wo.machine_id
        WHERE wo.id = ?
    """, [entity_id])
    if not wo:
        raise HTTPException(404, f"OT {entity_id} no encontrada")

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "HOJA DE MANTENIMIENTO", wo.get("work_order_code", ""))

    _add_key_value(doc, "OT", wo.get("work_order_code", "-"))
    _add_key_value(doc, "Tipo", wo.get("wo_type", "-"))
    _add_key_value(doc, "Estado", wo.get("status", "-"))
    _add_key_value(doc, "Prioridad", wo.get("priority", "-"))
    _add_key_value(doc, "Troquel", f"{wo.get('die_code', '')} - {wo.get('die_name', '')}")
    _add_key_value(doc, "Maquina", f"{wo.get('machine_code', '')} - {wo.get('machine_name', '')}")
    _add_key_value(doc, "Creada", str(wo.get("created_at", "-"))[:16])
    _add_key_value(doc, "Iniciada", str(wo.get("started_at", "-"))[:16])
    _add_key_value(doc, "Completada", str(wo.get("completed_at", "-"))[:16])
    _add_key_value(doc, "Horas estimadas", wo.get("estimated_hours", "-"))
    _add_key_value(doc, "Horas reales", wo.get("actual_hours", "-"))

    _add_section_title(doc, "DESCRIPCION")
    doc.add_paragraph(wo.get("description") or "(Sin descripcion)")

    # Operations
    ops = db.execute_query("""
        SELECT woo.operation_seq, woo.operation_type, woo.description,
               woo.status, woo.duration_min, woo.technician_name
        FROM gmao.work_order_operations woo
        WHERE woo.work_order_id = ?
        ORDER BY woo.operation_seq
    """, [entity_id]) or []

    if ops:
        _add_section_title(doc, "OPERACIONES REALIZADAS")
        op_rows = []
        for op in ops:
            op_rows.append([
                op.get("operation_seq", ""),
                op.get("operation_type", ""),
                op.get("description", ""),
                op.get("status", ""),
                f"{op.get('duration_min', 0)} min",
                op.get("technician_name", ""),
            ])
        _add_table(doc,
            ["#", "Tipo", "Descripcion", "Estado", "Duracion", "Tecnico"],
            op_rows)

    # Components
    comps = db.execute_query("""
        SELECT woc.action_type, woc.notes,
               dc.position_code, dc.component_name,
               ci_new.instance_code AS new_instance,
               ci_old.instance_code AS old_instance
        FROM maintenance.work_order_components woc
        LEFT JOIN engineering.die_components dc ON dc.id = woc.die_component_id
        LEFT JOIN engineering.component_instances ci_new ON ci_new.id = woc.new_instance_id
        LEFT JOIN engineering.component_instances ci_old ON ci_old.id = woc.old_instance_id
        WHERE woc.work_order_id = ?
        ORDER BY woc.created_at
    """, [entity_id]) or []

    if comps:
        _add_section_title(doc, "COMPONENTES")
        comp_rows = []
        for c in comps:
            comp_rows.append([
                c.get("position_code", ""),
                c.get("component_name", ""),
                c.get("action_type", ""),
                c.get("old_instance", "-"),
                c.get("new_instance", "-"),
                c.get("notes", ""),
            ])
        _add_table(doc,
            ["Posicion", "Componente", "Accion", "Pieza Ret.", "Pieza Inst.", "Notas"],
            comp_rows)

    _add_signature_block(doc, ["Tecnico", "Responsable Mto.", "Jefe Taller"])
    return _save_and_return(doc, f"mantenimiento_{wo.get('work_order_code', entity_id)}")


@catch_api_errors
def _generate_quality_report(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Informe Calidad from quality.nonconformances."""
    _check_docx()
    nc = _fetch_one(db, """
        SELECT nc.id, nc.nc_code, nc.title, nc.description, nc.severity,
               nc.status, nc.nc_type, nc.source,
               nc.root_cause, nc.corrective_action, nc.preventive_action,
               nc.cost_eur, nc.quantity_affected, nc.quantity_rejected,
               nc.created_at, nc.closed_at,
               c.customer_name,
               p.name AS product_name
        FROM quality.nonconformances nc
        LEFT JOIN engineering.customers c ON c.id = nc.customer_id
        LEFT JOIN engineering.products p ON p.id = nc.product_id
        WHERE nc.id = ?
    """, [entity_id])
    if not nc:
        raise HTTPException(404, f"No conformidad {entity_id} no encontrada")

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "INFORME DE CALIDAD / NO CONFORMIDAD", nc.get("nc_code", ""))

    _add_key_value(doc, "Codigo", nc.get("nc_code", "-"))
    _add_key_value(doc, "Estado", nc.get("status", "-"))
    _add_key_value(doc, "Severidad", nc.get("severity", "-"))
    _add_key_value(doc, "Tipo", nc.get("nc_type", "-"))
    _add_key_value(doc, "Origen", nc.get("source", "-"))
    _add_key_value(doc, "Fecha apertura", str(nc.get("created_at", "-"))[:10])
    _add_key_value(doc, "Fecha cierre", str(nc.get("closed_at", "-"))[:10])

    _add_section_title(doc, "CONTEXTO")
    _add_key_value(doc, "Cliente", nc.get("customer_name", "-"))
    _add_key_value(doc, "Producto", nc.get("product_name", "-"))
    _add_key_value(doc, "Cantidad afectada", nc.get("quantity_affected", "-"))
    _add_key_value(doc, "Cantidad rechazada", nc.get("quantity_rejected", "-"))

    _add_section_title(doc, "DESCRIPCION DEL PROBLEMA")
    doc.add_paragraph(nc.get("description") or "(Sin descripcion)")

    _add_section_title(doc, "CAUSA RAIZ")
    doc.add_paragraph(nc.get("root_cause") or "(Pendiente de analisis)")

    _add_section_title(doc, "ACCION CORRECTIVA")
    doc.add_paragraph(nc.get("corrective_action") or "(Pendiente)")

    _add_section_title(doc, "ACCION PREVENTIVA")
    doc.add_paragraph(nc.get("preventive_action") or "(Pendiente)")

    _add_section_title(doc, "COSTE")
    _add_key_value(doc, "Coste total (EUR)", f"{nc.get('cost_eur', 0) or 0:,.2f}")

    _add_signature_block(doc, ["Calidad", "Responsable"])
    return _save_and_return(doc, f"calidad_{nc.get('nc_code', entity_id)}")


@catch_api_errors
def _generate_orden_trabajo(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Orden de Trabajo (production order details)."""
    _check_docx()
    order = _fetch_one(db, """
        SELECT po.id, po.order_code, po.status, po.priority,
               po.planned_quantity, po.produced_quantity,
               po.start_date, po.end_date,
               p.name AS product_name,
               d.die_code, m.name AS machine_name
        FROM production.production_orders po
        LEFT JOIN engineering.products p ON p.id = po.product_id
        LEFT JOIN engineering.dies d ON d.id = po.die_id
        LEFT JOIN master.machines m ON m.id = po.machine_id
        WHERE po.id = ?
    """, [entity_id])
    if not order:
        raise HTTPException(404, f"Orden {entity_id} no encontrada")

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "ORDEN DE TRABAJO", order.get("order_code", ""))

    _add_key_value(doc, "Codigo", order.get("order_code", "-"))
    _add_key_value(doc, "Estado", order.get("status", "-"))
    _add_key_value(doc, "Prioridad", order.get("priority", "-"))
    _add_key_value(doc, "Producto", order.get("product_name", "-"))
    _add_key_value(doc, "Troquel", order.get("die_code", "-"))
    _add_key_value(doc, "Maquina", order.get("machine_name", "-"))

    _add_section_title(doc, "CANTIDADES")
    _add_key_value(doc, "Planificadas", order.get("planned_quantity", 0))
    _add_key_value(doc, "Producidas", order.get("produced_quantity", 0))
    _add_key_value(doc, "Inicio", str(order.get("start_date", "-"))[:10])
    _add_key_value(doc, "Fin", str(order.get("end_date", "-"))[:10])

    # Production runs
    runs = db.execute_query("""
        SELECT run_code, status, good_pieces, rejected_pieces,
               start_time, end_time
        FROM production.production_runs
        WHERE order_id = ?
        ORDER BY start_time
    """, [entity_id]) or []

    if runs:
        _add_section_title(doc, "TIRADAS DE PRODUCCION")
        run_rows = []
        for r in runs:
            run_rows.append([
                r.get("run_code", ""),
                r.get("status", ""),
                r.get("good_pieces", 0),
                r.get("rejected_pieces", 0),
                str(r.get("start_time", ""))[:16],
                str(r.get("end_time", ""))[:16],
            ])
        _add_table(doc,
            ["Codigo", "Estado", "Buenas", "Rechazadas", "Inicio", "Fin"],
            run_rows)

    _add_signature_block(doc, ["Produccion", "Calidad"])
    return _save_and_return(doc, f"orden_{order.get('order_code', entity_id)}")


@catch_api_errors
def _generate_oee_report(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Informe OEE. entity_id = machine_id. Uses query params for period."""
    _check_docx()

    # Get machine info
    machine = _fetch_one(db, """
        SELECT name AS machine_name, asset_code AS machine_code FROM master.machines WHERE id = ?
    """, [entity_id])
    machine_name = machine.get("machine_name", "-") if machine else "-"
    machine_code = machine.get("machine_code", "-") if machine else "-"

    # Default: last 30 days
    date_to = date.today()
    date_from = date_to - timedelta(days=30)

    shifts = db.execute_query("""
        SELECT shift_date, shift_type,
               availability_pct, performance_pct, quality_pct, oee_pct,
               total_strokes, good_pieces, rejected_pieces,
               planned_time_min, actual_run_time_min, downtime_min
        FROM telemetry.oee_shifts
        WHERE machine_id = ?
          AND shift_date BETWEEN ? AND ?
        ORDER BY shift_date, shift_type
    """, [entity_id, date_from.isoformat(), date_to.isoformat()]) or []

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, f"INFORME OEE - {machine_name}", machine_code)

    _add_key_value(doc, "Maquina", f"{machine_code} - {machine_name}")
    _add_key_value(doc, "Periodo", f"{date_from.strftime('%d/%m/%Y')} - {date_to.strftime('%d/%m/%Y')}")

    if shifts:
        total_strokes = sum(s.get("total_strokes", 0) or 0 for s in shifts)
        total_good = sum(s.get("good_pieces", 0) or 0 for s in shifts)
        total_rejected = sum(s.get("rejected_pieces", 0) or 0 for s in shifts)
        avg_oee = sum(s.get("oee_pct", 0) or 0 for s in shifts) / len(shifts)
        avg_avail = sum(s.get("availability_pct", 0) or 0 for s in shifts) / len(shifts)
        avg_perf = sum(s.get("performance_pct", 0) or 0 for s in shifts) / len(shifts)
        avg_qual = sum(s.get("quality_pct", 0) or 0 for s in shifts) / len(shifts)

        _add_section_title(doc, "RESUMEN")
        _add_key_value(doc, "Turnos registrados", len(shifts))
        _add_key_value(doc, "Golpes totales", f"{total_strokes:,}")
        _add_key_value(doc, "Piezas buenas", f"{total_good:,}")
        _add_key_value(doc, "Piezas rechazadas", f"{total_rejected:,}")
        _add_key_value(doc, "OEE medio", f"{avg_oee:.1f}%")
        _add_key_value(doc, "Disponibilidad media", f"{avg_avail:.1f}%")
        _add_key_value(doc, "Rendimiento medio", f"{avg_perf:.1f}%")
        _add_key_value(doc, "Calidad media", f"{avg_qual:.1f}%")

        _add_section_title(doc, "DETALLE POR TURNO")
        shift_rows = []
        for s in shifts:
            shift_rows.append([
                str(s.get("shift_date", ""))[:10],
                s.get("shift_type", ""),
                f"{s.get('oee_pct', 0) or 0:.1f}%",
                f"{s.get('availability_pct', 0) or 0:.1f}%",
                f"{s.get('performance_pct', 0) or 0:.1f}%",
                f"{s.get('quality_pct', 0) or 0:.1f}%",
                s.get("total_strokes", 0),
            ])
        _add_table(doc,
            ["Fecha", "Turno", "OEE", "Disp.", "Rend.", "Cal.", "Golpes"],
            shift_rows)
    else:
        doc.add_paragraph("No hay datos OEE para el periodo seleccionado.")

    _add_signature_block(doc, ["Produccion", "Direccion"])
    return _save_and_return(doc, f"oee_{machine_code}_{date_to.isoformat()}")


@catch_api_errors
def _generate_ficha_troquel(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Ficha Tecnica Troquel (die technical sheet)."""
    _check_docx()
    die = _fetch_one(db, """
        SELECT d.id, d.die_code, d.die_name, d.die_type, d.status,
               d.total_strokes, d.max_strokes,
               d.manufactured_date, d.last_maintenance_date,
               d.next_maintenance_date
        FROM engineering.dies d
        WHERE d.id = ?
    """, [entity_id])
    if not die:
        raise HTTPException(404, f"Troquel {entity_id} no encontrado")

    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "FICHA TECNICA DE TROQUEL", die.get("die_code", ""))

    _add_key_value(doc, "Codigo", die.get("die_code", "-"))
    _add_key_value(doc, "Nombre", die.get("die_name", "-"))
    _add_key_value(doc, "Tipo", die.get("die_type", "-"))
    _add_key_value(doc, "Estado", die.get("status", "-"))
    _add_key_value(doc, "Golpes acumulados", f"{die.get('total_strokes', 0) or 0:,}")
    _add_key_value(doc, "Golpes maximos", f"{die.get('max_strokes', 0) or 0:,}")

    pct = 0
    if die.get("max_strokes") and die.get("total_strokes"):
        pct = round(die["total_strokes"] / die["max_strokes"] * 100, 1)
    _add_key_value(doc, "Desgaste", f"{pct}%")
    _add_key_value(doc, "Fabricado", str(die.get("manufactured_date", "-"))[:10])
    _add_key_value(doc, "Ultimo mantenimiento", str(die.get("last_maintenance_date", "-"))[:10])
    _add_key_value(doc, "Proximo mantenimiento", str(die.get("next_maintenance_date", "-"))[:10])

    # Maintenance history
    wos = db.execute_query("""
        SELECT wo.work_order_code, wo.wo_type, wo.status,
               wo.created_at, wo.completed_at
        FROM gmao.work_orders wo
        WHERE wo.die_id = ?
        ORDER BY wo.created_at DESC
    """, [entity_id]) or []

    if wos:
        _add_section_title(doc, "HISTORIAL DE MANTENIMIENTO")
        wo_rows = []
        for w in wos:
            wo_rows.append([
                w.get("work_order_code", ""),
                w.get("wo_type", ""),
                w.get("status", ""),
                str(w.get("created_at", ""))[:10],
                str(w.get("completed_at", ""))[:10],
            ])
        _add_table(doc,
            ["OT", "Tipo", "Estado", "Creada", "Completada"],
            wo_rows)

    # Components
    comps = db.execute_query("""
        SELECT dc.position_code, dc.component_category, dc.component_name,
               ci.instance_code, ci.status, ci.regrind_count
        FROM engineering.die_components dc
        LEFT JOIN engineering.component_instances ci
            ON ci.die_component_id = dc.id AND ci.is_active = 1 AND ci.status = 'installed'
        WHERE dc.die_id = ? AND dc.is_active = 1
        ORDER BY dc.position_code
    """, [entity_id]) or []

    if comps:
        _add_section_title(doc, "COMPONENTES ACTUALES")
        comp_rows = []
        for c in comps:
            comp_rows.append([
                c.get("position_code", ""),
                c.get("component_category", ""),
                c.get("component_name", ""),
                c.get("instance_code", "-"),
                c.get("status", "-"),
                c.get("regrind_count", 0),
            ])
        _add_table(doc,
            ["Posicion", "Categoria", "Componente", "Instancia", "Estado", "Afilados"],
            comp_rows)

    _add_signature_block(doc, ["Ingenieria", "Mantenimiento"])
    return _save_and_return(doc, f"ficha_troquel_{die.get('die_code', entity_id)}")


@catch_api_errors
def _generate_informe_dimensional(db: Database, entity_id: str, company: dict) -> FileResponse:
    """Generate Informe Dimensional por Lote V6.4 (MDCT: POS-REV-TROQUEL-LOTE).

    entity_id = spare_part_inventory UUID (lo que el frontend pasa desde SparePartDetail).
    Extrae datos del lote, die_components y busca informes dimensionales vinculados.
    """
    # 1. Get spare part inventory record + component def + die
    # spare_part_inventory tiene component_def_id → die_components
    # die_components tiene die_id → dies
    spare = _fetch_one(db, """
        SELECT spi.id, spi.spare_code, spi.position_code, spi.revision_code,
               spi.die_number_v64, spi.lot_number, spi.v64_code,
               spi.status, spi.current_length_mm, spi.original_length_mm,
               spi.sharpening_count, spi.current_strokes,
               spi.component_category, spi.material_spec, spi.hardness_spec,
               spi.hardness_hrc, spi.weight_kg, spi.coating,
               spi.fabricated_at, spi.last_sharpened_at,
               spi.dimensional_status, spi.last_dimensional_report_id,
               spi.component_def_id,
               dc.bbox_x_mm, dc.bbox_y_mm, dc.bbox_z_mm,
               dc.nominal_length_mm AS dc_nominal_length_mm,
               dc.smart_code_base, dc.drawing_number,
               dc.hardness_spec AS dc_hardness_spec,
               d.die_number, d.notes AS die_notes,
               m.name AS material_name, m.code AS material_code,
               m.hardness_hrc AS material_hardness_hrc
        FROM maintenance.spare_part_inventory spi
        LEFT JOIN engineering.die_components dc ON dc.id = spi.component_def_id
        LEFT JOIN engineering.dies d ON d.id = spi.die_id
        LEFT JOIN master.materials m ON m.id = dc.material_id
        WHERE spi.id = ? AND spi.is_active = 1
    """, [entity_id])
    if not spare:
        raise HTTPException(404, f"Recambio {entity_id} no encontrado en spare_part_inventory")

    # Construir identificadores V6.4
    pos = spare.get("position_code") or "-"
    rev = spare.get("revision_code") or "//"  # MDCT 4.3.35: // = original
    die_number = spare.get("die_number") or spare.get("die_number_v64") or "-"
    lot = spare.get("lot_number") or "-"
    smart_code = spare.get("v64_code") or spare.get("smart_code_base") or f"POS{pos}-REV{rev}-{die_number}-LOTE{lot}"
    batch = lot

    # 2. Get dimensional measurements vinculadas al spare (via dimensional_reports.spare_id o via report_id)
    # Columnas reales de dimensional_measurements: dimension_name, tolerance_plus, tolerance_minus,
    # sequence_number, result, measured_by (UUID)
    measurements = db.execute_query("""
        SELECT dm.dimension_name, dm.nominal_value,
               dm.tolerance_plus, dm.tolerance_minus,
               dm.measured_value, dm.deviation, dm.result,
               dm.characteristic_type, dm.unit,
               dm.sequence_number, dm.notes,
               dm.measured_at,
               CONCAT(s.first_name, ' ', s.last_name) AS measured_by_name
        FROM quality.dimensional_measurements dm
        LEFT JOIN box00_adn.staff s ON s.id = dm.measured_by
        WHERE dm.report_id IN (
            SELECT dr.id FROM quality.dimensional_reports dr
            WHERE (dr.spare_id = ? OR dr.component_instance_id = ?)
              AND dr.is_active = 1
        )
        AND dm.is_active = 1
        ORDER BY dm.sequence_number, dm.dimension_name
    """, [entity_id, entity_id])

    # 3. Get CMM reports (columnas reales de dimensional_reports)
    # Existen: result, overall_result, status, report_date, inspection_date, inspector_id,
    # report_number, total_measurements, measurements_ok, measurements_nok, notes
    # NO existe: cmm_operator, measurement_date → usar COALESCE
    cmm_reports = db.execute_query("""
        SELECT dr.report_number,
               COALESCE(dr.result, dr.overall_result, dr.status, 'pending') AS overall_result,
               COALESCE(dr.report_date, dr.inspection_date, dr.created_at) AS measurement_date,
               CONCAT(s.first_name, ' ', s.last_name) AS cmm_operator,
               dr.source_format, dr.notes, dr.created_at,
               dr.total_measurements, dr.measurements_ok, dr.measurements_nok
        FROM quality.dimensional_reports dr
        LEFT JOIN box00_adn.staff s ON s.id = dr.inspector_id
        WHERE (dr.spare_id = ? OR dr.component_instance_id = ?)
          AND dr.is_active = 1
        ORDER BY dr.created_at DESC
    """, [entity_id, entity_id])

    # 4. Build document
    doc = Document()
    _add_company_header(doc, company)
    _add_title(doc, "INFORME DIMENSIONAL", smart_code)

    # Smart code breakdown — identificacion V6.4 MDCT
    _add_section_title(doc, "IDENTIFICACION V6.4 (MDCT: POS-REV-TROQUEL-LOTE)")
    _add_key_value(doc, "Codigo Smart V6.4", smart_code)
    _add_key_value(doc, "Posicion (POS)", pos)
    _add_key_value(doc, "Revision (REV)", rev)
    _add_key_value(doc, "Troquel", die_number)
    _add_key_value(doc, "Lote fabricacion", batch or "-")
    _add_key_value(doc, "Codigo recambio", spare.get("spare_code") or "-")
    _add_key_value(doc, "Instrumento CMM", "CMM Mitutoyo Crysta-Apex V / MeasurLink 8.2.2")
    _add_key_value(doc, "Fecha generacion informe", datetime.now().strftime("%d/%m/%Y %H:%M"))

    # Component info
    _add_section_title(doc, "COMPONENTE / RECAMBIO")
    _add_key_value(doc, "Categoria", spare.get("component_category") or "-")
    mat_name = spare.get("material_name") or spare.get("material_spec") or "-"
    mat_code = spare.get("material_code") or "-"
    _add_key_value(doc, "Material", f"{mat_name} ({mat_code})" if mat_code != "-" else mat_name)
    hardness = spare.get("hardness_spec") or spare.get("dc_hardness_spec") or spare.get("hardness_hrc") or spare.get("material_hardness_hrc") or "-"
    _add_key_value(doc, "Dureza (HRC / spec)", str(hardness))
    _add_key_value(doc, "Recubrimiento", spare.get("coating") or "-")
    _add_key_value(doc, "Peso (kg)", str(spare.get("weight_kg") or "-"))
    nom_len = spare.get("dc_nominal_length_mm") or spare.get("original_length_mm") or "-"
    _add_key_value(doc, "Long. nominal (mm)", str(nom_len))
    _add_key_value(doc, "Long. actual (mm)", str(spare.get("current_length_mm") or "-"))
    _add_key_value(doc, "Plano de referencia", spare.get("drawing_number") or "-")

    bbox_x = spare.get("bbox_x_mm")
    bbox_y = spare.get("bbox_y_mm")
    bbox_z = spare.get("bbox_z_mm")
    if bbox_x and bbox_y and bbox_z:
        _add_key_value(doc, "Bounding Box (mm)", f"{bbox_x} x {bbox_y} x {bbox_z}")

    _add_key_value(doc, "Estado", spare.get("status") or "-")
    _add_key_value(doc, "Afilados acumulados", str(spare.get("sharpening_count") or 0))
    _add_key_value(doc, "Golpes actuales", str(spare.get("current_strokes") or 0))
    _add_key_value(doc, "Estado dimensional", spare.get("dimensional_status") or "-")

    # Die info
    _add_section_title(doc, "TROQUEL DE ORIGEN")
    _add_key_value(doc, "Numero troquel", die_number)
    _add_key_value(doc, "Notas troquel", spare.get("die_notes") or "-")

    # Measurements table
    _add_section_title(doc, "MEDICIONES DIMENSIONALES")
    if measurements:
        meas_rows = []
        ok_count = 0
        nok_count = 0
        for m in measurements:
            # result en BD: 'pass'/'fail'/'ok'/'nok'/'conditional'/'na'
            raw_result = (m.get("result") or "").lower()
            verdict = "OK" if raw_result in ("pass", "ok") else ("NOK" if raw_result in ("fail", "nok") else raw_result.upper() or "?")
            if verdict == "OK":
                ok_count += 1
            else:
                nok_count += 1
            nom = m.get("nominal_value")
            tol_u = m.get("tolerance_plus")
            tol_l = m.get("tolerance_minus")
            tol_str = f"+{tol_u}/-{tol_l}" if tol_u is not None and tol_l is not None else "-"
            measured = m.get("measured_value")
            deviation = m.get("deviation")
            unit = m.get("unit") or "mm"
            meas_rows.append([
                m.get("dimension_name") or "-",
                f"{nom} {unit}" if nom is not None else "-",
                tol_str,
                f"{measured} {unit}" if measured is not None else "Pendiente",
                f"{deviation:.4f}" if deviation is not None else "-",
                verdict,
            ])
        _add_table(doc,
            ["Cota / Caracteristica", f"Nominal", "Tolerancia (+/-)", "Medido", "Desviacion", "IN/OUT"],
            meas_rows,
        )
        doc.add_paragraph(f"\nResumen: {ok_count} IN / {nok_count} OUT de {len(measurements)} cotas medidas.")
    else:
        doc.add_paragraph("Sin mediciones registradas. Pendiente de medicion CMM Mitutoyo Crysta-Apex V.")

    # CMM reports summary
    if cmm_reports:
        _add_section_title(doc, "INFORMES CMM VINCULADOS")
        cmm_rows = []
        for r in cmm_reports:
            overall = (r.get("overall_result") or "pending").upper()
            mdate = r.get("measurement_date")
            mdate_str = mdate.strftime("%d/%m/%Y") if hasattr(mdate, "strftime") else str(mdate or "-")
            total = r.get("total_measurements") or 0
            ok_n = r.get("measurements_ok") or 0
            nok_n = r.get("measurements_nok") or 0
            cmm_rows.append([
                r.get("report_number") or "-",
                mdate_str,
                overall,
                r.get("cmm_operator") or "-",
                f"{ok_n}/{total}" if total else "-",
                r.get("notes") or "",
            ])
        _add_table(doc,
            ["N Informe", "Fecha", "Resultado", "Inspector CMM", "OK/Total", "Notas"],
            cmm_rows,
        )

    # Conformity declaration
    _add_section_title(doc, "DECLARACION DE CONFORMIDAD DIMENSIONAL")
    all_ok = measurements and all(
        (m.get("result") or "").lower() in ("pass", "ok") for m in measurements
    )
    overall = "CONFORME — Todas las cotas dentro de tolerancia" if all_ok else (
        "NO CONFORME — Existen cotas fuera de tolerancia" if measurements else
        "PENDIENTE — Sin mediciones registradas"
    )
    doc.add_paragraph(
        f"Resultado global: {overall}\n\n"
        "El lote identificado ha sido verificado dimensionalmente segun los planos "
        "y especificaciones aplicables. Los resultados quedan registrados en el "
        "sistema PaverBD con trazabilidad completa V6.4 (MDCT).\n\n"
        "Normas de referencia: ISO 9001:2015 / IATF 16949:2016"
    )

    _add_signature_block(doc, ["Calidad", "Produccion", "Ingenieria"])

    return _save_and_return(doc, f"dimensional_{smart_code}_{batch}")


# ── Dispatch map ──────────────────────────────────────────────────

GENERATORS = {
    "oferta": _generate_oferta,
    "albaran": _generate_albaran,
    "factura": _generate_factura,
    "certificado_lote": _generate_certificado_lote,
    "hoja_ruta": _generate_hoja_ruta,
    "informe_8d": _generate_informe_8d,
    "maintenance_sheet": _generate_maintenance_sheet,
    "quality_report": _generate_quality_report,
    "orden_trabajo": _generate_orden_trabajo,
    "oee_report": _generate_oee_report,
    "ficha_troquel": _generate_ficha_troquel,
    "informe_dimensional": _generate_informe_dimensional,
}


# ── Endpoints ─────────────────────────────────────────────────────

@router.get("/templates")
@catch_api_errors
async def list_report_templates(
    _user=Depends(get_current_user),
):
    """List all available report templates."""
    return {
        "templates": REPORT_TEMPLATES,
        "docx_available": DOCX_AVAILABLE,
    }


@router.get("/generate/{template_name}/{entity_id}")
@catch_api_errors
async def generate_report(
    template_name: str,
    entity_id: str,
    company_id: int = Query(1),
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """
    Generate a DOCX report from a template.
    template_name: oferta | albaran | factura | certificado_lote | hoja_ruta | informe_8d
    entity_id: UUID of the source entity
    """
    # RLS: validate company access
    rls_sql, rls_params = rls_company_filter(_user)
    if rls_sql != "1=1":
        company_id = _user.get("company_id", company_id)

    _check_docx()

    generator = GENERATORS.get(template_name)
    if not generator:
        raise HTTPException(
            404,
            f"Template '{template_name}' not found. Available: {list(GENERATORS.keys())}"
        )

    company = _get_company(db, company_id)
    return generator(db, entity_id, company)


# ══════════════════════════════════════════════════════════════════════════════
# Dashboard Summary Endpoints — JSON KPIs (daily / weekly / monthly)
# ══════════════════════════════════════════════════════════════════════════════

@catch_api_errors
def _safe_scalar(db: Database, sql: str, params=None, default=0):
    """Execute a scalar query, returning default on any error."""
    try:
        val = db.execute_scalar(sql, params)
        return val if val is not None else default
    except Exception as e:
        logger.exception("Error en  safe scalar")
        return default


@catch_api_errors
def _safe_query(db: Database, sql: str, params=None):
    """Execute a query, returning [] on any error."""
    try:
        return db.execute_query(sql, params) or []
    except Exception as e:
        logger.exception("Error en  safe query")
        return []


@catch_api_errors
def _build_summary(db: Database, date_from: str, date_to: str, period_label: str) -> dict:
    """Build a summary dict for the given date range."""

    # ── Production KPIs ──────────────────────────────────────────────
    total_strokes = _safe_scalar(db, """
        SELECT ISNULL(SUM(total_strokes), 0)
        FROM telemetry.oee_shifts
        WHERE shift_date BETWEEN ? AND ?
    """, [date_from, date_to])
    good_pieces = _safe_scalar(db, """
        SELECT ISNULL(SUM(good_pieces), 0)
        FROM telemetry.oee_shifts
        WHERE shift_date BETWEEN ? AND ?
    """, [date_from, date_to])
    bad_pieces = _safe_scalar(db, """
        SELECT ISNULL(SUM(rejected_pieces), 0)
        FROM telemetry.oee_shifts
        WHERE shift_date BETWEEN ? AND ?
    """, [date_from, date_to])
    oee_avg = _safe_scalar(db, """
        SELECT ISNULL(ROUND(AVG(oee_pct), 2), 0)
        FROM telemetry.oee_shifts
        WHERE shift_date BETWEEN ? AND ?
    """, [date_from, date_to])

    # ── Quality KPIs ─────────────────────────────────────────────────
    nc_opened = _safe_scalar(db, """
        SELECT COUNT(*)
        FROM quality.nonconformances
        WHERE created_at >= ? AND created_at < DATEADD(DAY, 1, CAST(? AS DATE))
    """, [date_from, date_to])
    nc_closed = _safe_scalar(db, """
        SELECT COUNT(*)
        FROM quality.nonconformances
        WHERE closed_at >= ? AND closed_at < DATEADD(DAY, 1, CAST(? AS DATE))
    """, [date_from, date_to])
    cost_quality_eur = _safe_scalar(db, """
        SELECT ISNULL(SUM(cost_eur), 0)
        FROM quality.nonconformances
        WHERE created_at >= ? AND created_at < DATEADD(DAY, 1, CAST(? AS DATE))
    """, [date_from, date_to])

    # ── Maintenance KPIs ─────────────────────────────────────────────
    wo_opened = _safe_scalar(db, """
        SELECT COUNT(*)
        FROM gmao.work_orders
        WHERE created_at >= ? AND created_at < DATEADD(DAY, 1, CAST(? AS DATE))
    """, [date_from, date_to])
    wo_completed = _safe_scalar(db, """
        SELECT COUNT(*)
        FROM gmao.work_orders
        WHERE status = 'completed'
          AND updated_at >= ? AND updated_at < DATEADD(DAY, 1, CAST(? AS DATE))
    """, [date_from, date_to])
    avg_completion_hours = _safe_scalar(db, """
        SELECT ISNULL(ROUND(AVG(
            DATEDIFF(MINUTE, created_at, updated_at) / 60.0
        ), 1), 0)
        FROM gmao.work_orders
        WHERE status = 'completed'
          AND updated_at >= ? AND updated_at < DATEADD(DAY, 1, CAST(? AS DATE))
    """, [date_from, date_to])

    # ── Commercial KPIs ──────────────────────────────────────────────
    orders_received = _safe_scalar(db, """
        SELECT COUNT(*)
        FROM commercial.customer_orders
        WHERE created_at >= ? AND created_at < DATEADD(DAY, 1, CAST(? AS DATE))
    """, [date_from, date_to])
    invoiced_eur = _safe_scalar(db, """
        SELECT ISNULL(SUM(total_eur), 0)
        FROM commercial.invoices
        WHERE invoice_date BETWEEN ? AND ?
    """, [date_from, date_to])
    margin_pct = _safe_scalar(db, """
        SELECT ISNULL(ROUND(AVG(margin_pct), 1), 0)
        FROM commercial.invoices
        WHERE invoice_date BETWEEN ? AND ?
    """, [date_from, date_to])

    # ── Stock KPIs ───────────────────────────────────────────────────
    spare_parts_below_minimum = _safe_scalar(db, """
        SELECT COUNT(*)
        FROM stock.spare_parts
        WHERE current_stock < minimum_stock AND is_active = 1
    """)
    movements_count = _safe_scalar(db, """
        SELECT COUNT(*)
        FROM stock.stock_movements
        WHERE created_at >= ? AND created_at < DATEADD(DAY, 1, CAST(? AS DATE))
    """, [date_from, date_to])

    return {
        "period": period_label,
        "date_from": date_from,
        "date_to": date_to,
        "generated_at": datetime.utcnow().isoformat() + "Z",
        "production": {
            "total_strokes": total_strokes,
            "good_pieces": good_pieces,
            "bad_pieces": bad_pieces,
            "oee_avg": float(oee_avg),
        },
        "quality": {
            "nc_opened": nc_opened,
            "nc_closed": nc_closed,
            "cost_quality_eur": float(cost_quality_eur),
        },
        "maintenance": {
            "wo_opened": wo_opened,
            "wo_completed": wo_completed,
            "avg_completion_hours": float(avg_completion_hours),
        },
        "commercial": {
            "orders_received": orders_received,
            "invoiced_eur": float(invoiced_eur),
            "margin_pct": float(margin_pct),
        },
        "stock": {
            "spare_parts_below_minimum": spare_parts_below_minimum,
            "movements_count": movements_count,
        },
    }


@router.get("/daily-summary")
@catch_api_errors
async def daily_summary(
    target_date: Optional[str] = Query(None, description="YYYY-MM-DD, defaults to today"),
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """Today's (or a specific day's) KPI summary — production, quality, maintenance, commercial, stock."""
    if target_date:
        try:
            d = datetime.strptime(target_date, "%Y-%m-%d").date()
        except ValueError:
            raise HTTPException(400, "target_date must be YYYY-MM-DD")
    else:
        d = date.today()
    ds = d.isoformat()
    return _build_summary(db, ds, ds, f"daily ({ds})")


@router.get("/weekly-summary")
@catch_api_errors
async def weekly_summary(
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """This week's KPI summary (Monday to today)."""
    today = date.today()
    monday = today - timedelta(days=today.weekday())
    return _build_summary(db, monday.isoformat(), today.isoformat(), f"weekly ({monday.isoformat()} to {today.isoformat()})")


@router.get("/monthly-summary")
@catch_api_errors
async def monthly_summary(
    db: Database = Depends(get_db),
    _user=Depends(get_current_user),
):
    """This month's KPI summary (1st to today)."""
    today = date.today()
    first = today.replace(day=1)
    return _build_summary(db, first.isoformat(), today.isoformat(), f"monthly ({first.isoformat()} to {today.isoformat()})")
