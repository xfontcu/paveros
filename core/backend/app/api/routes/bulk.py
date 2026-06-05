"""Rutas API para Operaciones Masivas (Bulk) - PaverBD v27
Endpoints de procesamiento por lotes: rectificado, stock, OTs, descarte."""

import logging
from decimal import Decimal
from fastapi import APIRouter, HTTPException, Depends, Query
from typing import List, Optional
from app.database import Database, get_db
from app.api.error_handler_fixed import catch_api_errors
from app.api.dependencies import get_current_user, require_permission, require_security_level, rls_company_filter
from app.schemas.production import (
    GrindItem,
    BulkGrindRequest,
    GrindResultItem,
    GrindErrorItem,
    BulkGrindResponse,
    StockMovementItem,
    BulkStockMovementsRequest,
    StockMovementErrorItem,
    BulkStockMovementsResponse,
    BulkCloseWorkOrdersRequest,
    CloseWOErrorItem,
    BulkCloseWorkOrdersResponse,
    BulkDiscardInstancesRequest,
    DiscardErrorItem,
    BulkDiscardInstancesResponse,
)

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/bulk", tags=["bulk"])


# ── Endpoints ─────────────────────────────────────────────────────────────────


@router.post("/grind", response_model=BulkGrindResponse)
@catch_api_errors
def bulk_grind(
    data: BulkGrindRequest,
    atomic: bool = Query(False, description="Si True, envuelve toda la operacion en una transaccion unica (all-or-nothing)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Rectificado masivo de instancias de componente.

    Para cada instancia valida longitud minima segura y ciclos maximos de
    rectificado, actualiza current_length_mm y regrind_count, y registra
    el evento en component_lifecycle_log.

    Si atomic=True, todas las operaciones se ejecutan en una unica transaccion:
    si cualquier item falla, se revierte todo (all-or-nothing).
    """
    import json as _json
    results: List[dict] = []
    errors: List[dict] = []
    if not data.instances:
        return {"processed": 0, "errors": errors, "results": results}

    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    instance_ids = [item.instance_id for item in data.instances]
    placeholders = ",".join(["?"] * len(instance_ids))
    fetch_sql = f"""
        SELECT ci.id, ci.status, ci.current_length_mm, ci.regrind_count,
               dc.minimum_safe_length_mm, dc.max_regrind_cycles,
               dc.nominal_length_mm, dc.die_id, d.company_id
        FROM engineering.component_instances ci
        JOIN engineering.die_components dc ON dc.id = ci.component_def_id
        JOIN engineering.dies d ON d.id = dc.die_id
        WHERE ci.id IN ({placeholders}) AND ci.is_active = 1 AND {rls_sql}
    """
    rows = db.execute_query(fetch_sql, instance_ids + rls_params)
    by_id = {str(r["id"]): r for r in rows}

    to_apply: List[dict] = []
    for item in data.instances:
        iid = str(item.instance_id)
        i = by_id.get(iid)
        if not i:
            errors.append({"instance_id": item.instance_id, "error": "Instancia no encontrada o sin acceso"})
            continue
        if i["status"] not in ("in_stock", "in_maintenance"):
            errors.append({"instance_id": item.instance_id, "error": f"Estado '{i['status']}' no permite rectificado (requiere in_stock o in_maintenance)"})
            continue
        current_len = Decimal(str(i["current_length_mm"]))
        removal = Decimal(str(item.amount_mm))
        new_length = current_len - removal
        min_safe = Decimal(str(i["minimum_safe_length_mm"])) if i["minimum_safe_length_mm"] else Decimal("0")
        if new_length < min_safe:
            errors.append({"instance_id": item.instance_id, "error": f"Longitud resultante ({float(new_length):.2f} mm) inferior al minimo seguro ({float(min_safe):.2f} mm)"})
            continue
        current_cycles = i["regrind_count"] or 0
        max_cycles = i["max_regrind_cycles"] or 999
        if current_cycles + 1 > max_cycles:
            errors.append({"instance_id": item.instance_id, "error": f"Maximo de ciclos alcanzado ({max_cycles})"})
            continue
        nominal = Decimal(str(i["nominal_length_mm"])) if i["nominal_length_mm"] else None
        if nominal and min_safe > 0 and (nominal - min_safe) > 0:
            remaining_life_pct = float((new_length - min_safe) / (nominal - min_safe) * 100)
        else:
            remaining_life_pct = 100.0
        remaining_life_pct = max(remaining_life_pct, 0.0)
        notes = f"Rectificado masivo: -{item.amount_mm:.2f} mm -> {float(new_length):.2f} mm (ciclo {current_cycles + 1}/{max_cycles})"
        to_apply.append({
            "instance_id": iid,
            "die_id": str(i["die_id"]),
            "new_length": float(new_length),
            "remaining_life_pct": round(remaining_life_pct, 1),
            "notes": notes,
        })

    if atomic and errors:
        first = errors[0]
        raise HTTPException(
            status_code=400,
            detail=f"Operacion atomica abortada: {first['error']} (instancia {first['instance_id']})"
        )

    if not to_apply:
        return {"processed": 0, "errors": errors, "results": results}

    update_payload = [{"instance_id": a["instance_id"], "new_length": a["new_length"], "modified_by": str(current_user["staff_id"])} for a in to_apply]
    log_payload = [{"instance_id": a["instance_id"], "die_id": a["die_id"], "new_length": a["new_length"], "performed_by": str(current_user["staff_id"]), "notes": a["notes"]} for a in to_apply]

    def _bulk_apply(cur=None):
        update_sql = """
            UPDATE ci SET
                current_length_mm = src.new_length,
                regrind_count = ISNULL(ci.regrind_count, 0) + 1,
                modified_at = SYSDATETIME(),
                modified_by = CAST(src.modified_by AS UNIQUEIDENTIFIER)
            FROM engineering.component_instances ci
            INNER JOIN OPENJSON(?) WITH (
                instance_id NVARCHAR(50) '$.instance_id',
                new_length  DECIMAL(18,4) '$.new_length',
                modified_by NVARCHAR(50)  '$.modified_by'
            ) src ON ci.id = CAST(src.instance_id AS UNIQUEIDENTIFIER)
            WHERE ci.is_active = 1
        """
        insert_sql = """
            INSERT INTO maintenance.component_lifecycle_log
                (component_instance_id, event_type, die_id, length_at_event_mm, performed_by, event_notes)
            SELECT
                CAST(j.instance_id AS UNIQUEIDENTIFIER),
                'ground',
                CAST(j.die_id AS UNIQUEIDENTIFIER),
                j.new_length,
                CAST(j.performed_by AS UNIQUEIDENTIFIER),
                j.notes
            FROM OPENJSON(?) WITH (
                instance_id  NVARCHAR(50)  '$.instance_id',
                die_id       NVARCHAR(50)  '$.die_id',
                new_length   DECIMAL(18,4) '$.new_length',
                performed_by NVARCHAR(50)  '$.performed_by',
                notes        NVARCHAR(MAX) '$.notes'
            ) j
        """
        if cur:
            cur.execute(update_sql, [_json.dumps(update_payload)])
            cur.execute(insert_sql, [_json.dumps(log_payload)])
        else:
            db.execute_non_query(update_sql, [_json.dumps(update_payload)])
            db.execute_non_query(insert_sql, [_json.dumps(log_payload)])

    if atomic:
        with db.connection() as conn:
            cur = conn.cursor()
            try:
                _bulk_apply(cur=cur)
                conn.commit()
            except HTTPException:
                raise
            except Exception:
                conn.rollback()
                logger.exception("Bulk grind atomic: unexpected error")
                raise HTTPException(status_code=500, detail="Operacion atomica fallida, todos los cambios revertidos")
            finally:
                cur.close()
    else:
        try:
            _bulk_apply()
        except Exception:
            logger.exception("Bulk grind non-atomic: bulk apply error")
            return {"processed": 0, "errors": errors + [{"instance_id": None, "error": "Error interno bulk apply"}], "results": results}

    for a in to_apply:
        results.append({
            "instance_id": a["instance_id"],
            "new_length": a["new_length"],
            "remaining_life_pct": a["remaining_life_pct"],
        })
        logger.info(
            "Bulk grind: instancia %s rectificada -> %.2f mm por %s",
            a["instance_id"], a["new_length"], current_user["staff_id"],
        )

    return {"processed": len(results), "errors": errors, "results": results}


@router.post("/stock-movements", response_model=BulkStockMovementsResponse)
@catch_api_errors
def bulk_stock_movements(
    data: BulkStockMovementsRequest,
    atomic: bool = Query(False, description="Si True, envuelve toda la operacion en una transaccion unica (all-or-nothing)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("stock.write")),
):
    """Movimientos de stock masivos (receipt, issue, transfer).

    Para cada item hace MERGE en stock_levels e INSERT en stock_movements.

    Si atomic=True, todas las operaciones se ejecutan en una unica transaccion:
    si cualquier item falla, se revierte todo (all-or-nothing).
    """
    import json as _json

    errors: List[dict] = []
    company_id = current_user.get("company_id")

    if not data.movements:
        return {"processed": 0, "errors": errors}

    # Pre-fetch validation: 1 query for all component_def_ids
    all_ids = [str(m.component_def_id) for m in data.movements]
    placeholders = ",".join(["?"] * len(all_ids))
    rls_sql, rls_params = rls_company_filter(current_user, "d.")
    rows = db.execute_query(
        f"""SELECT dc.id, d.company_id
            FROM engineering.die_components dc
            JOIN engineering.dies d ON d.id = dc.die_id
            WHERE dc.id IN ({placeholders}) AND dc.is_active = 1
              AND {rls_sql}""",
        all_ids + rls_params,
    )
    valid_map = {str(r["id"]): r for r in rows}

    prepared_items: List[dict] = []
    for mov in data.movements:
        cid = str(mov.component_def_id)
        rec = valid_map.get(cid)
        if not rec:
            err = {"component_def_id": mov.component_def_id, "error": "Definicion de componente no encontrada o sin acceso"}
            if atomic:
                raise HTTPException(
                    status_code=400,
                    detail=f"Operacion atomica abortada: {err['error']} (componente {err['component_def_id']})"
                )
            errors.append(err)
            continue
        resolved = rec["company_id"] if rec.get("company_id") else company_id
        prepared_items.append({
            "component_def_id": cid,
            "quantity": mov.quantity,
            "location_id": str(mov.location_id) if mov.location_id else None,
            "notes": mov.notes,
            "resolved_company_id": resolved,
        })

    if not prepared_items:
        return {"processed": 0, "errors": errors}

    # Build bulk payloads
    is_issue = data.movement_type == "issue"
    is_receipt_or_transfer = data.movement_type in ("receipt", "transfer")

    movements_payload = _json.dumps([
        {
            "company_id": str(p["resolved_company_id"]),
            "component_def_id": p["component_def_id"],
            "movement_type": data.movement_type,
            "quantity": p["quantity"],
            "from_location_id": p["location_id"] if is_issue else None,
            "to_location_id": p["location_id"] if is_receipt_or_transfer else None,
            "reference_document": p["notes"],
            "performed_by": str(current_user["staff_id"]),
        }
        for p in prepared_items
    ])

    levels_payload = _json.dumps([
        {
            "company_id": str(p["resolved_company_id"]),
            "component_def_id": p["component_def_id"],
            "location_id": p["location_id"],
            "quantity": p["quantity"],
        }
        for p in prepared_items
        if p["location_id"]
    ])

    insert_movements_sql = """
        INSERT INTO maintenance.stock_movements
            (company_id, component_def_id, movement_type,
             quantity, from_location_id, to_location_id,
             reference_document, performed_by)
        SELECT
            CAST(j.company_id       AS UNIQUEIDENTIFIER),
            CAST(j.component_def_id AS UNIQUEIDENTIFIER),
            j.movement_type,
            j.quantity,
            CAST(j.from_location_id AS UNIQUEIDENTIFIER),
            CAST(j.to_location_id   AS UNIQUEIDENTIFIER),
            j.reference_document,
            CAST(j.performed_by     AS UNIQUEIDENTIFIER)
        FROM OPENJSON(?) WITH (
            company_id        NVARCHAR(50)  '$.company_id',
            component_def_id  NVARCHAR(50)  '$.component_def_id',
            movement_type     NVARCHAR(30)  '$.movement_type',
            quantity          INT           '$.quantity',
            from_location_id  NVARCHAR(50)  '$.from_location_id',
            to_location_id    NVARCHAR(50)  '$.to_location_id',
            reference_document NVARCHAR(MAX) '$.reference_document',
            performed_by      NVARCHAR(50)  '$.performed_by'
        ) j
    """

    if data.movement_type in ("receipt", "transfer"):
        sign = "+1"
        init_qty = "j.quantity"
        merge_levels_sql = f"""
            MERGE maintenance.stock_levels AS tgt
            USING (
                SELECT
                    CAST(j.company_id       AS UNIQUEIDENTIFIER) AS company_id,
                    CAST(j.component_def_id AS UNIQUEIDENTIFIER) AS component_def_id,
                    CAST(j.location_id      AS UNIQUEIDENTIFIER) AS location_id,
                    j.quantity
                FROM OPENJSON(?) WITH (
                    company_id        NVARCHAR(50) '$.company_id',
                    component_def_id  NVARCHAR(50) '$.component_def_id',
                    location_id       NVARCHAR(50) '$.location_id',
                    quantity          INT          '$.quantity'
                ) j
            ) AS src ON tgt.component_def_id = src.component_def_id AND tgt.location_id = src.location_id
            WHEN MATCHED THEN
                UPDATE SET current_quantity = tgt.current_quantity + src.quantity,
                           last_movement_at = SYSDATETIME(),
                           modified_at = SYSDATETIME()
            WHEN NOT MATCHED THEN
                INSERT (company_id, component_def_id, location_id, current_quantity, last_movement_at)
                VALUES (src.company_id, src.component_def_id, src.location_id, src.quantity, SYSDATETIME());
        """
    elif data.movement_type == "issue":
        merge_levels_sql = """
            MERGE maintenance.stock_levels AS tgt
            USING (
                SELECT
                    CAST(j.company_id       AS UNIQUEIDENTIFIER) AS company_id,
                    CAST(j.component_def_id AS UNIQUEIDENTIFIER) AS component_def_id,
                    CAST(j.location_id      AS UNIQUEIDENTIFIER) AS location_id,
                    j.quantity
                FROM OPENJSON(?) WITH (
                    company_id        NVARCHAR(50) '$.company_id',
                    component_def_id  NVARCHAR(50) '$.component_def_id',
                    location_id       NVARCHAR(50) '$.location_id',
                    quantity          INT          '$.quantity'
                ) j
            ) AS src ON tgt.component_def_id = src.component_def_id AND tgt.location_id = src.location_id
            WHEN MATCHED THEN
                UPDATE SET current_quantity = tgt.current_quantity - src.quantity,
                           last_movement_at = SYSDATETIME(),
                           modified_at = SYSDATETIME()
            WHEN NOT MATCHED THEN
                INSERT (company_id, component_def_id, location_id, current_quantity, last_movement_at)
                VALUES (src.company_id, src.component_def_id, src.location_id, 0, SYSDATETIME());
        """
    else:
        merge_levels_sql = None

    def _bulk_apply(cur=None):
        if cur:
            cur.execute(insert_movements_sql, [movements_payload])
            if merge_levels_sql and levels_payload != "[]":
                cur.execute(merge_levels_sql, [levels_payload])
        else:
            db.execute_non_query(insert_movements_sql, [movements_payload])
            if merge_levels_sql and levels_payload != "[]":
                db.execute_non_query(merge_levels_sql, [levels_payload])

    if atomic:
        with db.connection() as conn:
            cur = conn.cursor()
            try:
                _bulk_apply(cur=cur)
                conn.commit()
            except HTTPException:
                raise
            except Exception:
                conn.rollback()
                logger.exception("Bulk stock atomic: unexpected error")
                raise HTTPException(
                    status_code=500,
                    detail="Operacion atomica fallida, todos los cambios revertidos"
                )
            finally:
                cur.close()
    else:
        try:
            _bulk_apply()
        except Exception:
            logger.exception("Bulk stock non-atomic: bulk apply error")
            return {"processed": 0, "errors": errors + [{"component_def_id": None, "error": "Error interno bulk apply"}]}

    processed = len(prepared_items)
    logger.info(
        "Bulk stock: %s x%d items por %s",
        data.movement_type, processed, current_user["staff_id"],
    )
    return {"processed": processed, "errors": errors}


@router.post("/close-work-orders", response_model=BulkCloseWorkOrdersResponse)
@catch_api_errors
def bulk_close_work_orders(
    data: BulkCloseWorkOrdersRequest,
    atomic: bool = Query(False, description="Si True, envuelve toda la operacion en una transaccion unica (all-or-nothing)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.approve")),
):
    """Cierre masivo de ordenes de trabajo.

    Para cada OT valida que este en estado in_progress, calcula costes,
    actualiza a completed y marca last_maintenance_date en el troquel.

    Si atomic=True, todas las operaciones se ejecutan en una unica transaccion:
    si cualquier item falla, se revierte todo (all-or-nothing).
    """
    from app.config import settings

    completed_count = 0
    errors: List[dict] = []

    rls_sql, rls_params = rls_company_filter(current_user, "wo.")

    @catch_api_errors
    def _close_single_wo(wo_id, cur):
        """Close a single work order using the given cursor. Returns True on success or error dict."""
        # Obtener OT con RLS
        wo_rows = db.execute_query("""
            SELECT wo.id, wo.status, wo.die_id, wo.company_id, wo.total_labor_hours
            FROM maintenance.work_orders wo
            WHERE wo.id = ? AND wo.is_active = 1
              AND """ + rls_sql, [wo_id] + rls_params)

        if not wo_rows:
            return {"wo_id": wo_id, "error": "Orden no encontrada o sin acceso"}

        wo = wo_rows[0]

        if wo["status"] != "in_progress":
            return {
                "wo_id": wo_id,
                "error": f"Estado actual '{wo['status']}' no permite cierre (requiere in_progress)",
            }

        # Calcular coste de piezas
        cur.execute("""
            SELECT ISNULL(SUM(dc.unit_cost_eur * wc.quantity), 0)
            FROM maintenance.work_order_components wc
            JOIN engineering.die_components dc ON dc.id = wc.component_def_id
            WHERE wc.work_order_id = ?
        """, [wo_id])
        parts_cost_row = cur.fetchone()
        parts_cost = float(parts_cost_row[0]) if parts_cost_row and parts_cost_row[0] else 0.0

        # Determinar horas de trabajo
        labor_hours = data.labor_hours if data.labor_hours is not None else (wo["total_labor_hours"] or 0)
        labor_rate = settings.LABOR_RATE_EUR_HOUR
        total_cost = (labor_hours * labor_rate) + parts_cost

        # Completar OT
        cur.execute("""
            UPDATE maintenance.work_orders
            SET status = 'completed',
                completed_at = SYSDATETIME(),
                total_labor_hours = ?,
                total_parts_cost = ?,
                total_cost = ?,
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE id = ? AND is_active = 1
        """, [
            labor_hours, parts_cost, total_cost,
            current_user["staff_id"], wo_id,
        ])

        # Actualizar last_maintenance_date del troquel
        if wo["die_id"]:
            cur.execute("""
                UPDATE engineering.dies
                SET last_maintenance_date = CAST(SYSDATETIME() AS DATE),
                    modified_at = SYSDATETIME(), modified_by = ?
                WHERE id = ?
            """, [current_user["staff_id"], str(wo["die_id"])])

        logger.info(
            "Bulk close WO: %s completada (coste=%.2f) por %s",
            wo_id, total_cost, current_user["staff_id"],
        )
        return None  # success

    if atomic:
        with db.connection() as conn:
            cur = conn.cursor()
            try:
                for wo_id in data.work_order_ids:
                    error = _close_single_wo(wo_id, cur)
                    if error:
                        conn.rollback()
                        raise HTTPException(
                            status_code=400,
                            detail=f"Operacion atomica abortada: {error['error']} (OT {error['wo_id']})"
                        )
                    completed_count += 1
                conn.commit()
            except HTTPException:
                raise
            except (OSError, IOError, ValueError, KeyError, TypeError, IndexError) as e:
                conn.rollback()
                logger.debug("Bulk close WO atomic: database/connection error: %s", e)
                raise HTTPException(
                    status_code=500,
                    detail="Operacion atomica fallida, todos los cambios revertidos"
                )
            except Exception as e:
                conn.rollback()
                logger.exception("Bulk close WO atomic: unexpected error")
                raise HTTPException(
                    status_code=500,
                    detail="Operacion atomica fallida, todos los cambios revertidos"
                )
            finally:
                cur.close()
    else:
        for wo_id in data.work_order_ids:
            try:
                with db.connection() as conn:
                    cur = conn.cursor()
                    try:
                        error = _close_single_wo(wo_id, cur)
                        if error:
                            errors.append(error)
                        else:
                            completed_count += 1
                    finally:
                        cur.close()
            except (ValueError, KeyError, TypeError, IndexError) as e:
                logger.debug("Bulk close WO: item %s — data error: %s", wo_id, e)
                errors.append({"wo_id": wo_id, "error": "Error en datos"})
            except Exception as e:
                logger.exception("Bulk close WO: item %s — unexpected error", wo_id)
                errors.append({"wo_id": wo_id, "error": "Error interno del servidor"})

    return {"completed": completed_count, "errors": errors}


@router.post("/discard-instances", response_model=BulkDiscardInstancesResponse)
@catch_api_errors
def bulk_discard_instances(
    data: BulkDiscardInstancesRequest,
    atomic: bool = Query(False, description="Si True, envuelve toda la operacion en una transaccion unica (all-or-nothing)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("gmao.write")),
):
    """Descarte masivo de instancias de componente.

    Para cada instancia valida que no este instalada, cambia estado a
    discarded y registra en component_lifecycle_log.

    Si atomic=True, todas las operaciones se ejecutan en una unica transaccion:
    si cualquier item falla, se revierte todo (all-or-nothing).
    """
    discarded = 0
    errors: List[dict] = []

    rls_sql, rls_params = rls_company_filter(current_user, "d.")

    @catch_api_errors
    def _discard_single(instance_id, cur):
        """Discard a single instance using the given cursor. Returns None on success or error dict."""
        # Obtener instancia con RLS
        inst_rows = db.execute_query("""
            SELECT ci.id, ci.status, ci.current_die_id
            FROM engineering.component_instances ci
            JOIN engineering.die_components dc ON dc.id = ci.component_def_id
            JOIN engineering.dies d ON d.id = dc.die_id
            WHERE ci.id = ? AND ci.is_active = 1
              AND """ + rls_sql, [instance_id] + rls_params)

        if not inst_rows:
            return {"instance_id": instance_id, "error": "Instancia no encontrada o sin acceso"}

        inst = inst_rows[0]

        if inst["status"] == "installed":
            return {
                "instance_id": instance_id,
                "error": "No se puede descartar una instancia instalada. Retirela primero.",
            }

        if inst["status"] == "discarded":
            return {
                "instance_id": instance_id,
                "error": "La instancia ya esta descartada",
            }

        cur.execute("""
            UPDATE engineering.component_instances
            SET status = 'discarded',
                modified_at = SYSDATETIME(), modified_by = ?
            WHERE id = ? AND is_active = 1
        """, [current_user["staff_id"], instance_id])

        cur.execute("""
            INSERT INTO maintenance.component_lifecycle_log
                (component_instance_id, event_type, performed_by, event_notes)
            VALUES (?, 'discarded', ?, ?)
        """, [instance_id, current_user["staff_id"], data.reason])

        logger.info(
            "Bulk discard: instancia %s descartada por %s (motivo: %s)",
            instance_id, current_user["staff_id"], data.reason,
        )
        return None  # success

    if atomic:
        with db.connection() as conn:
            cur = conn.cursor()
            try:
                for instance_id in data.instance_ids:
                    error = _discard_single(instance_id, cur)
                    if error:
                        conn.rollback()
                        raise HTTPException(
                            status_code=400,
                            detail=f"Operacion atomica abortada: {error['error']} (instancia {error['instance_id']})"
                        )
                    discarded += 1
                conn.commit()
            except HTTPException:
                raise
            except (OSError, IOError, ValueError, KeyError, TypeError, IndexError) as e:
                conn.rollback()
                logger.debug("Bulk discard atomic: database/connection error: %s", e)
                raise HTTPException(
                    status_code=500,
                    detail="Operacion atomica fallida, todos los cambios revertidos"
                )
            except Exception as e:
                conn.rollback()
                logger.exception("Bulk discard atomic: unexpected error")
                raise HTTPException(
                    status_code=500,
                    detail="Operacion atomica fallida, todos los cambios revertidos"
                )
            finally:
                cur.close()
    else:
        for instance_id in data.instance_ids:
            try:
                with db.connection() as conn:
                    cur = conn.cursor()
                    try:
                        error = _discard_single(instance_id, cur)
                        if error:
                            errors.append(error)
                        else:
                            discarded += 1
                    finally:
                        cur.close()
            except (ValueError, KeyError, TypeError, IndexError) as e:
                logger.debug("Bulk discard: item %s — data error: %s", instance_id, e)
                errors.append({"instance_id": instance_id, "error": "Error en datos"})
            except Exception as e:
                logger.exception("Bulk discard: item %s — unexpected error", instance_id)
                errors.append({"instance_id": instance_id, "error": "Error interno del servidor"})

    return {"discarded": discarded, "errors": errors}
