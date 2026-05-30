"""Material/Coating recommendations endpoint — Director 2026-05-30.

Cuando se define un troquel, el material a estampar condiciona el material
y recubrimiento de los componentes. Este endpoint expone recomendaciones
expertas almacenadas en engineering.material_coating_compatibility (V600)
y enriquece con sugerencia IA cuando hay paverbd-experts disponible.

Endpoints:
  GET /engineering/material-recommendations
    Params: stamped_material_family (req) · operation (opt) · max_thickness_mm (opt)
    Response: lista combinaciones recomendadas ordenadas por priority_rank.

  GET /engineering/material-recommendations/for-die/{die_id}
    Lee stamping_material_id del die y devuelve recomendaciones de
    componentes compatibles. Útil en ComponentNew/Edit.
"""

from fastapi import APIRouter, Depends, Query, HTTPException
from typing import Optional

from app.database import Database, get_db
from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()


@router.get("/engineering/material-recommendations")
@catch_api_errors
def get_material_recommendations(
    stamped_material_family: str = Query(..., min_length=2, max_length=50),
    operation: Optional[str] = Query(
        None,
        pattern=r"^(CUT|FORM|DRAW|BEND|EMBOSS|BLANK|PIERCE|TRIM|COIN|HEM)$",
    ),
    max_thickness_mm: Optional[float] = Query(None, ge=0.01, le=50.0),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Recomendaciones steel_grade + coating para una familia de material estampado.

    Datos backed by engineering.material_coating_compatibility (V600),
    seed orientativa Director Xavier 2026-05-30.
    """
    where = ["is_active = 1", "stamped_material_family = ?"]
    params: list = [stamped_material_family.upper()]
    if operation:
        where.append("component_operation = ?")
        params.append(operation)
    if max_thickness_mm:
        where.append("(max_thickness_mm IS NULL OR max_thickness_mm >= ?)")
        params.append(max_thickness_mm)
    sql = (
        "SELECT id, stamped_material_family, component_operation, "
        "recommended_steel_grade, recommended_coating, priority_rank, "
        "rationale, max_thickness_mm, signed_by_expert, signed_at "
        "FROM engineering.material_coating_compatibility WHERE "
        + " AND ".join(where)
        + " ORDER BY component_operation, priority_rank"
    )
    rows = db.execute_query(sql, params)
    return {
        "items": rows,
        "total": len(rows),
        "family": stamped_material_family.upper(),
        "operation_filter": operation,
        "thickness_filter": max_thickness_mm,
    }


@router.get("/engineering/material-recommendations/for-die/{die_id}")
@catch_api_errors
def get_recommendations_for_die(
    die_id: str,
    operation: Optional[str] = Query(
        None,
        pattern=r"^(CUT|FORM|DRAW|BEND|EMBOSS|BLANK|PIERCE|TRIM|COIN|HEM)$",
    ),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Recomendaciones componentes para un die específico.

    Lee stamping_material_id del die → busca material_family en library →
    devuelve recomendaciones aplicables. Útil para Wizard ComponentNew.
    """
    die_rows = db.execute_query(
        """SELECT d.id, d.die_number, d.stamping_material_id,
                  m.code AS material_code, m.name AS material_name,
                  m.material_family, m.typical_thickness_max_mm
           FROM engineering.dies d
           LEFT JOIN engineering.stamping_material_library m
                  ON m.id = d.stamping_material_id
           WHERE d.id = ?""",
        [die_id],
    )
    if not die_rows:
        raise HTTPException(404, "Die no encontrado")
    die = die_rows[0]

    if not die.get("stamping_material_id") or not die.get("material_family"):
        return {
            "die_id": die_id,
            "die_number": die.get("die_number"),
            "stamping_material_id": None,
            "material_family": None,
            "items": [],
            "message": "Die sin material estampado declarado. Editar troquel para activar recomendaciones.",
        }

    family = die["material_family"]
    where = ["is_active = 1", "stamped_material_family = ?"]
    params: list = [family]
    if operation:
        where.append("component_operation = ?")
        params.append(operation)

    rows = db.execute_query(
        "SELECT stamped_material_family, component_operation, "
        "recommended_steel_grade, recommended_coating, priority_rank, "
        "rationale, max_thickness_mm "
        "FROM engineering.material_coating_compatibility WHERE "
        + " AND ".join(where)
        + " ORDER BY component_operation, priority_rank",
        params,
    )
    return {
        "die_id": die_id,
        "die_number": die.get("die_number"),
        "stamping_material_id": die["stamping_material_id"],
        "material_code": die.get("material_code"),
        "material_name": die.get("material_name"),
        "material_family": family,
        "items": rows,
        "total": len(rows),
    }
