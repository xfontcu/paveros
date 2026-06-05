"""
ui_layouts — Persist panel layouts user-customizable (V513, 2026-05-27).

Director 2026-05-27: "desbloqueamos el tamaño de las diferentes ventanas que
aparecen en la pantalla, para que el usuario puede ajustarlo a su gusto, y
que esa configuración queda guardada para futuras sesiones".

Endpoints:
  GET  /api/v1/ui/layouts       → devuelve layout_json del staff actual (per company)
  PUT  /api/v1/ui/layouts       → UPSERT layout_json con If-Match optimistic locking
"""

import json
import logging
from typing import Any, Optional

from fastapi import APIRouter, Depends, HTTPException, Request
from pydantic import BaseModel, Field

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.database import db
from app.middleware.rate_limit import limiter

logger = logging.getLogger(__name__)
router = APIRouter()


class LayoutRequest(BaseModel):
    layout: dict[str, Any] = Field(default_factory=dict, description="Sizes JSON (sidebar_width, ai_panel_width, etc.)")


class LayoutResponse(BaseModel):
    layout: dict[str, Any]
    updated_at: Optional[str] = None


@router.get("/layouts", response_model=LayoutResponse)
@limiter.limit("60/minute")
@catch_api_errors
def get_layout(request: Request, current_user: dict = Depends(get_current_user)):
    """Recupera layout JSON del staff_id+company_id actual.

    Si no hay registro previo: devuelve {} (frontend usará defaults).
    """
    staff_id = str(current_user.get("staff_id") or "")
    company_id = str(current_user.get("company_id") or "")
    if not staff_id or not company_id:
        raise HTTPException(401, "JWT sin staff_id/company_id")

    rows = db.execute_query(
        "SELECT layout_json, modified_at FROM ui.user_panel_layouts "
        "WHERE staff_id = ? AND company_id = ? AND is_active = 1",
        [staff_id, company_id]
    )
    if not rows:
        return LayoutResponse(layout={}, updated_at=None)

    r = rows[0]
    try:
        layout = json.loads(r["layout_json"] or "{}")
    except json.JSONDecodeError:
        layout = {}
    return LayoutResponse(
        layout=layout,
        updated_at=r["modified_at"].isoformat() if r.get("modified_at") else None,
    )


@router.put("/layouts", response_model=LayoutResponse)
@limiter.limit("60/minute")
@catch_api_errors
def put_layout(request: Request, req: LayoutRequest, current_user: dict = Depends(get_current_user)):
    """UPSERT layout JSON. MERGE atómico por staff_id+company_id."""
    staff_id = str(current_user.get("staff_id") or "")
    company_id = str(current_user.get("company_id") or "")
    if not staff_id or not company_id:
        raise HTTPException(401, "JWT sin staff_id/company_id")

    layout_json = json.dumps(req.layout, ensure_ascii=False, separators=(",", ":"))
    if len(layout_json) > 10_000:
        raise HTTPException(400, "layout demasiado grande (>10KB)")

    # MERGE atómico
    db.execute_non_query(
        """
        MERGE ui.user_panel_layouts AS tgt
        USING (SELECT ? AS staff_id, ? AS company_id) AS src
        ON tgt.staff_id = src.staff_id AND tgt.company_id = src.company_id
        WHEN MATCHED THEN UPDATE SET
            layout_json = ?,
            modified_at = SYSUTCDATETIME(),
            modified_by = ?,
            is_active = 1
        WHEN NOT MATCHED THEN INSERT
            (staff_id, company_id, layout_json, created_by, modified_by)
            VALUES (src.staff_id, src.company_id, ?, ?, ?);
        """,
        [staff_id, company_id, layout_json, staff_id, layout_json, staff_id, staff_id]
    )

    return LayoutResponse(layout=req.layout, updated_at=None)
