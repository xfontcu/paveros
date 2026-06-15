"""spare_parts/recall.py — FASE 4 / IATF 16949 §8.5.2: recall demostrable.

Lee las vistas V784 (sin parches, solo lectura):
  - GET /spare-parts/recall/material-lots                       -> lotes de material (origen del recall)
  - GET /spare-parts/recall/universe/{material_lot_id}          -> universo afectado (forward+backward)
  - GET /spare-parts/recall/genealogy/{component_instance_id}   -> genealogia hacia atras de una pieza
  - GET /spare-parts/recall/subcontract-history/{spare_id}      -> mismo componente subcontratado en el tiempo
RLS por company_id (las vistas exponen company_id; el Soberano ve todo).
"""
import logging
from fastapi import APIRouter, Depends, HTTPException

from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors
from app.database import Database, get_db

logger = logging.getLogger(__name__)
router = APIRouter()


@router.get("/recall/material-lots")
@catch_api_errors
def recall_material_lots(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista los lotes de material desde los que se puede iniciar un recall."""
    rls_sql, rls_params = rls_company_filter(current_user, "rml.")
    rows = db.execute_query(
        f"""SELECT rml.id, rml.lot_code, rml.material_grade, rml.hardness_hrc,
                   rml.supplier_id, rml.supplier_lot_ref, rml.certificate_sha256, rml.received_date
            FROM engineering.raw_material_lots rml
            WHERE {rls_sql}
            ORDER BY rml.received_date DESC""",
        tuple(rls_params),
    )
    return {"material_lots": rows, "count": len(rows)}


@router.get("/recall/universe/{material_lot_id}")
@catch_api_errors
def recall_universe(
    material_lot_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Universo de recall de un lote: componentes en troquel, recambios consumidos (con OT) y envios a cliente."""
    rls_sql, rls_params = rls_company_filter(current_user, "r.")
    rows = db.execute_query(
        f"""SELECT r.afectado_tipo, r.afectado_id, r.referencia, r.troquel,
                   r.work_order_id, r.customer_id, r.fecha, r.lot_code, r.supplier_lot_ref
            FROM maintenance.v_recall_universe r
            WHERE r.material_lot_id = ? AND {rls_sql}
            ORDER BY r.afectado_tipo, r.fecha""",
        tuple([material_lot_id] + list(rls_params)),
    )
    resumen = {}
    for row in rows:
        t = row.get("afectado_tipo")
        resumen[t] = resumen.get(t, 0) + 1
    return {"material_lot_id": material_lot_id, "resumen": resumen, "afectados": rows, "count": len(rows)}


@router.get("/recall/genealogy/{component_instance_id}")
@catch_api_errors
def recall_genealogy(
    component_instance_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Genealogia hacia atras de una pieza: serial -> lote material -> proveedor -> certificado -> troquel."""
    rls_sql, rls_params = rls_company_filter(current_user, "g.")
    rows = db.execute_query(
        f"""SELECT g.component_instance_id, g.serial_number, g.barcode_id, g.component_desc,
                   g.die_number, g.installed_at, g.instance_status,
                   g.material_lot_code, g.material_grade, g.hardness_hrc,
                   g.supplier_id, g.supplier_lot_ref, g.certificate_sha256, g.certificate_number
            FROM maintenance.v_component_genealogy g
            WHERE g.component_instance_id = ? AND {rls_sql}""",
        tuple([component_instance_id] + list(rls_params)),
    )
    if not rows:
        raise HTTPException(status_code=404, detail="Instancia de componente no encontrada")
    return rows[0]


@router.get("/recall/subcontract-history/{spare_id}")
@catch_api_errors
def recall_subcontract_history(
    spare_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Historial de subcontratacion/afilado de un recambio (mismo componente, varias veces en su vida util)."""
    rls_sql, rls_params = rls_company_filter(current_user, "h.")
    rows = db.execute_query(
        f"""SELECT h.spare_id, h.spare_code, h.die_number, h.movement_type, h.moved_at,
                   h.work_order_id, h.material_lot_id, h.cost_eur, h.reason
            FROM maintenance.v_spare_subcontract_history h
            WHERE h.spare_id = ? AND {rls_sql}
            ORDER BY h.moved_at""",
        tuple([spare_id] + list(rls_params)),
    )
    return {"spare_id": spare_id, "history": rows, "count": len(rows)}
