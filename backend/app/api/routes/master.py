"""
master.py — Endpoints tablas maestras globales PaverOS.

Cubre:
  GET /master/csr-requirements          — Lista CSR Requirements (V637)
  GET /engineering/interchangeability-groups — Grupos intercambiabilidad
"""
import logging
from fastapi import APIRouter, Depends

from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db

logger = logging.getLogger(__name__)
router = APIRouter()


# ── CSR Requirements ──────────────────────────────────────────────────────────

@router.get("/master/csr-requirements")
@catch_api_errors
def list_csr_requirements(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista requisitos específicos de cliente (CSR) activos."""
    rows = db.execute_query("""
        SELECT id, requirement_code, customer_name, title, severity, norm_reference,
               effective_from, effective_until, last_review_date, is_active
        FROM master.csr_requirements
        WHERE is_active = 1
        ORDER BY severity, customer_name
    """)
    return {"items": rows, "total": len(rows)}


# ── Interchangeability Groups ─────────────────────────────────────────────────

@router.get("/engineering/interchangeability-groups")
@catch_api_errors
def list_interchange_groups(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista grupos de intercambiabilidad de componentes activos."""
    rows = db.execute_query("""
        SELECT g.id, g.group_code, g.name_es, g.category, g.min_compatibility_score,
               g.requires_customer_approval, g.approved_at,
               (SELECT COUNT(*) FROM engineering.die_component_group_memberships m
                WHERE m.group_id = g.id AND m.is_active = 1) AS members_count
        FROM engineering.interchangeability_groups g
        WHERE g.is_active = 1
        ORDER BY g.group_code
    """)
    return {"items": rows, "total": len(rows)}
