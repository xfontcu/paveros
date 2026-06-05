"""Tonnage Gate — Concilio Jefe Taller Prensas (Experto 17).

Gap G-A1 del Concilio Forense Mitocondrial 46 Expertos cerrado por V587.
Motor existente en BD: strip_study_results (cutting+drawing+stripper forces) ×
press_lines.tonnage_tons. View engineering.v_tonnage_gate consolida con verdict.
"""
from fastapi import APIRouter, Depends, Query
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()


@router.get("/tonnage-gate")
@catch_api_errors
def list_tonnage_gate(
    verdict: str = Query(None, pattern=r"^(GREEN|YELLOW|RED|CRITICAL_OVERLOAD|PENDING_STRIP_STUDY|NO_PRESS_ASSIGNED)$"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar estado Tonnage Gate todos los dies de la empresa.

    Umbrales firmados Experto 17 Jefe Taller Prensas:
      GREEN     margin >= 30%  produccion continua segura
      YELLOW    10-30%         vigilancia + autorizacion Director
      RED       <10%           parada inminente
      CRITICAL  <0%            sobrecarga — rotura prensa + troquel
    """
    rls_sql, rls_params = rls_company_filter(current_user, "")
    where = [rls_sql]
    params = list(rls_params)
    if verdict:
        where.append("verdict = ?")
        params.append(verdict)
    sql = f"""
        SELECT die_id, die_number, press_line_id, press_code, press_name,
               press_capacity_tn, required_tonnage_tn, cutting_perimeter_mm,
               total_force_kn, recommended_press_tn, margin_pct, verdict,
               strip_study_date
        FROM engineering.v_tonnage_gate
        WHERE {' AND '.join(where)}
        ORDER BY
            CASE verdict
                WHEN 'CRITICAL_OVERLOAD' THEN 0
                WHEN 'RED' THEN 1
                WHEN 'YELLOW' THEN 2
                WHEN 'PENDING_STRIP_STUDY' THEN 3
                WHEN 'NO_PRESS_ASSIGNED' THEN 4
                ELSE 5
            END,
            margin_pct ASC
    """
    rows = db.execute_query(sql, params)
    summary = {
        "GREEN": 0, "YELLOW": 0, "RED": 0, "CRITICAL_OVERLOAD": 0,
        "PENDING_STRIP_STUDY": 0, "NO_PRESS_ASSIGNED": 0,
    }
    for r in rows:
        v = r.get("verdict")
        if v in summary:
            summary[v] += 1
    return {"items": rows, "total": len(rows), "summary": summary}


@router.get("/tonnage-gate/{die_id}")
@catch_api_errors
def get_tonnage_gate_die(
    die_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Estado Tonnage Gate de un die específico (función SQL calc.fn_tonnage_gate_status)."""
    rows = db.execute_query(
        "SELECT * FROM calc.fn_tonnage_gate_status(?)",
        [die_id]
    )
    if not rows:
        from fastapi import HTTPException
        raise HTTPException(404, "Die no encontrado o inactivo")
    return rows[0]
