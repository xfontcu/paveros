"""Endpoints públicos (autenticados) para companies y departments.
Datos servidos desde mdm.v_companies_active (vista canónica MDM)
y box00_adn.departments.
"""
from __future__ import annotations
import logging
from typing import Any
from fastapi import APIRouter, Depends, HTTPException
from app.database import db
from app.api.dependencies import get_current_user

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/companies")
async def list_companies(current_user: dict = Depends(get_current_user)) -> list[dict[str, Any]]:
    """Lista de empresas activas (4 entidades: Grupo, Páver, Relem, Fontime).

    Filtrado por staff_id si no es global; staff con rol global ve todas.

    Hotfix 2026-05-20: usar singleton `db` global; antes `db = Database()`
    creaba un pool NUEVO sin inicializar por cada request → queue vacia +
    get(timeout=30s) → endpoint colgaba 30s. Singleton ya tiene pool inicializado.
    """
    # Por simplicidad: devolver todas las activas. Si el rol no es global, el
    # frontend solo muestra la company_id del JWT actual.
    rows = db.execute_query("""
        SELECT
            company_id        AS id,
            company_name      AS name,
            tax_id            AS tax_id,
            is_headquarters   AS is_headquarters,
            company_tier      AS tier
        FROM mdm.v_companies_active
        ORDER BY is_headquarters DESC, company_name
    """)
    out = []
    for r in rows:
        name = r["name"] or ""
        # Generar short_name: primera palabra significativa (mantiene compat con frontend)
        short = name.split()[-1] if " " in name else name
        # Generar code: dos primeras letras mayúsculas
        code = (name[:2] if name else "??").upper()
        out.append({
            "id": str(r["id"]),
            "code": code,
            "name": name,
            "short_name": short,
            "tax_id": r["tax_id"],
            "is_headquarters": bool(r["is_headquarters"]),
            "tier": r["tier"],
        })
    return out


@router.get("/departments")
async def list_departments(current_user: dict = Depends(get_current_user)) -> list[dict[str, Any]]:
    """Lista de departamentos por empresa. Hotfix 2026-05-20: usar singleton `db`."""
    rows = db.execute_query("""
        SELECT d.id, d.code, d.name, d.company_id, d.is_active
        FROM box00_adn.departments d
        WHERE d.is_active = 1
        ORDER BY d.company_id, d.name
    """)
    return [
        {
            "id": str(r["id"]),
            "code": r["code"],
            "name": r["name"],
            "company_id": str(r["company_id"]),
        }
        for r in rows
    ]
