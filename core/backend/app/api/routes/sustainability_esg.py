"""
Sustainability ESG Router — PaverBD (Migración 39)
Endpoints para Energy, Carbon, Targets/Scorecard, Waste, Water, Supplier ESG, Emission Factors.

Rol 17 (Sostenibilidad): generosidad intergeneracional
"""

import logging
from typing import Any, Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from app.database import db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ═══════════════════════════════════════════════════════════════════════════════
# PYDANTIC MODELS
# ═══════════════════════════════════════════════════════════════════════════════


class EnergyReadingCreate(BaseModel):
    machine_id: Optional[str] = None
    energy_source: str
    kwh_consumed: float
    shift_date: str
    shift_number: Optional[int] = None
    cost_eur: Optional[float] = None
    company_id: Optional[Any] = None


class PCFCreate(BaseModel):
    product_id: Optional[str] = None
    die_id: Optional[str] = None
    calculation_date: str
    material_co2_kg: float = 0
    energy_co2_kg: float = 0
    transport_co2_kg: float = 0
    waste_co2_kg: float = 0
    recycling_credit_kg: float = 0
    total_co2_kg: float = 0
    co2_per_piece_kg: Optional[float] = None
    pieces_produced: Optional[int] = None
    company_id: Optional[Any] = None


class TargetUpdate(BaseModel):
    current_value: Optional[float] = None
    current_year: Optional[int] = None


class WasteRecordCreate(BaseModel):
    waste_type: str
    material_type: Optional[str] = None
    weight_kg: float
    destination: str
    waste_date: str
    recycler_name: Optional[str] = None
    revenue_eur: Optional[float] = None
    company_id: Optional[Any] = None


class WaterConsumptionCreate(BaseModel):
    source: Optional[str] = None
    volume_m3: float
    record_date: str
    area_name: Optional[str] = None
    cost_eur: Optional[float] = None
    company_id: Optional[Any] = None


class SupplierEsgScoreCreate(BaseModel):
    supplier_id: Optional[str] = None
    supplier_name: str
    assessment_year: int
    assessed_at: str
    environmental_score: Optional[float] = None
    social_score: Optional[float] = None
    governance_score: Optional[float] = None
    overall_esg: Optional[float] = None
    has_iso14001: Optional[bool] = None
    has_iso50001: Optional[bool] = None
    has_ecodesign: Optional[bool] = None
    carbon_disclosure: Optional[bool] = None
    risk_level: Optional[str] = None
    assessment_method: Optional[str] = None
    notes: Optional[str] = None


# ═══════════════════════════════════════════════════════════════════════════════
# ENERGY
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/energy")
@catch_api_errors
async def list_energy_readings(
    machine_id: Optional[str] = None,
    energy_source: Optional[str] = None,
    shift_date_from: Optional[str] = None,
    shift_date_to: Optional[str] = None,
    company_id: int = Query(20),
    user: dict = Depends(get_current_user),
):
    """List energy readings with optional filters."""
    rls_sql, rls_params = rls_company_filter(user)
    conditions = [rls_sql]
    params = list(rls_params)

    if machine_id:
        conditions.append("machine_id = ?")
        params.append(machine_id)
    if energy_source:
        conditions.append("energy_source = ?")
        params.append(energy_source)
    if shift_date_from:
        conditions.append("shift_date >= ?")
        params.append(shift_date_from)
    if shift_date_to:
        conditions.append("shift_date <= ?")
        params.append(shift_date_to)

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""SELECT TOP 500 *
            FROM sustainability.energy_readings
            WHERE {where}
            ORDER BY shift_date DESC""",
        tuple(params),
    )
    return {"energy_readings": rows, "count": len(rows)}


@router.post("/energy")
@catch_api_errors
async def create_energy_reading(req: EnergyReadingCreate, user: dict = Depends(require_permission(2))):
    """Create a new energy reading."""
    db.execute_non_query(
        """INSERT INTO sustainability.energy_readings
               (machine_id, energy_source, kwh_consumed, shift_date,
                shift_number, cost_eur, company_id)
           VALUES (?, ?, ?, ?, ?, ?, ?)""",
        (
            req.machine_id, req.energy_source, req.kwh_consumed,
            req.shift_date, req.shift_number, req.cost_eur, req.company_id,
        ),
    )
    return {"status": "created"}


@router.get("/energy/summary")
@catch_api_errors
async def energy_summary(
    company_id: int = Query(20),
    user: dict = Depends(get_current_user),
):
    """Aggregated energy consumption by source and month."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query(
        f"""SELECT energy_source,
                  YEAR(shift_date) AS year,
                  MONTH(shift_date) AS month,
                  SUM(kwh_consumed) AS total_kwh,
                  SUM(cost_eur) AS total_cost_eur,
                  COUNT(*) AS reading_count
           FROM sustainability.energy_readings
           WHERE {rls_sql}
           GROUP BY energy_source, YEAR(shift_date), MONTH(shift_date)
           ORDER BY year DESC, month DESC, energy_source""",
        tuple(rls_params) if rls_params else None,
    )
    return {"summary": rows, "count": len(rows)}


