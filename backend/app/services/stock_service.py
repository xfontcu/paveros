"""Servicio de gestión de stock - PaverBD v27"""
import logging
from typing import List, Optional
from uuid import UUID
from app.database import Database

logger = logging.getLogger(__name__)


def check_low_stock(db: Database, company_id: Optional[int] = None) -> List[dict]:
    """Retorna componentes con stock por debajo del mínimo"""
    sql = """
        SELECT sl.id, sl.component_def_id, sl.location_id, sl.current_quantity,
               sl.reserved_quantity, sl.available_quantity,
               dc.position_code, ISNULL(dc.min_stock_level, 0) AS min_stock_level,
               dc.reorder_quantity,
               d.die_number, l.name AS location_name,
               CASE
                   WHEN sl.available_quantity <= 0 THEN 'critical'
                   WHEN dc.min_stock_level > 0
                        AND sl.available_quantity <= dc.min_stock_level * 0.5 THEN 'high'
                   WHEN sl.available_quantity <= ISNULL(dc.min_stock_level, 0) THEN 'medium'
                   ELSE 'low'
               END AS severity
        FROM maintenance.stock_levels sl
        JOIN engineering.die_components dc ON dc.id = sl.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        LEFT JOIN master.locations l ON l.id = sl.location_id
        WHERE dc.min_stock_level > 0
          AND sl.available_quantity < dc.min_stock_level
    """
    params = []
    if company_id:
        sql += " AND sl.company_id = ?"
        params.append(company_id)
    sql += " ORDER BY sl.available_quantity ASC"
    return db.execute_query(sql, params)


def register_movement(db: Database, movement: dict, performed_by: str) -> dict:
    """Registra un movimiento de stock y actualiza stock_levels.
    performed_by: staff_id como string UUID.
    """
    # Insertar movimiento
    sql_mov = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.stock_movements
            (company_id, component_def_id, component_instance_id, movement_type,
             quantity, from_location_id, to_location_id, reference_document,
             unit_cost_eur, performed_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        movement["company_id"], str(movement["component_def_id"]),
        str(movement["component_instance_id"]) if movement.get("component_instance_id") else None,
        movement["movement_type"] if isinstance(movement["movement_type"], str) else movement["movement_type"].value,
        movement["quantity"],
        str(movement["from_location_id"]) if movement.get("from_location_id") else None,
        str(movement["to_location_id"]) if movement.get("to_location_id") else None,
        movement.get("reference_document"),
        movement.get("unit_cost_eur"),
        performed_by,
    ]
    result = db.execute_query(sql_mov, params)

    # Actualizar stock_levels según tipo
    mt = movement["movement_type"]
    if hasattr(mt, "value"):
        mt = mt.value
    if mt in ("receipt", "return") and movement.get("to_location_id"):
        _update_stock_level(db, str(movement["component_def_id"]),
                           str(movement["to_location_id"]), movement["quantity"],
                           movement["company_id"])
    elif mt == "issue" and movement.get("from_location_id"):
        _update_stock_level(db, str(movement["component_def_id"]),
                           str(movement["from_location_id"]), -movement["quantity"],
                           movement["company_id"])
    elif mt == "transfer":
        if movement.get("from_location_id"):
            _update_stock_level(db, str(movement["component_def_id"]),
                               str(movement["from_location_id"]), -movement["quantity"],
                               movement["company_id"])
        if movement.get("to_location_id"):
            _update_stock_level(db, str(movement["component_def_id"]),
                               str(movement["to_location_id"]), movement["quantity"],
                               movement["company_id"])

    return {"id": result[0]["id"] if result else None}


def _update_stock_level(db: Database, component_def_id: str,
                        location_id: str, qty_delta: int, company_id: int):
    """Upsert en stock_levels con MERGE + HOLDLOCK to prevent duplicate inserts.

    Uses SERIALIZABLE-level locking via HOLDLOCK hint on the MERGE target
    to prevent race conditions where two concurrent transactions both see
    'NOT MATCHED' and attempt duplicate inserts.
    Also logs a warning if the resulting quantity goes negative.
    """
    sql = """
        MERGE maintenance.stock_levels WITH (HOLDLOCK) AS target
        USING (SELECT ? AS cdi, ? AS li) AS source (cdi, li)
        ON target.component_def_id = source.cdi AND target.location_id = source.li
        WHEN MATCHED THEN
            UPDATE SET current_quantity = current_quantity + ?,
                       last_movement_at = SYSDATETIME(),
                       modified_at = SYSDATETIME()
        WHEN NOT MATCHED THEN
            INSERT (company_id, component_def_id, location_id, current_quantity, last_movement_at)
            VALUES (?, ?, ?, ?, SYSDATETIME());
    """
    db.execute_non_query(sql, [
        component_def_id, location_id,
        qty_delta,
        company_id, component_def_id, location_id, max(qty_delta, 0),
    ])

    # Warn if quantity went negative (should not happen in normal flow)
    check = db.execute_query(
        "SELECT current_quantity FROM maintenance.stock_levels "
        "WHERE component_def_id = ? AND location_id = ?",
        [component_def_id, location_id]
    )
    if check and check[0]["current_quantity"] < 0:
        logger.warning(
            "Negative stock detected: component_def_id=%s, location_id=%s, "
            "current_quantity=%d",
            component_def_id, location_id, check[0]["current_quantity"]
        )
