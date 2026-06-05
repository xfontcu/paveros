"""AI Zero-typing violations endpoints (Concilio acción 4 2026-05-27).

Expone ai.zero_typing_violations + v_zero_typing_summary al frontend para
que Director vea drift de texto libre vs catálogos maestros con 1 click.

Constitucional zero-typing: usuarios NUNCA escriben texto libre, solo seleccionan
de master tables. Worker detecta cuando una col tiene >5 valores distintos sin
master correspondiente y propone CREATE TABLE master.X.
"""

from fastapi import APIRouter, Depends, HTTPException, Query
from typing import Optional

from app.api.dependencies import get_current_user, require_security_level
from app.database import db
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()


@router.get("/zero-typing/summary")
@catch_api_errors
async def zero_typing_summary(
    current_user: dict = Depends(require_security_level(3)),
):
    """Resumen violaciones zero-typing por schema + severidad."""
    rows = db.execute_query(
        """SELECT schema_name, severity, status,
                  violation_count, total_rows_affected, total_distinct_values
           FROM ai.v_zero_typing_summary
           ORDER BY
             CASE severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END,
             violation_count DESC"""
    )
    total = sum(int(r.get("violation_count", 0)) for r in (rows or []))
    return {
        "summary": rows or [],
        "total_violations": total,
    }


@router.get("/zero-typing/violations")
@catch_api_errors
async def zero_typing_violations(
    severity: Optional[str] = Query(None, description="critical/high/medium/low"),
    status: Optional[str] = Query("pending", description="pending/resolved/dismissed"),
    schema: Optional[str] = Query(None),
    limit: int = Query(20, ge=1, le=100),
    current_user: dict = Depends(require_security_level(3)),
):
    """Lista violaciones zero-typing detalladas."""
    base = """SELECT id, schema_name, table_name, column_name,
                     candidate_master_table, violation_reason,
                     sample_violations, distinct_values_count, rows_affected,
                     severity, detected_at, status
              FROM ai.zero_typing_violations
              WHERE 1=1"""
    params: list = []
    if severity:
        base += " AND severity = ?"
        params.append(severity)
    if status:
        base += " AND status = ?"
        params.append(status)
    if schema:
        base += " AND schema_name = ?"
        params.append(schema)
    base += """ ORDER BY
                CASE severity WHEN 'critical' THEN 1 WHEN 'high' THEN 2 WHEN 'medium' THEN 3 ELSE 4 END,
                rows_affected DESC
                OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY"""
    params.append(limit)
    rows = db.execute_query(base, tuple(params))
    return {"violations": rows or [], "count": len(rows or [])}


@router.post("/zero-typing/{violation_id}/dismiss")
@catch_api_errors
async def dismiss_violation(
    violation_id: str,
    current_user: dict = Depends(require_security_level(5)),
):
    """Director dismisses una violación (no aplicable / esperar refactor mayor)."""
    db.execute_non_query(
        "UPDATE ai.zero_typing_violations SET status='dismissed', detected_at=detected_at WHERE id=?",
        (violation_id,),
    )
    return {"status": "dismissed", "id": violation_id}