# ═══════════════════════════════════════════════════════════════════════════════
# CARBON
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/carbon")
@catch_api_errors
async def carbon_summary(
    year: Optional[int] = None,
    company_id: Optional[int] = None,
    user: dict = Depends(get_current_user),
):
    """Carbon summary from v_carbon_summary view."""
    rls_sql, rls_params = rls_company_filter(user)
    conditions = [rls_sql]
    params = list(rls_params)

    if year:
        conditions.append("year = ?")
        params.append(year)
    if company_id:
        conditions.append("company_id = ?")
        params.append(company_id)

    where = " AND ".join(conditions)
    rows = db.execute_query(
        f"""SELECT *
            FROM sustainability.v_carbon_summary
            WHERE {where}
            ORDER BY year DESC""",
        tuple(params) if params else None,
    )
    return {"carbon_summary": rows, "count": len(rows)}


@router.get("/pcf")
@catch_api_errors
async def list_pcf(user: dict = Depends(get_current_user)):
    """List product carbon footprint records."""
    rows = db.execute_query(
        """SELECT TOP 500 id, die_id, product_id, production_order_id, calculation_date,
               material_co2_kg, energy_co2_kg, transport_co2_kg, waste_co2_kg, recycling_credit_kg,
               total_co2_kg, co2_per_piece_kg, pieces_produced, notes, created_at
           FROM sustainability.product_carbon_footprint
           ORDER BY calculation_date DESC"""
    )
    return {"pcf": rows, "count": len(rows)}


