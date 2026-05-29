"""PPAP Generator Routes — PaverBD (Migration 107)
Endpoints for PPAP (Production Part Approval Process) dossier management.

Endpoints:
  GET  /ppap/                           — List PPAP submissions with completeness
  GET  /ppap/{id}                       — PPAP detail with 18 elements
  POST /ppap/                           — Create new PPAP submission
  POST /ppap/{id}/compile               — Auto-link elements from DB sources
  PUT  /ppap/elements/{element_id}      — Update element (upload, mark n/a, approve)
  POST /ppap/{id}/submit                — Change status to enviado
  PUT  /ppap/{id}/customer-response     — Record customer response
  GET  /ppap/{id}/export                — Generate JSON dossier
"""
import logging
from datetime import datetime, timezone
from typing import Any, Optional, List
from uuid import UUID

from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field

from app.database import db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ── 18 PPAP Element Definitions ───────────────────────────────────────────

PPAP_ELEMENTS = [
    (1,  "Design Records", "auto"),
    (2,  "Engineering Change Documents", "auto"),
    (3,  "Customer Engineering Approval", "manual"),
    (4,  "Design FMEA (DFMEA)", "manual"),
    (5,  "Process Flow Diagram", "auto"),
    (6,  "Process FMEA (PFMEA)", "manual"),
    (7,  "Control Plan", "auto"),
    (8,  "MSA - Measurement System Analysis", "manual"),
    (9,  "Dimensional Results", "auto"),
    (10, "Material / Performance Test Results", "manual"),
    (11, "Initial Process Study - SPC (Cpk)", "auto"),
    (12, "Qualified Laboratory Documentation", "manual"),
    (13, "Appearance Approval Report (AAR)", "manual"),
    (14, "Sample Production Parts", "manual"),
    (15, "Master Sample", "manual"),
    (16, "Checking Aids (Gauges, Fixtures)", "manual"),
    (17, "Customer-Specific Requirements", "externo"),
    (18, "Part Submission Warrant (PSW)", "manual"),
]


# ── Models ────────────────────────────────────────────────────────────────

class PpapCreate(BaseModel):
    product_id: Optional[str] = None
    product_name: str
    customer_id: Optional[str] = None
    customer_name: str
    die_id: Optional[str] = None
    ppap_level: int = Field(default=3, ge=1, le=5)
    company_id: Optional[Any] = None


class ElementUpdate(BaseModel):
    status: Optional[str] = None
    source_file_path: Optional[str] = None
    notes: Optional[str] = None
    is_required: Optional[bool] = None


class CustomerResponse(BaseModel):
    customer_response: str  # pendiente/aprobado/aprobado_condicional/rechazado
    customer_response_notes: Optional[str] = None


# ── Endpoints ─────────────────────────────────────────────────────────────

@router.get("/ppap/")
@catch_api_errors
async def list_ppap(
    company_id: int = Query(default=1),
    status: Optional[str] = Query(default=None),
    user: dict = Depends(get_current_user),
):
    """List PPAP submissions with completeness percentages."""
    rls_sql, rls_params = rls_company_filter(user, "")
    query = f"""
        SELECT * FROM quality.v_ppap_completeness
        WHERE {rls_sql}
    """
    params: list = list(rls_params)
    if status:
        query += " AND status = ?"
        params.append(status)
    query += " ORDER BY created_at DESC"
    rows = db.execute_query(query, params) or []
    return {"items": rows, "total": len(rows)}


@router.get("/ppap/{ppap_id}")
@catch_api_errors
async def get_ppap(ppap_id: str, user: dict = Depends(get_current_user)):
    """Get PPAP detail with all 18 elements."""
    rls_sql, rls_params = rls_company_filter(user, "")
    ppap = db.execute_query(
        f"""SELECT id, ppap_code, submission_level, submission_date, product_id, product_name,
               part_number, revision, customer_id, customer_name,
               e01_design_records, e02_eng_change_docs, e03_customer_approval, e04_dfmea,
               e05_process_flow, e06_pfmea, e07_control_plan, e08_msa_studies,
               e09_dimensional_results, e10_material_test_results, e11_initial_process_studies,
               e12_qualified_lab_docs, e13_appearance_approval, e14_sample_parts,
               e15_master_sample, e16_checking_aids, e17_customer_specific_reqs, e18_psw,
               psw_number, psw_weight, psw_material, status, customer_decision,
               customer_decision_date, customer_comments, responsible_id, approved_by,
               is_active, created_at, modified_at, die_id, ppap_level,
               customer_response, customer_response_date, customer_response_notes, company_id
        FROM quality.ppap_submissions WHERE id = ? AND {rls_sql}""", [ppap_id] + rls_params
    )
    if not ppap:
        raise HTTPException(404, "PPAP not found")

    elements = db.execute_query(
        """SELECT id, ppap_id, element_number, element_name, source_type, source_document_chain_id,
               source_file_path, status, notes, reviewed_by, reviewed_at, is_required, created_at, modified_at
           FROM quality.ppap_elements
           WHERE ppap_id = ? ORDER BY element_number""",
        [ppap_id],
    ) or []

    # Completeness summary
    completeness = db.execute_query(
        "SELECT * FROM quality.v_ppap_completeness WHERE ppap_id = ?",
        [ppap_id],
    )

    return {
        "ppap": ppap[0],
        "elements": elements,
        "completeness": completeness[0] if completeness else None,
    }


