"""Rutas API para Quality Reactive — SPC Dashboard, NC Auto, 8D Workflow, AQL.
PaverBD — Migration 105.

Endpoints:
  /quality-reactive/nc/                      GET  — List NCs
  /quality-reactive/nc/{id}                  GET  — NC detail
  /quality-reactive/nc/                      POST — Create NC
  /quality-reactive/nc/{id}                  PUT  — Update NC
  /quality-reactive/nc/{id}/containment      POST — Record containment
  /quality-reactive/nc/{id}/escalate-8d      POST — Escalate to 8D
  /quality-reactive/nc/{id}/close            POST — Close NC
  /quality-reactive/8d/                      GET  — List 8D reports
  /quality-reactive/8d/{id}                  GET  — 8D detail
  /quality-reactive/8d/{id}/discipline/{d}   PUT  — Update discipline
  /quality-reactive/8d/{id}/approve          POST — Approve 8D
  /quality-reactive/aql/                     GET  — List AQL inspections
  /quality-reactive/aql/                     POST — Create AQL inspection
  /quality-reactive/aql/{id}                 PUT  — Update AQL results
  /quality-reactive/aql/{id}/approve         POST — Approve lot
  /quality-reactive/spc/dashboard            GET  — SPC overview
  /quality-reactive/spc/chart/{chart_id}     GET  — X-bar R chart data
  /quality-reactive/spc/capability/{chart_id} GET — Capability indices
  /quality-reactive/dashboard                GET  — Quality KPIs
"""
import logging
import math
from datetime import datetime, timezone
from typing import Optional, List
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query

from app.api.error_handler_fixed import catch_api_errors
from app.database import db
from app.api.error_handler import handle_api_error
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.schemas.quality import (
    NcCreate, NcUpdate, ContainmentAction,
    AqlCreate, AqlUpdate, DisciplineUpdate,
)

logger = logging.getLogger(__name__)

router = APIRouter()

# ── AQL ISO 2859 Tables ─────────────────────────────────────────────────

# Letter code by lot size range (General Inspection Level II)
_AQL_LETTER_RANGES = [
    (2, 8, 'A'), (9, 15, 'B'), (16, 25, 'C'), (26, 50, 'D'),
    (51, 90, 'E'), (91, 150, 'F'), (151, 280, 'G'), (281, 500, 'H'),
    (501, 1200, 'J'), (1201, 3200, 'K'), (3201, 10000, 'L'),
    (10001, 35000, 'M'), (35001, 150000, 'N'), (150001, 500000, 'P'),
    (500001, 99999999, 'Q'),
]

_SAMPLE_SIZES = {
    'A': 2, 'B': 3, 'C': 5, 'D': 8, 'E': 13, 'F': 20, 'G': 32,
    'H': 50, 'J': 80, 'K': 125, 'L': 200, 'M': 315, 'N': 500, 'P': 800, 'Q': 1250,
}

# Ac/Re table: letter -> { aql_value -> (Ac, Re) }
_AC_RE_TABLE: dict[str, dict[float, tuple[int, int]]] = {
    'A': {0.65: (0, 1), 1.0: (0, 1), 2.5: (0, 1), 4.0: (0, 1)},
    'B': {0.65: (0, 1), 1.0: (0, 1), 2.5: (0, 1), 4.0: (0, 1)},
    'C': {0.65: (0, 1), 1.0: (0, 1), 2.5: (0, 1), 4.0: (1, 2)},
    'D': {0.65: (0, 1), 1.0: (0, 1), 2.5: (1, 2), 4.0: (1, 2)},
    'E': {0.65: (0, 1), 1.0: (1, 2), 2.5: (1, 2), 4.0: (2, 3)},
    'F': {0.65: (0, 1), 1.0: (1, 2), 2.5: (2, 3), 4.0: (3, 4)},
    'G': {0.65: (1, 2), 1.0: (2, 3), 2.5: (3, 4), 4.0: (5, 6)},
    'H': {0.65: (1, 2), 1.0: (3, 4), 2.5: (5, 6), 4.0: (7, 8)},
    'J': {0.65: (2, 3), 1.0: (5, 6), 2.5: (7, 8), 4.0: (10, 11)},
    'K': {0.65: (3, 4), 1.0: (7, 8), 2.5: (10, 11), 4.0: (14, 15)},
    'L': {0.65: (5, 6), 1.0: (10, 11), 2.5: (14, 15), 4.0: (21, 22)},
    'M': {0.65: (7, 8), 1.0: (14, 15), 2.5: (21, 22), 4.0: (21, 22)},
    'N': {0.65: (10, 11), 1.0: (21, 22), 2.5: (21, 22), 4.0: (21, 22)},
    'P': {0.65: (14, 15), 1.0: (21, 22), 2.5: (21, 22), 4.0: (21, 22)},
    'Q': {0.65: (21, 22), 1.0: (21, 22), 2.5: (21, 22), 4.0: (21, 22)},
}


@catch_api_errors
def _get_aql_letter(lot_size: int) -> str:
    """Get sample letter code from lot size (Level II)."""
    for lo, hi, letter in _AQL_LETTER_RANGES:
        if lo <= lot_size <= hi:
            return letter
    return 'Q'