@router.get("/pcf/{pcf_id}/export")
@catch_api_errors
async def export_pcf(
    pcf_id: str,
    format: str = Query("json", pattern="^(json|pdf)$"),
    user: dict = Depends(get_current_user),
):
    """Exportar PCF certificado ISO 14067 §7.2.4 en formato JSON o PDF.

    Incluye: factores de emisión aplicados, desglose por fase del ciclo de vida,
    lote/producto vinculado y firma digital SHA-256 del documento.
    """
    import hashlib
    import json
    from datetime import datetime, timezone

    # ── 1. Recuperar registro PCF ─────────────────────────────────────────────
    rows = db.execute_query(
        """SELECT pcf.id, pcf.die_id, pcf.product_id, pcf.production_order_id,
                  pcf.calculation_date, pcf.material_co2_kg, pcf.energy_co2_kg,
                  pcf.transport_co2_kg, pcf.waste_co2_kg, pcf.recycling_credit_kg,
                  pcf.total_co2_kg, pcf.co2_per_piece_kg, pcf.pieces_produced,
                  pcf.notes, pcf.created_at, pcf.created_by, pcf.is_demo_data
           FROM sustainability.product_carbon_footprint pcf
           WHERE pcf.id = ?""",
        (pcf_id,),
    )
    if not rows:
        raise HTTPException(status_code=404, detail=f"PCF {pcf_id} no encontrado")

    rec = rows[0]

    # ── 2. Recuperar factores de emisión activos (contexto ISO 14067) ─────────
    ef_rows = db.execute_query(
        """SELECT factor_code, factor_name, category, unit, co2_kg_per_unit, source, valid_from, valid_to
           FROM sustainability.emission_factors
           WHERE is_active = 1
           ORDER BY category, factor_code"""
    )

    # ── 3. Construir documento PCF ISO 14067 §7.2.4 ──────────────────────────
    calculation_date_str = str(rec.get("calculation_date", ""))
    generated_at = datetime.now(timezone.utc).isoformat()

    lifecycle_phases = {
        "A1_A3_material_extraction_and_manufacturing": {
            "phase": "A1-A3",
            "description": "Extracción de materias primas y fabricación",
            "co2_kg": float(rec.get("material_co2_kg") or 0),
        },
        "A4_transport_to_customer": {
            "phase": "A4",
            "description": "Transporte al cliente",
            "co2_kg": float(rec.get("transport_co2_kg") or 0),
        },
        "B_energy_use_in_production": {
            "phase": "B",
            "description": "Uso energético en producción",
            "co2_kg": float(rec.get("energy_co2_kg") or 0),
        },
        "C_waste_and_end_of_life": {
            "phase": "C",
            "description": "Residuos y fin de vida",
            "co2_kg": float(rec.get("waste_co2_kg") or 0),
        },
        "D_recycling_credits": {
            "phase": "D",
            "description": "Créditos por reciclaje (módulo opcional ISO 14067)",
            "co2_kg": -float(rec.get("recycling_credit_kg") or 0),
        },
    }

    pcf_doc: dict = {
        "schema": "ISO_14067:2018_PCF_Export_v1",
        "standard": "ISO 14067:2018 — Greenhouse gases — Carbon footprint of products",
        "clause": "§7.2.4 Resultados del PCF",
        "generated_at": generated_at,
        "system": "PaverBD",
        "product_carbon_footprint": {
            "pcf_id": str(rec.get("id", "")),
            "product_id": str(rec.get("product_id") or ""),
            "die_id": str(rec.get("die_id") or ""),
            "production_order_id": str(rec.get("production_order_id") or ""),
            "calculation_date": calculation_date_str,
            "pieces_produced": rec.get("pieces_produced"),
            "notes": rec.get("notes"),
            "data_quality": "demo" if rec.get("is_demo_data") else "production",
        },
        "results_iso14067_s7_2_4": {
            "total_co2_kg": float(rec.get("total_co2_kg") or 0),
            "co2_per_piece_kg": float(rec.get("co2_per_piece_kg") or 0),
            "unit": "kg CO2-eq / pieza",
            "system_boundary": "cradle-to-gate-with-options",
            "lifecycle_phases": lifecycle_phases,
        },
        "emission_factors_applied": [
            {
                "factor_code": ef.get("factor_code"),
                "factor_name": ef.get("factor_name"),
                "category": ef.get("category"),
                "unit": ef.get("unit"),
                "co2_kg_per_unit": float(ef.get("co2_kg_per_unit") or 0),
                "source": ef.get("source"),
                "valid_from": str(ef.get("valid_from", "")),
                "valid_to": str(ef.get("valid_to") or ""),
            }
            for ef in ef_rows
        ],
        "created_by": str(rec.get("created_by") or ""),
        "created_at": str(rec.get("created_at", "")),
    }

    # ── 4. Firma digital SHA-256 del payload ──────────────────────────────────
    canonical = json.dumps(pcf_doc, ensure_ascii=False, sort_keys=True)
    digest = hashlib.sha256(canonical.encode("utf-8")).hexdigest()
    pcf_doc["digital_signature"] = {
        "algorithm": "SHA-256",
        "digest": digest,
        "signed_at": generated_at,
        "note": "SHA-256 del payload canonicalizado (sort_keys=True, ensure_ascii=False)",
    }

    # ── 5. Respuesta JSON ──────────────────────────────────────────────────────
    if format == "json":
        return pcf_doc

    # ── 6. Respuesta PDF (fpdf2) ───────────────────────────────────────────────
    try:
        from fpdf import FPDF
        from fastapi.responses import Response

        pdf = FPDF()
        pdf.set_auto_page_break(auto=True, margin=15)
        pdf.add_page()

        from fpdf.enums import XPos, YPos

        # Cabecera
        pdf.set_font("Helvetica", "B", 16)
        pdf.cell(0, 10, "Product Carbon Footprint (PCF)", new_x=XPos.LMARGIN, new_y=YPos.NEXT, align="C")
        pdf.set_font("Helvetica", "", 11)
        pdf.cell(0, 7, "ISO 14067:2018 - Seccion 7.2.4", new_x=XPos.LMARGIN, new_y=YPos.NEXT, align="C")
        pdf.cell(0, 7, f"PaverBD | Generado: {generated_at[:19]} UTC", new_x=XPos.LMARGIN, new_y=YPos.NEXT, align="C")
        pdf.ln(5)

        # Identificacion
        pdf.set_font("Helvetica", "B", 12)
        pdf.cell(0, 8, "Identificacion del producto", new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.set_font("Helvetica", "", 10)
        pcf_section = pcf_doc["product_carbon_footprint"]
        for k, v in pcf_section.items():
            if v:
                pdf.cell(0, 6, f"  {k}: {v}", new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.ln(3)

        # Resultados ISO 14067
        pdf.set_font("Helvetica", "B", 12)
        pdf.cell(0, 8, "Resultados PCF (ISO 14067 sec.7.2.4)", new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.set_font("Helvetica", "", 10)
        res = pcf_doc["results_iso14067_s7_2_4"]
        pdf.cell(0, 6, f"  CO2 total: {res['total_co2_kg']:.4f} kg CO2-eq", new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.cell(0, 6, f"  CO2 por pieza: {res['co2_per_piece_kg']:.6f} kg CO2-eq/pieza", new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.cell(0, 6, f"  Frontera del sistema: {res['system_boundary']}", new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.ln(3)

        # Fases del ciclo de vida
        pdf.set_font("Helvetica", "B", 12)
        pdf.cell(0, 8, "Fases del ciclo de vida", new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.set_font("Helvetica", "", 10)
        for phase_key, phase_data in res["lifecycle_phases"].items():
            pdf.cell(
                0, 6,
                f"  [{phase_data['phase']}] {phase_data['description']}: {phase_data['co2_kg']:.4f} kg CO2-eq",
                new_x=XPos.LMARGIN, new_y=YPos.NEXT,
            )
        pdf.ln(3)

        # Firma digital
        pdf.set_font("Helvetica", "B", 12)
        pdf.cell(0, 8, "Firma Digital", new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.set_font("Helvetica", "", 9)
        sig = pcf_doc["digital_signature"]
        pdf.cell(0, 5, f"  Algoritmo: {sig['algorithm']}", new_x=XPos.LMARGIN, new_y=YPos.NEXT)
        pdf.multi_cell(0, 5, f"  Digest: {sig['digest']}")
        pdf.cell(0, 5, f"  Firmado: {sig['signed_at']}", new_x=XPos.LMARGIN, new_y=YPos.NEXT)

        # Pie de pagina
        pdf.ln(5)
        pdf.set_font("Helvetica", "I", 8)
        pdf.cell(0, 5, "Documento generado automaticamente por PaverBD. Verificar con digest SHA-256.", new_x=XPos.LMARGIN, new_y=YPos.NEXT, align="C")

        pdf_bytes = pdf.output()
        filename = f"PCF_{pcf_id[:8]}_{calculation_date_str}.pdf"
        return Response(
            content=bytes(pdf_bytes),
            media_type="application/pdf",
            headers={"Content-Disposition": f'attachment; filename="{filename}"'},
        )
    except ImportError:
        raise HTTPException(
            status_code=501,
            detail="fpdf2 no disponible. Instalar: pip install fpdf2. Usar format=json como alternativa.",
        )


@router.post("/pcf")
@catch_api_errors
async def create_pcf(req: PCFCreate, user: dict = Depends(require_permission(2))):
    """Create a product carbon footprint record."""
    db.execute_non_query(
        """INSERT INTO sustainability.product_carbon_footprint
               (product_id, die_id, calculation_date,
                material_co2_kg, energy_co2_kg, transport_co2_kg,
                waste_co2_kg, recycling_credit_kg, total_co2_kg,
                co2_per_piece_kg, pieces_produced, company_id)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            req.product_id, req.die_id, req.calculation_date,
            req.material_co2_kg, req.energy_co2_kg, req.transport_co2_kg,
            req.waste_co2_kg, req.recycling_credit_kg, req.total_co2_kg,
            req.co2_per_piece_kg, req.pieces_produced, req.company_id,
        ),
    )
    return {"status": "created"}


# ═══════════════════════════════════════════════════════════════════════════════
# TARGETS & SCORECARD
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/targets")
@catch_api_errors
async def list_targets(user: dict = Depends(get_current_user)):
    """List sustainability targets."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query(
        f"""SELECT target_id, target_code, category, description, metric_unit, baseline_year,
               baseline_value, target_year, target_value, current_value, current_year,
               reduction_pct, sdg_alignment, created_at, on_track, company_id
           FROM sustainability.sustainability_targets
           WHERE {rls_sql}
           ORDER BY target_year DESC""",
        tuple(rls_params) if rls_params else None
    )
    return {"targets": rows, "count": len(rows)}


@router.put("/targets/{target_id}")
@catch_api_errors
async def update_target(target_id: int, req: TargetUpdate, user: dict = Depends(require_permission(2))):
    """Update current_value and current_year on a sustainability target."""
    sets = []
    params = []

    if req.current_value is not None:
        sets.append("current_value = ?")
        params.append(req.current_value)
    if req.current_year is not None:
        sets.append("current_year = ?")
        params.append(req.current_year)

    if not sets:
        raise HTTPException(status_code=400, detail="No fields to update")

    params.append(target_id)
    db.execute_non_query(
        f"""UPDATE sustainability.sustainability_targets
            SET {', '.join(sets)}
            WHERE id = ?""",
        tuple(params),
    )
    return {"status": "updated", "target_id": target_id}


@router.get("/scorecard")
@catch_api_errors
async def esg_scorecard(user: dict = Depends(get_current_user)):
    """ESG scorecard from v_esg_scorecard view."""
    rows = db.execute_query(
        "SELECT * FROM sustainability.v_esg_scorecard"
    )
    return {"scorecard": rows, "count": len(rows)}


# ═══════════════════════════════════════════════════════════════════════════════
# WASTE
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/waste")
@catch_api_errors
async def list_waste(
    waste_type: Optional[str] = None,
    destination: Optional[str] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    user: dict = Depends(get_current_user),
):
    """List waste records with optional filters."""
    conditions = []
    params = []

    if waste_type:
        conditions.append("waste_type = ?")
        params.append(waste_type)
    if destination:
        conditions.append("destination = ?")
        params.append(destination)
    if date_from:
        conditions.append("waste_date >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("waste_date <= ?")
        params.append(date_to)

    where = " AND ".join(conditions) if conditions else "1=1"
    rows = db.execute_query(
        f"""SELECT TOP 500 *
            FROM sustainability.waste_records
            WHERE {where}
            ORDER BY waste_date DESC""",
        tuple(params) if params else None,
    )
    return {"waste": rows, "count": len(rows)}


@router.post("/waste")
@catch_api_errors
async def create_waste(req: WasteRecordCreate, user: dict = Depends(require_permission(2))):
    """Create a waste record."""
    db.execute_non_query(
        """INSERT INTO sustainability.waste_records
               (waste_type, material_type, weight_kg, destination,
                waste_date, recycler_name, revenue_eur, company_id)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            req.waste_type, req.material_type, req.weight_kg, req.destination,
            req.waste_date, req.recycler_name, req.revenue_eur, req.company_id,
        ),
    )
    return {"status": "created"}


@router.get("/waste/summary")
@catch_api_errors
async def waste_summary(user: dict = Depends(get_current_user)):
    """Waste summary from v_waste_summary view."""
    rows = db.execute_query(
        "SELECT * FROM sustainability.v_waste_summary"
    )
    return {"summary": rows, "count": len(rows)}


# ═══════════════════════════════════════════════════════════════════════════════
# WATER
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/water")
@catch_api_errors
async def list_water(user: dict = Depends(get_current_user)):
    """List water consumption records."""
    rls_sql, rls_params = rls_company_filter(user)
    rows = db.execute_query(
        f"""SELECT TOP 500 *
           FROM sustainability.water_consumption
           WHERE {rls_sql}
           ORDER BY record_date DESC""",
        tuple(rls_params) if rls_params else None,
    )
    return {"water": rows, "count": len(rows)}


@router.post("/water")
@catch_api_errors
async def create_water(req: WaterConsumptionCreate, user: dict = Depends(require_permission(2))):
    """Create a water consumption record."""
    db.execute_non_query(
        """INSERT INTO sustainability.water_consumption
               (source, volume_m3, record_date, area_name, cost_eur, company_id)
           VALUES (?, ?, ?, ?, ?, ?)""",
        (
            req.source, req.volume_m3, req.record_date,
            req.area_name, req.cost_eur, req.company_id,
        ),
    )
    return {"status": "created"}


# ═══════════════════════════════════════════════════════════════════════════════
# SUPPLIER ESG
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/supplier-esg")
@catch_api_errors
async def list_supplier_esg(user: dict = Depends(get_current_user)):
    """List supplier ESG scores."""
    rows = db.execute_query(
        """SELECT TOP 500 *
           FROM sustainability.supplier_esg_scores
           ORDER BY assessed_at DESC"""
    )
    return {"supplier_esg": rows, "count": len(rows)}


@router.post("/supplier-esg")
@catch_api_errors
async def create_supplier_esg(req: SupplierEsgScoreCreate, user: dict = Depends(require_permission(2))):
    """Create or update a supplier ESG score."""
    db.execute_non_query(
        """INSERT INTO sustainability.supplier_esg_scores
               (supplier_id, supplier_name, assessment_year, assessed_at,
                environmental_score, social_score, governance_score, overall_esg,
                has_iso14001, has_iso50001, has_ecodesign, carbon_disclosure,
                risk_level, assessment_method, notes)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (
            req.supplier_id, req.supplier_name, req.assessment_year, req.assessed_at,
            req.environmental_score, req.social_score, req.governance_score, req.overall_esg,
            req.has_iso14001, req.has_iso50001, req.has_ecodesign, req.carbon_disclosure,
            req.risk_level, req.assessment_method, req.notes,
        ),
    )
    return {"status": "created"}


# ═══════════════════════════════════════════════════════════════════════════════
# EMISSION FACTORS
# ═══════════════════════════════════════════════════════════════════════════════


@router.get("/emission-factors")
@catch_api_errors
async def list_emission_factors(user: dict = Depends(get_current_user)):
    """List emission factors."""
    rows = db.execute_query(
        """SELECT id, factor_code, factor_name, category, unit, co2_kg_per_unit, source,
               valid_from, valid_to, is_active, created_at
           FROM sustainability.emission_factors
           ORDER BY category, factor_name"""
    )
    return {"emission_factors": rows, "count": len(rows)}