@router.post("/ppap/")
@catch_api_errors
async def create_ppap(data: PpapCreate, user: dict = Depends(get_current_user)):
    """Create a new PPAP submission and auto-create 18 elements."""
    # Generate code
    code_row = db.execute_query(
        "SELECT 'PPAP-' + FORMAT(NEXT VALUE FOR quality.seq_nc_reactive_code, '0000') AS code"
    )
    if not code_row:
        raise HTTPException(500, "Could not generate PPAP code")

    # Check if sequence exists, if not use a count-based code
    try:
        ppap_code = code_row[0]["code"]
    except (KeyError, IndexError, TypeError):
        count = db.execute_query(
            "SELECT COUNT(*) AS cnt FROM quality.ppap_submissions"
        )
        num = (count[0]["cnt"] if count else 0) + 1
        ppap_code = f"PPAP-{num:04d}"

    # Insert submission
    result = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO quality.ppap_submissions
           (company_id, ppap_code, product_id, product_name, customer_id,
            customer_name, die_id, ppap_level, status, submission_level)
           OUTPUT INSERTED.id INTO @tmp
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'borrador', ?);
           SELECT id FROM @tmp;""",
        [
            current_user["company_id"],
            ppap_code,
            data.product_id,
            data.product_name,
            data.customer_id,
            data.customer_name,
            data.die_id,
            data.ppap_level,
            data.ppap_level,
        ],
    )
    if not result:
        raise HTTPException(500, "Failed to create PPAP")

    ppap_id = result[0]["id"]

    # Create 18 elements
    for num, name, src in PPAP_ELEMENTS:
        db.execute_query(
            """INSERT INTO quality.ppap_elements
               (ppap_id, element_number, element_name, source_type, is_required)
               VALUES (?, ?, ?, ?, 1)""",
            [ppap_id, num, name, src],
        )

    return {"id": str(ppap_id), "ppap_code": ppap_code, "elements_created": 18}


@router.post("/ppap/{ppap_id}/compile")
@catch_api_errors
async def compile_ppap(ppap_id: str, user: dict = Depends(get_current_user)):
    """Run sp_compile_ppap to auto-link elements from DB sources."""
    try:
        result = db.execute_query(
            "EXEC quality.sp_compile_ppap @ppap_id = ?", [ppap_id]
        )
        if result:
            return result[0]
        return {"total": 18, "auto_found": 0, "manual_needed": 18, "complete_pct": 0}
    except (TypeError, IndexError, KeyError) as e:
        logger.debug("PPAP compile data error for %s: %s", ppap_id, str(e))
        return {"total": 18, "auto_found": 0, "manual_needed": 18, "complete_pct": 0}
    except Exception as e:
        logger.exception("PPAP compile failed for %s", ppap_id)
        raise HTTPException(500, "Error interno en compilación PPAP")


@router.put("/ppap/elements/{element_id}")
@catch_api_errors
async def update_element(
    element_id: str,
    data: ElementUpdate,
    user: dict = Depends(get_current_user),
):
    """Update a PPAP element (upload file, mark N/A, approve, etc.)."""
    sets: list[str] = ["modified_at = SYSUTCDATETIME()"]
    params: list = []

    if data.status is not None:
        if data.status not in ("pendiente", "disponible", "no_aplica", "aprobado"):
            raise HTTPException(400, "Invalid status")
        sets.append("status = ?")
        params.append(data.status)
        if data.status == "aprobado":
            sets.append("reviewed_by = ?")
            sets.append("reviewed_at = SYSUTCDATETIME()")
            params.append(user.get("staff_id"))

    if data.source_file_path is not None:
        sets.append("source_file_path = ?")
        params.append(data.source_file_path)
        # Auto-set to disponible if pending
        if data.status is None:
            sets.append("status = CASE WHEN status = 'pendiente' THEN 'disponible' ELSE status END")

    if data.notes is not None:
        sets.append("notes = ?")
        params.append(data.notes)

    if data.is_required is not None:
        sets.append("is_required = ?")
        params.append(1 if data.is_required else 0)

    params.append(element_id)
    query = f"UPDATE quality.ppap_elements SET {', '.join(sets)} WHERE id = ?"
    db.execute_query(query, params)
    return {"ok": True}


@router.post("/ppap/{ppap_id}/submit")
@catch_api_errors
async def submit_ppap(ppap_id: str, user: dict = Depends(get_current_user)):
    """Change PPAP status to 'enviado' (submitted to customer)."""
    rls_sql, rls_params = rls_company_filter(user, "")
    # Check completeness
    comp = db.execute_query(
        f"SELECT complete_pct, manual_needed FROM quality.v_ppap_completeness WHERE ppap_id = ? AND {rls_sql}",
        [ppap_id] + rls_params,
    )
    if not comp:
        raise HTTPException(404, "PPAP not found")

    db.execute_query(
        f"""UPDATE quality.ppap_submissions
           SET status = 'enviado', submission_date = GETUTCDATE(), modified_at = SYSUTCDATETIME()
           WHERE id = ? AND status IN ('borrador','compilando','revision_interna') AND {rls_sql}""",
        [ppap_id] + rls_params,
    )
    return {
        "ok": True,
        "status": "enviado",
        "complete_pct": comp[0].get("complete_pct", 0),
    }


@router.put("/ppap/{ppap_id}/customer-response")
@catch_api_errors
async def record_customer_response(
    ppap_id: str,
    data: CustomerResponse,
    user: dict = Depends(get_current_user),
):
    """Record customer response to PPAP submission."""
    valid = ("pendiente", "aprobado", "aprobado_condicional", "rechazado")
    if data.customer_response not in valid:
        raise HTTPException(400, f"customer_response must be one of {valid}")

    new_status = "aprobado" if data.customer_response == "aprobado" else (
        "rechazado" if data.customer_response == "rechazado" else "enviado"
    )

    rls_sql, rls_params = rls_company_filter(user, "")
    db.execute_query(
        f"""UPDATE quality.ppap_submissions
           SET customer_response = ?, customer_response_date = GETUTCDATE(),
               customer_response_notes = ?, status = ?,
               customer_decision = ?, customer_decision_date = CAST(GETUTCDATE() AS DATE),
               customer_comments = ?,
               modified_at = SYSUTCDATETIME()
           WHERE id = ? AND {rls_sql}""",
        [
            data.customer_response,
            data.customer_response_notes,
            new_status,
            data.customer_response,
            data.customer_response_notes,
            ppap_id,
        ] + rls_params,
    )
    return {"ok": True, "customer_response": data.customer_response}


@router.get("/ppap/{ppap_id}/export")
@catch_api_errors
async def export_ppap(ppap_id: str, user: dict = Depends(get_current_user)):
    """Generate JSON dossier for PPAP (for future PDF generation)."""
    rls_sql, rls_params = rls_company_filter(user, "")
    ppap = db.execute_query(
        f"""SELECT id, ppap_code, submission_level, submission_date, product_id, product_name,
               part_number, revision, customer_id, customer_name,
               e01_design_records, e02_eng_change_docs, e03_customer_approval, e04_dfmea,
               e05_process_flow, e06_pfmea, e07_control_plan, e08_msa_studies,
               e09_dimensional_results, e10_material_test_results, e11_initial_process_studies,
               e12_qualified_lab_docs, e13_appearance_approval, e14_sample_parts,
               e15_master_sample, e16_checking_aids, e17_customer_specific_reqs, e18_psw,
               psw_number, psw_weight, psw_material, status, customer_decision,
               customer_decision_date, customer_comments, responsible_id, approved_by,
               is_active, created_at, modified_at, die_id, ppap_level,
               customer_response, customer_response_date, customer_response_notes, company_id
        FROM quality.ppap_submissions WHERE id = ? AND {rls_sql}""", [ppap_id] + rls_params
    )
    if not ppap:
        raise HTTPException(404, "PPAP not found")

    elements = db.execute_query(
        """SELECT element_number, element_name, source_type, status,
                  source_file_path, notes, is_required,
                  reviewed_by, reviewed_at
           FROM quality.ppap_elements
           WHERE ppap_id = ? ORDER BY element_number""",
        [ppap_id],
    ) or []

    completeness = db.execute_query(
        "SELECT * FROM quality.v_ppap_completeness WHERE ppap_id = ?",
        [ppap_id],
    )

    return {
        "dossier": {
            "ppap": ppap[0],
            "elements": elements,
            "completeness": completeness[0] if completeness else None,
            "exported_at": datetime.now(timezone.utc).isoformat(),
        }
    }