@catch_api_errors
def _get_aql_sample(lot_size: int, aql_value: float) -> tuple[int, int, int]:
    """Returns (sample_size, Ac, Re) for given lot size and AQL."""
    letter = _get_aql_letter(lot_size)
    sample_size = _SAMPLE_SIZES.get(letter, 2)
    # Find closest AQL value
    available_aqls = sorted(_AC_RE_TABLE.get(letter, {}).keys())
    if not available_aqls:
        return sample_size, 0, 1
    closest = min(available_aqls, key=lambda x: abs(x - aql_value))
    ac, re = _AC_RE_TABLE[letter][closest]
    return sample_size, ac, re


# ── Non-Conformities ────────────────────────────────────────────────────

@router.get("/quality-reactive/nc/")
@handle_api_error
@catch_api_errors
def list_nc(
    status: Optional[str] = None,
    severity: Optional[str] = None,
    product_id: Optional[str] = None,
    customer_id: Optional[str] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    page: int = 1,
    page_size: int = 50,
    user: dict = Depends(get_current_user),
):
    """List non-conformities with filters."""
    rls_sql, rls_params = rls_company_filter(user, "")
    conditions = [f"{rls_sql}", "is_active = 1"]
    params: list = list(rls_params)
    if status:
        conditions.append("status = ?")
        params.append(status)
    if severity:
        conditions.append("severity = ?")
        params.append(severity)
    if product_id:
        conditions.append("product_id = ?")
        params.append(product_id)
    if customer_id:
        conditions.append("customer_id = ?")
        params.append(customer_id)
    if date_from:
        conditions.append("created_at >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("created_at <= ?")
        params.append(date_to + " 23:59:59")

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    _rows = db.execute_query(
        f"SELECT COUNT(*) AS total FROM quality.non_conformities WHERE {where}", params
    )
    count_row = _rows[0] if _rows else None
    total = count_row["total"] if count_row else 0

    rows = db.execute_query(
        f"""SELECT id, company_id, nc_code, source_type, title, description,
                   defect_type, severity, die_id, product_id, machine_id,
                   operator_id, customer_id, source_of_id, source_wo_id,
                   source_measurement_id, stroke_number,
                   quantity_affected, quantity_quarantined, quantity_scrapped, quantity_reworked,
                   cost_scrap_eur, cost_rework_eur, cost_sorting_eur, cost_total_eur,
                   containment_action, containment_by, containment_at,
                   eight_d_id, status, closed_at, is_active, created_at
            FROM quality.non_conformities
            WHERE {where}
            ORDER BY created_at DESC
            OFFSET ? ROWS FETCH NEXT ? ROWS ONLY""",
        params + [offset, page_size],
    )
    return {"items": rows, "total": total, "page": page, "page_size": page_size}


@router.get("/quality-reactive/nc/{nc_id}")
@handle_api_error
@catch_api_errors
def get_nc(nc_id: str, user: dict = Depends(get_current_user)):
    """Get NC detail with full context."""
    rls_sql, rls_params = rls_company_filter(user, "")
    _rows = db.execute_query(
        f"""SELECT id, company_id, nc_code, source_type, title, description,
                  defect_type, severity, die_id, product_id, machine_id,
                  operator_id, customer_id, source_of_id, source_wo_id,
                  source_measurement_id, stroke_number,
                  quantity_affected, quantity_quarantined, quantity_scrapped, quantity_reworked,
                  cost_scrap_eur, cost_rework_eur, cost_sorting_eur, cost_total_eur,
                  containment_action, containment_by, containment_at,
                  eight_d_id, status, closed_at, is_active, created_at
           FROM quality.non_conformities WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        [nc_id] + rls_params,
    )
    row = _rows[0] if _rows else None
    if not row:
        raise HTTPException(404, "NC not found")

    # Get linked 8D if exists
    eight_d = None
    if row.get("eight_d_id"):
        _rows_8d = db.execute_query(
            """SELECT id, company_id, report_code, nc_id, title, customer_id, product_id, die_id,
                      d1_team, d2_problem_description, d3_containment_actions,
                      d4_root_cause, d5_corrective_actions, d6_verification,
                      d7_preventive_actions, d8_closure,
                      current_discipline, status, deadline_containment, deadline_8d,
                      approved_at, approved_by, is_active, created_at
               FROM quality.eight_d_workflow WHERE id = ?""", [row["eight_d_id"]]
        )
        eight_d = _rows_8d[0] if _rows_8d else None

    return {**row, "eight_d": eight_d}


@router.post("/quality-reactive/nc/")
@handle_api_error
@catch_api_errors
def create_nc(body: NcCreate, user: dict = Depends(require_permission(2))):
    """Create NC manually."""
    _rows = db.execute_query("SELECT NEXT VALUE FOR quality.seq_nc_reactive_code AS val")
    seq = _rows[0] if _rows else None
    nc_code = f"NC-R-{seq['val']:05d}"

    db.execute_non_query(
        """INSERT INTO quality.non_conformities
           (company_id, nc_code, source_type, title, description,
            defect_type, severity, die_id, product_id, machine_id,
            operator_id, customer_id, source_of_id, source_wo_id,
            source_measurement_id, stroke_number, quantity_affected, status)
           VALUES (?,?,?,?,?, ?,?,?,?,?, ?,?,?,?,?, ?,?,?)""",
        [
            current_user["company_id"], nc_code, body.source_type, body.title, body.description,
            body.defect_type, body.severity, body.die_id, body.product_id, body.machine_id,
            body.operator_id, body.customer_id, body.source_of_id, body.source_wo_id,
            body.source_measurement_id, body.stroke_number, body.quantity_affected, "abierta",
        ],
    )
    _rows = db.execute_query(
        """SELECT id, company_id, nc_code, source_type, title, description,
                  defect_type, severity, die_id, product_id, machine_id,
                  operator_id, customer_id, source_of_id, source_wo_id,
                  source_measurement_id, stroke_number,
                  quantity_affected, quantity_quarantined, quantity_scrapped, quantity_reworked,
                  cost_scrap_eur, cost_rework_eur, cost_sorting_eur, cost_total_eur,
                  containment_action, containment_by, containment_at,
                  eight_d_id, status, closed_at, is_active, created_at
           FROM quality.non_conformities WHERE nc_code = ?""", [nc_code]
    )
    return _rows[0] if _rows else None


@router.put("/quality-reactive/nc/{nc_id}")
@handle_api_error
@catch_api_errors
def update_nc(nc_id: str, body: NcUpdate, user: dict = Depends(require_permission(2))):
    """Update NC fields."""
    rls_sql, rls_params = rls_company_filter(user, "")
    updates = body.dict(exclude_none=True)
    if not updates:
        raise HTTPException(400, "No fields to update")

    sets = ", ".join(f"{k} = ?" for k in updates)
    vals = list(updates.values()) + [nc_id] + rls_params
    db.execute_non_query(
        f"UPDATE quality.non_conformities SET {sets} WHERE id = ? AND is_active = 1 AND {rls_sql}",
        vals,
    )
    _rows = db.execute_query(
        """SELECT id, company_id, nc_code, source_type, title, description,
                  defect_type, severity, die_id, product_id, machine_id,
                  operator_id, customer_id, status, quantity_affected,
                  quantity_quarantined, quantity_scrapped, quantity_reworked,
                  cost_scrap_eur, cost_rework_eur, cost_sorting_eur, cost_total_eur,
                  containment_action, containment_by, containment_at,
                  eight_d_id, closed_at, is_active, created_at
           FROM quality.non_conformities WHERE id = ?""", [nc_id]
    )
    return _rows[0] if _rows else None


@router.post("/quality-reactive/nc/{nc_id}/containment")
@handle_api_error
@catch_api_errors
def record_containment(nc_id: str, body: ContainmentAction, user: dict = Depends(require_permission(2))):
    """Record containment action on NC."""
    rls_sql, rls_params = rls_company_filter(user, "")
    db.execute_non_query(
        f"""UPDATE quality.non_conformities
           SET containment_action = ?, containment_by = ?,
               containment_at = SYSUTCDATETIME(), status = 'contencion'
           WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        [body.containment_action, body.containment_by, nc_id] + rls_params,
    )
    _rows = db.execute_query(
        """SELECT id, company_id, nc_code, source_type, title, description,
                  defect_type, severity, status,
                  containment_action, containment_by, containment_at,
                  eight_d_id, is_active, created_at
           FROM quality.non_conformities WHERE id = ?""", [nc_id]
    )
    return _rows[0] if _rows else None


@router.post("/quality-reactive/nc/{nc_id}/escalate-8d")
@handle_api_error
@catch_api_errors
def escalate_to_8d(nc_id: str, user: dict = Depends(require_permission(3))):
    """Escalate NC to a full 8D workflow."""
    rls_sql, rls_params = rls_company_filter(user, "")
    _rows = db.execute_query(
        f"""SELECT id, company_id, nc_code, title, description, severity,
                  customer_id, product_id, die_id, eight_d_id, status, is_active, created_at
           FROM quality.non_conformities WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        [nc_id] + rls_params,
    )
    nc = _rows[0] if _rows else None
    if not nc:
        raise HTTPException(404, "NC not found")
    if nc.get("eight_d_id"):
        raise HTTPException(400, "NC already has an 8D report")

    _rows = db.execute_query("SELECT NEXT VALUE FOR quality.seq_8d_workflow_code AS val")
    seq = _rows[0] if _rows else None
    report_code = f"8D-{seq['val']:05d}"

    db.execute_non_query(
        """INSERT INTO quality.eight_d_workflow
           (company_id, report_code, nc_id, title, customer_id, product_id, die_id,
            d2_problem_description, current_discipline, status,
            deadline_containment, deadline_8d)
           VALUES (?,?,?,?,?,?,?, ?,1,'abierto',
                   DATEADD(HOUR, 24, SYSUTCDATETIME()),
                   DATEADD(DAY, 10, SYSUTCDATETIME()))""",
        [
            nc.get("company_id", 1), report_code, nc_id, nc["title"],
            nc.get("customer_id"), nc.get("product_id"), nc.get("die_id"),
            nc.get("description"),
        ],
    )

    _rows = db.execute_query(
        """SELECT id, company_id, report_code, nc_id, title, customer_id, product_id, die_id,
                  current_discipline, status, deadline_containment, deadline_8d,
                  is_active, created_at
           FROM quality.eight_d_workflow WHERE report_code = ?""", [report_code]
    )
    eight_d = _rows[0] if _rows else None
    if eight_d:
        db.execute_non_query(
            "UPDATE quality.non_conformities SET eight_d_id = ? WHERE id = ?",
            [eight_d["id"], nc_id],
        )

    return eight_d


@router.post("/quality-reactive/nc/{nc_id}/close")
@handle_api_error
@catch_api_errors
def close_nc(nc_id: str, user: dict = Depends(require_permission(3))):
    """Close an NC."""
    rls_sql, rls_params = rls_company_filter(user, "")
    db.execute_non_query(
        f"""UPDATE quality.non_conformities
           SET status = 'cerrada', closed_at = SYSUTCDATETIME()
           WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        [nc_id] + rls_params,
    )
    _rows = db.execute_query(
        """SELECT id, nc_code, title, severity, status, closed_at, is_active, created_at
           FROM quality.non_conformities WHERE id = ?""", [nc_id]
    )
    return _rows[0] if _rows else None


# ── 8D Workflow ──────────────────────────────────────────────────────────

@router.get("/quality-reactive/8d/")
@handle_api_error
@catch_api_errors
def list_8d(
    status: Optional[str] = None,
    page: int = 1,
    page_size: int = 50,
    user: dict = Depends(get_current_user),
):
    """List 8D reports."""
    rls_sql, rls_params = rls_company_filter(user, "")
    conditions = [f"{rls_sql}", "is_active = 1"]
    params: list = list(rls_params)
    if status:
        conditions.append("status = ?")
        params.append(status)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    rows = db.execute_query(
        f"""SELECT id, company_id, report_code, nc_id, title, customer_id, product_id, die_id,
                   d1_team, d2_problem_description, d3_containment_actions,
                   d4_root_cause, d5_corrective_actions, d6_verification,
                   d7_preventive_actions, d8_closure,
                   current_discipline, status, deadline_containment, deadline_8d,
                   approved_at, approved_by, is_active, created_at
            FROM quality.eight_d_workflow
            WHERE {where}
            ORDER BY created_at DESC
            OFFSET ? ROWS FETCH NEXT ? ROWS ONLY""",
        params + [offset, page_size],
    )
    _rows_count = db.execute_query(
        f"SELECT COUNT(*) AS total FROM quality.eight_d_workflow WHERE {where}",
        params,
    )
    count_row = _rows_count[0] if _rows_count else None
    return {"items": rows, "total": count_row["total"] if count_row else 0}


@router.get("/quality-reactive/8d/{report_id}")
@handle_api_error
@catch_api_errors
def get_8d(report_id: str, user: dict = Depends(get_current_user)):
    """Get 8D detail."""
    rls_sql, rls_params = rls_company_filter(user, "")
    _rows = db.execute_query(
        f"""SELECT id, company_id, report_code, nc_id, title, customer_id, product_id, die_id,
                  d1_team, d2_problem_description, d3_containment_actions,
                  d4_root_cause, d5_corrective_actions, d6_verification,
                  d7_preventive_actions, d8_closure,
                  current_discipline, status, deadline_containment, deadline_8d,
                  approved_at, approved_by, is_active, created_at
           FROM quality.eight_d_workflow WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        [report_id] + rls_params,
    )
    row = _rows[0] if _rows else None
    if not row:
        raise HTTPException(404, "8D report not found")

    # Get linked NC
    _rows_nc = db.execute_query(
        """SELECT id, company_id, nc_code, title, description, severity, status,
                  die_id, product_id, machine_id, customer_id, is_active, created_at
           FROM quality.non_conformities WHERE id = ?""", [row["nc_id"]]
    )
    nc = _rows_nc[0] if _rows_nc else None
    return {**row, "nc": nc}


@router.put("/quality-reactive/8d/{report_id}/discipline/{d_num}")
@handle_api_error
@catch_api_errors
def update_discipline(report_id: str, d_num: int, body: DisciplineUpdate, user: dict = Depends(require_permission(2))):
    """Update a specific discipline (D1-D8)."""
    if d_num < 1 or d_num > 8:
        raise HTTPException(400, "Discipline must be between 1 and 8")

    col_map = {
        1: "d1_team", 2: "d2_problem_description", 3: "d3_containment_actions",
        4: "d4_root_cause", 5: "d5_corrective_actions", 6: "d6_verification",
        7: "d7_preventive_actions", 8: "d8_closure",
    }
    col = col_map[d_num]

    # Update the discipline and advance current_discipline
    new_step = min(d_num + 1, 8)
    new_status = "cerrado" if d_num == 8 else "en_curso"

    rls_sql, rls_params = rls_company_filter(user, "")
    db.execute_non_query(
        f"""UPDATE quality.eight_d_workflow
            SET {col} = ?,
                current_discipline = CASE WHEN current_discipline < ? THEN ? ELSE current_discipline END,
                status = ?
            WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        [body.content, new_step, new_step, new_status, report_id] + rls_params,
    )
    _rows = db.execute_query(
        """SELECT id, company_id, report_code, nc_id, title,
                  d1_team, d2_problem_description, d3_containment_actions,
                  d4_root_cause, d5_corrective_actions, d6_verification,
                  d7_preventive_actions, d8_closure,
                  current_discipline, status, is_active, created_at
           FROM quality.eight_d_workflow WHERE id = ?""", [report_id]
    )
    return _rows[0] if _rows else None


@router.post("/quality-reactive/8d/{report_id}/approve")
@handle_api_error
@catch_api_errors
def approve_8d(report_id: str, approved_by: Optional[str] = None, user: dict = Depends(require_permission(3))):
    """Approve and close 8D report."""
    rls_sql, rls_params = rls_company_filter(user, "")
    db.execute_non_query(
        f"""UPDATE quality.eight_d_workflow
           SET status = 'cerrado', approved_at = SYSUTCDATETIME(), approved_by = ?
           WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        [approved_by, report_id] + rls_params,
    )
    # Also close the linked NC
    _rows = db.execute_query(
        "SELECT nc_id FROM quality.eight_d_workflow WHERE id = ?", [report_id]
    )
    report = _rows[0] if _rows else None
    if report and report.get("nc_id"):
        db.execute_non_query(
            """UPDATE quality.non_conformities
               SET status = 'cerrada', closed_at = SYSUTCDATETIME()
               WHERE id = ? AND is_active = 1""",
            [report["nc_id"]],
        )
    return {"status": "approved"}


# ── AQL Inspections ──────────────────────────────────────────────────────

@router.get("/quality-reactive/aql/")
@handle_api_error
@catch_api_errors
def list_aql(
    status: Optional[str] = None,
    page: int = 1,
    page_size: int = 50,
    user: dict = Depends(get_current_user),
):
    """List AQL inspections."""
    rls_sql, rls_params = rls_company_filter(user, "")
    conditions = [f"{rls_sql}", "is_active = 1"]
    params: list = list(rls_params)
    if status:
        conditions.append("status = ?")
        params.append(status)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    rows = db.execute_query(
        f"""SELECT id, company_id, inspection_code, of_id, lot_size,
                   inspection_level, aql_value, sample_size,
                   accept_number, reject_number, defects_found,
                   result, status, inspection_data, inspected_by, inspected_at,
                   approved_by, approved_at, is_active, created_at
            FROM quality.aql_inspections
            WHERE {where}
            ORDER BY created_at DESC
            OFFSET ? ROWS FETCH NEXT ? ROWS ONLY""",
        params + [offset, page_size],
    )
    _rows_count = db.execute_query(
        f"SELECT COUNT(*) AS total FROM quality.aql_inspections WHERE {where}",
        params,
    )
    count_row = _rows_count[0] if _rows_count else None
    return {"items": rows, "total": count_row["total"] if count_row else 0}


@router.post("/quality-reactive/aql/")
@handle_api_error
@catch_api_errors
def create_aql(body: AqlCreate, user: dict = Depends(require_permission(2))):
    """Create AQL inspection with auto-calculated sample from ISO 2859."""
    sample_size, ac, re = _get_aql_sample(body.lot_size, body.aql_value)

    _rows = db.execute_query("SELECT NEXT VALUE FOR quality.seq_aql_code AS val")
    seq = _rows[0] if _rows else None
    inspection_code = f"AQL-{seq['val']:05d}"

    db.execute_non_query(
        """INSERT INTO quality.aql_inspections
           (company_id, inspection_code, of_id, lot_size, inspection_level,
            aql_value, sample_size, accept_number, reject_number, status)
           VALUES (?,?,?,?,?, ?,?,?,?,?)""",
        [
            current_user["company_id"], inspection_code, body.of_id, body.lot_size,
            body.inspection_level, body.aql_value, sample_size, ac, re, "pendiente",
        ],
    )
    _rows = db.execute_query(
        """SELECT id, company_id, inspection_code, of_id, lot_size,
                  inspection_level, aql_value, sample_size,
                  accept_number, reject_number, defects_found,
                  result, status, inspected_by, inspected_at,
                  approved_by, approved_at, is_active, created_at
           FROM quality.aql_inspections WHERE inspection_code = ?""",
        [inspection_code],
    )
    return _rows[0] if _rows else None


@router.put("/quality-reactive/aql/{aql_id}")
@handle_api_error
@catch_api_errors
def update_aql(aql_id: str, body: AqlUpdate, user: dict = Depends(require_permission(2))):
    """Update AQL inspection with results."""
    rls_sql, rls_params = rls_company_filter(user, "")
    updates = body.dict(exclude_none=True)
    if not updates:
        raise HTTPException(400, "No fields to update")

    # If inspected_by is provided, also set inspected_at
    if "inspected_by" in updates:
        updates["inspected_at"] = datetime.now(timezone.utc).isoformat()

    sets = ", ".join(f"{k} = ?" for k in updates)
    vals = list(updates.values()) + [aql_id] + rls_params
    db.execute_non_query(
        f"UPDATE quality.aql_inspections SET {sets} WHERE id = ? AND is_active = 1 AND {rls_sql}",
        vals,
    )

    # Auto-determine result if defects_found is provided
    if "defects_found" in updates:
        _rows_insp = db.execute_query(
            "SELECT accept_number, reject_number, defects_found FROM quality.aql_inspections WHERE id = ?",
            [aql_id],
        )
        insp = _rows_insp[0] if _rows_insp else None
        if insp:
            if insp["defects_found"] <= insp["accept_number"]:
                db.execute_non_query(
                    "UPDATE quality.aql_inspections SET result = 'aceptado', status = 'aceptado' WHERE id = ?",
                    [aql_id],
                )
            elif insp["defects_found"] >= insp["reject_number"]:
                db.execute_non_query(
                    "UPDATE quality.aql_inspections SET result = 'rechazado', status = 'rechazado' WHERE id = ?",
                    [aql_id],
                )

    _rows = db.execute_query(
        """SELECT id, company_id, inspection_code, of_id, lot_size,
                  inspection_level, aql_value, sample_size,
                  accept_number, reject_number, defects_found,
                  result, status, inspected_by, inspected_at,
                  approved_by, approved_at, is_active, created_at
           FROM quality.aql_inspections WHERE id = ?""", [aql_id]
    )
    return _rows[0] if _rows else None


@router.post("/quality-reactive/aql/{aql_id}/approve")
@handle_api_error
@catch_api_errors
def approve_aql(aql_id: str, approved_by: Optional[str] = None, user: dict = Depends(require_permission(3))):
    """Approve AQL lot and auto-create lot certificate document chain."""
    rls_sql, rls_params = rls_company_filter(user, "")
    db.execute_non_query(
        f"""UPDATE quality.aql_inspections
           SET approved_by = ?, approved_at = SYSUTCDATETIME(), status = 'aceptado'
           WHERE id = ? AND is_active = 1 AND {rls_sql}""",
        [approved_by, aql_id] + rls_params,
    )

    # ── Integration: Auto-create certificado_lote document chain (Migration 110) ──
    try:
        _rows_insp = db.execute_query(
            """SELECT id, inspection_code, of_id, lot_size, aql_value,
                      sample_size, accept_number, reject_number, defects_found,
                      result, status, is_active
               FROM quality.aql_inspections WHERE id = ? AND is_active = 1""",
            [aql_id],
        )
        insp = _rows_insp[0] if _rows_insp else None
        if insp and insp.get("of_id"):
            cert_code = f"CERT-LOT-{insp.get('inspection_code', aql_id[:8])}"
            db.execute_non_query(
                """INSERT INTO quality.document_chain (
                    document_code, document_type, title, description,
                    of_id, status, created_by
                )
                VALUES (?, 'certificado_lote', ?, ?,
                    ?, 'aprobado', ?)""",
                [
                    cert_code,
                    f"Certificado de lote - AQL {insp.get('inspection_code', '')} aprobado",
                    f"Lote aprobado por AQL. Tamano lote: {insp.get('lot_size', 0)}, "
                    f"Defectos: {insp.get('defects_found', 0)}/{insp.get('accept_number', 0)} (Ac), "
                    f"AQL: {insp.get('aql_value', '')}",
                    insp["of_id"],
                    approved_by,
                ],
            )
            logger.info("Lot certificate created for AQL %s, OF %s", aql_id, insp["of_id"])
    except (KeyError, TypeError, ValueError, IndexError):
        logger.warning("AQL lot certificate: invalid inspection data structure for AQL %s", aql_id)
    except Exception as e:
        logger.exception("AQL lot certificate: unexpected error creating certificate for AQL %s", aql_id)

    return {"status": "approved"}


# ── SPC ──────────────────────────────────────────────────────────────────

@router.get("/quality-reactive/spc/western-electric")
@handle_api_error
@catch_api_errors
def spc_western_electric(user: dict = Depends(get_current_user)):
    """8 reglas Western Electric (IATF §9.1.1, MSA 4ª ed.).

    Concilio Calidad 2026-05-29 NM1-3: backend BD ya tiene la view
    quality.v_spc_western_electric_violations con columnas rule1-rule8
    pero no estaba expuesta. Este endpoint agrega y devuelve para UI.
    """
    rules = [
        ("rule1_beyond_3sigma", "Regla 1: 1 punto fuera ±3σ"),
        ("rule2_9_same_side", "Regla 2: 9 puntos consecutivos al mismo lado de la media"),
        ("rule5_2of3_beyond_2sigma", "Regla 5: 2 de 3 puntos fuera ±2σ (mismo lado)"),
        ("rule6_4of5_beyond_1sigma", "Regla 6: 4 de 5 puntos fuera ±1σ (mismo lado)"),
        ("rule7_15_within_1sigma", "Regla 7: 15 puntos consecutivos dentro ±1σ (hugging)"),
        ("rule8_8_beyond_1sigma", "Regla 8: 8 puntos consecutivos fuera ±1σ"),
    ]
    rows = db.execute_query(
        """SELECT
              SUM(CAST(rule1_beyond_3sigma AS INT))   AS rule1_beyond_3sigma,
              SUM(CAST(rule2_9_same_side AS INT))     AS rule2_9_same_side,
              SUM(CAST(rule5_2of3_beyond_2sigma AS INT)) AS rule5_2of3_beyond_2sigma,
              SUM(CAST(rule6_4of5_beyond_1sigma AS INT)) AS rule6_4of5_beyond_1sigma,
              SUM(CAST(rule7_15_within_1sigma AS INT))   AS rule7_15_within_1sigma,
              SUM(CAST(rule8_8_beyond_1sigma AS INT))    AS rule8_8_beyond_1sigma,
              SUM(total_violations) AS total_violations,
              COUNT(*) AS readings
           FROM quality.v_spc_western_electric_violations
           WHERE created_at >= DATEADD(DAY, -30, SYSUTCDATETIME())"""
    )
    agg = rows[0] if rows else {}
    return {
        "window_days": 30,
        "total_violations": int(agg.get("total_violations") or 0),
        "readings_evaluated": int(agg.get("readings") or 0),
        "rules": [
            {"code": col, "description": desc, "count": int(agg.get(col) or 0)}
            for col, desc in rules
        ],
    }


@router.get("/quality-reactive/spc/dashboard")
@handle_api_error
@catch_api_errors
def spc_dashboard(user: dict = Depends(get_current_user)):
    """Overall SPC status: items near limits, trends, OOC counts."""
    rls_sql, rls_params = rls_company_filter(user, "sc.")
    charts = db.execute_query(
        f"""SELECT sc.chart_id, sc.chart_code, sc.characteristic_name,
                  sc.ucl, sc.lcl, sc.center_line, sc.usl, sc.lsl,
                  sc.machine_id, sc.die_id, sc.product_id,
                  cap.cp, cap.cpk, cap.pp, cap.ppk, cap.ppm_total,
                  cap.capability_status,
                  (SELECT COUNT(*) FROM quality.spc_readings sr
                   WHERE sr.chart_id = sc.chart_id AND sr.is_out_of_control = 1
                   AND sr.measured_at >= DATEADD(DAY, -7, SYSUTCDATETIME())) AS ooc_7d,
                  (SELECT TOP 1 sr2.subgroup_mean FROM quality.spc_readings sr2
                   WHERE sr2.chart_id = sc.chart_id ORDER BY sr2.measured_at DESC) AS last_mean
           FROM quality.spc_charts sc
           LEFT JOIN (
             SELECT chart_id, cp, cpk, pp, ppk, ppm_total, capability_status,
                    ROW_NUMBER() OVER (PARTITION BY chart_id ORDER BY calculated_at DESC) AS rn
             FROM quality.spc_capability
           ) cap ON cap.chart_id = sc.chart_id AND cap.rn = 1
           WHERE sc.is_active = 1 AND {rls_sql}
           ORDER BY sc.chart_code""",
        rls_params,
    )

    total_charts = len(charts)
    ooc_charts = sum(1 for c in charts if (c.get("ooc_7d") or 0) > 0)
    low_cpk = sum(1 for c in charts if (c.get("cpk") or 999) < 1.33)

    return {
        "charts": charts,
        "summary": {
            "total_charts": total_charts,
            "ooc_charts_7d": ooc_charts,
            "low_cpk_count": low_cpk,
        },
    }


@router.get("/quality-reactive/spc/chart/{chart_id}")
@handle_api_error
@catch_api_errors
def spc_chart_data(chart_id: str, user: dict = Depends(get_current_user)):
    """X-bar R chart data — last 25 subgroups."""
    rls_sql, rls_params = rls_company_filter(user, "")
    _rows = db.execute_query(
        f"""SELECT chart_id, chart_code, chart_type, characteristic_name,
                  control_plan_id, machine_id, die_id, product_id,
                  nominal_value, ucl, lcl, center_line,
                  usl, lsl, sample_size, is_active, created_at
           FROM quality.spc_charts WHERE chart_id = ? AND is_active = 1 AND {rls_sql}""",
        [chart_id] + rls_params,
    )
    chart = _rows[0] if _rows else None
    if not chart:
        raise HTTPException(404, "SPC chart not found")

    readings = db.execute_query(
        """SELECT * FROM quality.v_spc_control_chart
           WHERE chart_id = ?
           ORDER BY measured_at ASC""",
        [chart_id],
    )

    return {"chart": chart, "readings": readings}


@router.get("/quality-reactive/spc/capability/{chart_id}")
@handle_api_error
@catch_api_errors
def spc_capability(chart_id: str, user: dict = Depends(get_current_user)):
    """Get latest capability indices for a chart."""
    rls_sql, rls_params = rls_company_filter(user, "c.")
    _rows = db.execute_query(
        f"""SELECT TOP 1 sc.id, sc.chart_id, sc.cp, sc.cpk, sc.pp, sc.ppk, sc.ppm_total,
                  sc.capability_status, sc.sample_count, sc.calculated_at
           FROM quality.spc_capability sc
           JOIN quality.spc_charts c ON c.chart_id = sc.chart_id
           WHERE sc.chart_id = ? AND {rls_sql}
           ORDER BY sc.calculated_at DESC""",
        [chart_id] + rls_params,
    )
    cap = _rows[0] if _rows else None
    if not cap:
        raise HTTPException(404, "No capability data for this chart")
    return cap


# ── Dashboard KPIs ───────────────────────────────────────────────────────

@router.get("/quality-reactive/dashboard")
@handle_api_error
@catch_api_errors
def quality_dashboard(user: dict = Depends(get_current_user)):
    """Quality KPIs: NC count, cost, PPM, SPC alerts, 8D status."""
    rls_sql, rls_params = rls_company_filter(user, "")
    rls_where = f"AND {rls_sql}" if rls_sql != "1=1" else ""

    # NC stats
    _rows_nc = db.execute_query(
        f"""SELECT
             COUNT(*) AS total_nc,
             SUM(CASE WHEN status <> 'cerrada' THEN 1 ELSE 0 END) AS nc_open,
             SUM(CASE WHEN severity = 'critica' AND status <> 'cerrada' THEN 1 ELSE 0 END) AS nc_critical,
             SUM(cost_total_eur) AS total_cost_eur,
             SUM(CASE WHEN created_at >= DATEADD(MONTH, -1, SYSUTCDATETIME())
                  THEN cost_total_eur ELSE 0 END) AS cost_month_eur,
             SUM(ISNULL(quantity_scrapped, 0)) AS total_scrapped,
             SUM(ISNULL(quantity_affected, 0)) AS total_affected
           FROM quality.non_conformities WHERE is_active = 1 {rls_where}""",
        rls_params,
    )
    nc_stats = _rows_nc[0] if _rows_nc else None

    # 8D stats
    _rows_8d = db.execute_query(
        f"""SELECT
             COUNT(*) AS total_8d,
             SUM(CASE WHEN status <> 'cerrado' THEN 1 ELSE 0 END) AS open_8d,
             SUM(CASE WHEN deadline_8d < SYSUTCDATETIME() AND status <> 'cerrado' THEN 1 ELSE 0 END) AS overdue_8d
           FROM quality.eight_d_workflow WHERE is_active = 1 {rls_where}""",
        rls_params,
    )
    eight_d_stats = _rows_8d[0] if _rows_8d else None

    # AQL stats
    _rows_aql = db.execute_query(
        f"""SELECT
             COUNT(*) AS total_inspections,
             SUM(CASE WHEN status = 'pendiente' THEN 1 ELSE 0 END) AS pending,
             SUM(CASE WHEN result = 'rechazado' THEN 1 ELSE 0 END) AS rejected
           FROM quality.aql_inspections WHERE is_active = 1 {rls_where}""",
        rls_params,
    )
    aql_stats = _rows_aql[0] if _rows_aql else None

    # SPC alerts (OOC last 7 days)
    rls_spc_sql, rls_spc_params = rls_company_filter(user, "sc.")
    _rows_spc = db.execute_query(
        f"""SELECT COUNT(DISTINCT sr.chart_id) AS charts_ooc
           FROM quality.spc_readings sr
           JOIN quality.spc_charts sc ON sc.chart_id = sr.chart_id
           WHERE sr.is_out_of_control = 1
             AND sr.measured_at >= DATEADD(DAY, -7, SYSUTCDATETIME())
             AND {rls_spc_sql}""",
        rls_spc_params,
    )
    spc_alerts = _rows_spc[0] if _rows_spc else None

    # Recent NCs
    recent_nc = db.execute_query(
        f"""SELECT TOP 10 id, nc_code, title, severity, status, created_at, cost_total_eur
           FROM quality.non_conformities
           WHERE is_active = 1 {rls_where}
           ORDER BY created_at DESC""",
        rls_params,
    )

    # Cost by month (last 6 months)
    cost_trend = db.execute_query(
        f"""SELECT year_num, month_num, SUM(total_cost_eur) AS cost_eur, SUM(nc_count) AS nc_count
           FROM quality.v_quality_cost_summary
           WHERE 1=1 {rls_where}
           GROUP BY year_num, month_num
           ORDER BY year_num DESC, month_num DESC
           OFFSET 0 ROWS FETCH NEXT 6 ROWS ONLY""",
        rls_params,
    )

    # Calculate PPM
    ppm = 0.0
    if nc_stats and nc_stats.get("total_affected") and nc_stats["total_affected"] > 0:
        ppm = (nc_stats.get("total_scrapped", 0) / nc_stats["total_affected"]) * 1_000_000

    return {
        "nc": nc_stats,
        "eight_d": eight_d_stats,
        "aql": aql_stats,
        "spc_alerts": spc_alerts,
        "ppm": round(ppm, 1),
        "recent_nc": recent_nc,
        "cost_trend": cost_trend,
    }
