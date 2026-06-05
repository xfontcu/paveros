"""Rutas API para Operaciones de Órdenes de Trabajo - PaverBD v27
Gestión de operaciones individuales dentro de una OT, incluyendo
asignación de personal, control de tiempos y cálculo de costes.
Incluye auto-carga de fases desde plantillas y vista previa."""
import json
import logging
from typing import Optional, List, Dict, Any
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# ── Estados válidos de operación ──────────────────────────────────────────
_VALID_OP_STATUSES = {"pendiente", "asignada", "en_progreso", "pausada", "completada", "cancelada"}

_VALID_OP_TRANSITIONS = {
    "pendiente":   {"asignada", "cancelada"},
    "asignada":    {"en_progreso", "cancelada"},
    "en_progreso": {"pausada", "completada", "cancelada"},
    "pausada":     {"en_progreso", "cancelada"},
    # completada y cancelada son terminales
}

# Campos permitidos en UPDATE de operación
_OP_UPDATE_FIELDS = {
    "operation_name", "operation_description", "estimated_minutes",
    "machine_id", "machine_alternatives", "assigned_operator_id",
    "is_subcontracted", "supplier_id", "subcontract_cost_eur",
    "subcontract_po_ref", "supplier_delivery_date", "supplier_actual_delivery",
    "notes", "sequence_order", "phase_type_id",
}

# ── Schemas ───────────────────────────────────────────────────────────────

class OperationCreate(BaseModel):
    """Datos para crear una operación dentro de una OT."""
    sequence_order: int = Field(1, ge=1, description="Orden de secuencia")
    phase_type_id: Optional[UUID] = None
    operation_name: str = Field(..., min_length=1, max_length=200)
    operation_description: Optional[str] = None
    estimated_minutes: Optional[float] = Field(None, ge=0)
    machine_id: Optional[UUID] = None
    machine_alternatives: Optional[str] = None
    assigned_operator_id: Optional[UUID] = None
    is_subcontracted: bool = False
    supplier_id: Optional[UUID] = None
    subcontract_cost_eur: Optional[float] = Field(None, ge=0)
    subcontract_po_ref: Optional[str] = None
    supplier_delivery_date: Optional[str] = None
    notes: Optional[str] = None

class OperationUpdate(BaseModel):
    """Datos para actualizar una operación."""
    sequence_order: Optional[int] = Field(None, ge=1)
    phase_type_id: Optional[UUID] = None
    operation_name: Optional[str] = Field(None, min_length=1, max_length=200)
    operation_description: Optional[str] = None
    estimated_minutes: Optional[float] = Field(None, ge=0)
    machine_id: Optional[UUID] = None
    machine_alternatives: Optional[str] = None
    assigned_operator_id: Optional[UUID] = None
    is_subcontracted: Optional[bool] = None
    supplier_id: Optional[UUID] = None
    subcontract_cost_eur: Optional[float] = Field(None, ge=0)
    subcontract_po_ref: Optional[str] = None
    supplier_delivery_date: Optional[str] = None
    supplier_actual_delivery: Optional[str] = None
    notes: Optional[str] = None

class StaffAssignment(BaseModel):
    """Asignación de un operario a una operación."""
    staff_id: UUID
    role: str = Field("operario", max_length=50, description="Rol del operario en la operación")
    notes: Optional[str] = None

class StaffAssignmentBulk(BaseModel):
    """Asignación múltiple de personal a una operación."""
    assignments: List[StaffAssignment]


# ── Phase (of_component_phases) Schemas ──────────────────────────────────

class PhaseCreate(BaseModel):
    """Crear nueva fase dentro de una OT."""
    phase_type_id: UUID = Field(..., description="ID del tipo de fase")
    sequence_order: int = Field(..., ge=1, description="Orden de secuencia")
    estimated_minutes: Optional[float] = Field(None, ge=0, description="Minutos estimados")
    notes: Optional[str] = None


class PhaseUpdate(BaseModel):
    """Actualizar campos editables de una fase."""
    estimated_minutes: Optional[float] = Field(None, ge=0)
    notes: Optional[str] = None
    operator_id: Optional[UUID] = None


class PhaseReorder(BaseModel):
    """Reordenar una fase dentro de la OT."""
    new_sequence: int = Field(..., ge=1, description="Nueva posición de secuencia")


# ── Helpers ───────────────────────────────────────────────────────────────

@catch_api_errors
def _get_wo_or_404(db: Database, wo_id: UUID) -> dict:
    """Obtiene OT activa o lanza 404."""
    result = db.execute_query(
        "SELECT id, status, company_id FROM maintenance.work_orders WHERE id = ? AND is_active = 1",
        [str(wo_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Orden de trabajo no encontrada")
    return result[0]

@catch_api_errors
def _get_operation_or_404(db: Database, wo_id: UUID, op_id: UUID) -> dict:
    """Obtiene operación activa de una OT o lanza 404."""
    result = db.execute_query(
        """SELECT id, work_order_id, status, actual_minutes,
                  chr_snapshot_eur_hour, machine_rate_snapshot
           FROM maintenance.work_order_operations
           WHERE id = ? AND work_order_id = ? AND is_active = 1""",
        [str(op_id), str(wo_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Operación no encontrada en esta OT")
    return result[0]

@catch_api_errors
def _validate_op_transition(current_status: str, target_status: str):
    """Valida que la transición de estado de operación es permitida."""
    allowed = _VALID_OP_TRANSITIONS.get(current_status, set())
    if target_status not in allowed:
        raise HTTPException(
            status_code=400,
            detail=f"Transición no permitida: {current_status} -> {target_status}. "
                   f"Válidas: {', '.join(sorted(allowed)) if allowed else 'ninguna (estado terminal)'}",
        )


@catch_api_errors
def _get_phase_or_404(db: Database, wo_id: UUID, phase_id: UUID) -> dict:
    """Obtiene fase activa de una OT o lanza 404."""
    result = db.execute_query(
        """SELECT ocp.id, ocp.of_component_id, ocp.phase_type_id, ocp.sequence_order,
                  ocp.status, ocp.estimated_minutes, ocp.actual_minutes,
                  ocp.operator_id, ocp.notes, ocp.is_active, ocp.created_at,
                  oc.of_id
           FROM maintenance.of_component_phases ocp
           JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
           WHERE ocp.id = ? AND oc.of_id = ? AND ocp.is_active = 1""",
        [str(phase_id), str(wo_id)]
    )
    if not result:
        raise HTTPException(status_code=404, detail="Fase no encontrada en esta OT")
    return result[0]

# ── Endpoints de operaciones ─────────────────────────────────────────────

@router.get("/{wo_id}/operations")
@catch_api_errors
def list_operations(
    wo_id: UUID,
    status: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar operaciones de una orden de trabajo."""
    _get_wo_or_404(db, wo_id)

    conditions = ["op.work_order_id = ?", "op.is_active = 1"]
    params = [str(wo_id)]

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "os.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if status:
        if status not in _VALID_OP_STATUSES:
            raise HTTPException(status_code=400, detail=f"Estado no válido: {status}")
        conditions.append("op.status = ?")
        params.append(status)

    where = " AND ".join(conditions)

    sql = f"""
        SELECT op.id, op.sequence_order, op.phase_type_id, op.operation_name,
               op.operation_description, op.estimated_minutes, op.actual_minutes,
               op.machine_id, op.machine_alternatives,
               op.assigned_operator_id, op.proposed_by_system,
               op.validated_by, op.validated_at,
               op.is_subcontracted, op.supplier_id, op.subcontract_cost_eur,
               op.subcontract_po_ref, op.supplier_delivery_date, op.supplier_actual_delivery,
               op.status, op.started_at, op.completed_at,
               op.chr_snapshot_eur_hour, op.machine_rate_snapshot,
               op.labor_cost_eur, op.machine_cost_eur,
               op.notes, op.created_at,
               m.name AS machine_name,
               CONCAT(s.first_name, ' ', s.last_name) AS assigned_operator_name,
               (SELECT COUNT(*) FROM maintenance.work_order_operation_staff os
                WHERE os.operation_id = op.id AND os.is_active = 1) AS staff_count
        FROM maintenance.work_order_operations op
        LEFT JOIN master.machines m ON m.id = op.machine_id
        LEFT JOIN box00_adn.staff s ON s.id = op.assigned_operator_id
        WHERE {where}
        ORDER BY op.sequence_order ASC, op.created_at ASC
    """
    return db.execute_query(sql, params)

@router.post("/{wo_id}/operations", status_code=201)
@catch_api_errors
def create_operation(
    wo_id: UUID,
    data: OperationCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Crear nueva operación dentro de una OT."""
    wo = _get_wo_or_404(db, wo_id)

    # Solo se pueden crear operaciones si la OT no está completada/cancelada
    if wo["status"] in ("completed", "cancelled"):
        raise HTTPException(
            status_code=400,
            detail="No se pueden crear operaciones en una OT completada o cancelada"
        )

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.work_order_operations
            (work_order_id, sequence_order, phase_type_id, operation_name,
             operation_description, estimated_minutes, machine_id,
             machine_alternatives, assigned_operator_id,
             is_subcontracted, supplier_id, subcontract_cost_eur,
             subcontract_po_ref, supplier_delivery_date,
             status, notes, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pendiente', ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(wo_id),
        data.sequence_order,
        str(data.phase_type_id) if data.phase_type_id else None,
        data.operation_name,
        data.operation_description,
        data.estimated_minutes,
        str(data.machine_id) if data.machine_id else None,
        data.machine_alternatives,
        str(data.assigned_operator_id) if data.assigned_operator_id else None,
        1 if data.is_subcontracted else 0,
        str(data.supplier_id) if data.supplier_id else None,
        data.subcontract_cost_eur,
        data.subcontract_po_ref,
        data.supplier_delivery_date,
        data.notes,
        current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)
    logger.info(
        "Operación creada en WO %s: '%s' (seq=%d) por %s",
        wo_id, data.operation_name, data.sequence_order, current_user["staff_id"],
    )
    return {"id": result[0]["id"], "message": "Operación creada"}

@router.put("/{wo_id}/operations/{op_id}")
@catch_api_errors
def update_operation(
    wo_id: UUID,
    op_id: UUID,
    data: OperationUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Actualizar una operación existente."""
    op = _get_operation_or_404(db, wo_id, op_id)

    # No se pueden editar operaciones completadas o canceladas
    if op["status"] in ("completada", "cancelada"):
        raise HTTPException(
            status_code=400,
            detail="No se pueden editar operaciones completadas o canceladas"
        )

    updates = []
    params = []
    for field, value in data.model_dump(exclude_unset=True).items():
        if field not in _OP_UPDATE_FIELDS:
            continue
        updates.append(f"{field} = ?")
        if isinstance(value, UUID):
            params.append(str(value))
        elif isinstance(value, bool):
            params.append(1 if value else 0)
        else:
            params.append(value)

    if not updates:
        raise HTTPException(status_code=400, detail="Sin campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(op_id))
    params.append(str(wo_id))

    sql = f"""
        UPDATE maintenance.work_order_operations
        SET {', '.join(updates)}
        WHERE id = ? AND work_order_id = ? AND is_active = 1
    """
    db.execute_non_query(sql, params)
    logger.info("Operación %s actualizada en WO %s por %s", op_id, wo_id, current_user["staff_id"])
    return {"message": "Operación actualizada"}

@router.post("/{wo_id}/operations/{op_id}/start")
@catch_api_errors
def start_operation(
    wo_id: UUID,
    op_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Iniciar una operación (pendiente/asignada -> en_progreso).
    Captura snapshots de CHR y tarifa máquina en el momento de inicio."""
    op = _get_operation_or_404(db, wo_id, op_id)
    _validate_op_transition(op["status"], "en_progreso")

    # Capturar snapshot de CHR del operario asignado (si existe)
    chr_snapshot = None
    if op.get("assigned_operator_id"):
        chr_row = db.execute_query("""
            SELECT TOP 1 iq.chr_eur_hour
            FROM rrhh.iluo_qualifications iq
            WHERE iq.staff_id = ? AND iq.is_active = 1
            ORDER BY iq.qualified_at DESC
        """, [str(op["assigned_operator_id"])])
        if chr_row:
            chr_snapshot = chr_row[0].get("chr_eur_hour")

    # Capturar snapshot de tarifa máquina (si hay máquina asignada)
    machine_rate = None
    if op.get("machine_id"):
        machine_row = db.execute_query("""
            SELECT hourly_rate_eur FROM master.machines
            WHERE id = ? AND is_active = 1
        """, [str(op["machine_id"])])
        if machine_row:
            machine_rate = machine_row[0].get("hourly_rate_eur")

    sql = """
        UPDATE maintenance.work_order_operations
        SET status = 'en_progreso',
            started_at = SYSDATETIME(),
            chr_snapshot_eur_hour = COALESCE(?, chr_snapshot_eur_hour),
            machine_rate_snapshot = COALESCE(?, machine_rate_snapshot),
            modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND work_order_id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [
        chr_snapshot, machine_rate,
        current_user["staff_id"], str(op_id), str(wo_id),
    ])
    logger.info("Operación %s iniciada en WO %s por %s", op_id, wo_id, current_user["staff_id"])
    return {"message": "Operación iniciada", "status": "en_progreso"}

@router.post("/{wo_id}/operations/{op_id}/complete")
@catch_api_errors
def complete_operation(
    wo_id: UUID,
    op_id: UUID,
    actual_minutes: Optional[float] = Query(None, ge=0, description="Minutos reales (si no se calcula automáticamente)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Completar una operación: calcula costes de mano de obra y máquina.

    Costes:
    - labor_cost_eur = SUM(staff.actual_minutes * staff.chr_snapshot / 60)
    - machine_cost_eur = actual_minutes * machine_rate_snapshot / 60
    """
    op = _get_operation_or_404(db, wo_id, op_id)
    _validate_op_transition(op["status"], "completada")

    op_id_str = str(op_id)
    wo_id_str = str(wo_id)
    staff_id = current_user["staff_id"]

    try:
        with db.transaction() as tx:
            # 1. Calcular minutos reales de la operación
            if actual_minutes is not None:
                op_actual_minutes = actual_minutes
            else:
                # Calcular desde started_at hasta ahora
                tx.execute("""
                    SELECT DATEDIFF(MINUTE, started_at, SYSDATETIME()) AS elapsed
                    FROM maintenance.work_order_operations
                    WHERE id = ? AND started_at IS NOT NULL
                """, [op_id_str])
                row = tx.fetchone()
                op_actual_minutes = row[0] if row and row[0] else 0

            # 2. Completar staff asignado que no tenga completed_at
            tx.execute("""
                UPDATE maintenance.work_order_operation_staff
                SET completed_at = SYSDATETIME(),
                    actual_minutes = COALESCE(actual_minutes, DATEDIFF(MINUTE, started_at, SYSDATETIME())),
                    modified_at = SYSDATETIME(), modified_by = ?
                WHERE operation_id = ? AND completed_at IS NULL AND is_active = 1
            """, [staff_id, op_id_str])

            # 3. Calcular costes de staff: actual_minutes * chr_snapshot / 60
            tx.execute("""
                UPDATE maintenance.work_order_operation_staff
                SET labor_cost_eur = ISNULL(actual_minutes, 0) * ISNULL(chr_snapshot_eur_hour, 0) / 60.0,
                    modified_at = SYSDATETIME(), modified_by = ?
                WHERE operation_id = ? AND is_active = 1
            """, [staff_id, op_id_str])

            # 4. Sumar labor_cost total del staff
            tx.execute("""
                SELECT ISNULL(SUM(labor_cost_eur), 0) AS total_labor
                FROM maintenance.work_order_operation_staff
                WHERE operation_id = ? AND is_active = 1
            """, [op_id_str])
            labor_row = tx.fetchone()
            total_labor_cost = labor_row[0] if labor_row else 0

            # 5. Calcular coste de máquina
            tx.execute("""
                SELECT machine_rate_snapshot
                FROM maintenance.work_order_operations
                WHERE id = ?
            """, [op_id_str])
            rate_row = tx.fetchone()
            machine_rate = rate_row[0] if rate_row and rate_row[0] else 0
            machine_cost = op_actual_minutes * float(machine_rate) / 60.0 if machine_rate else 0

            # 6. Actualizar la operación como completada
            tx.execute("""
                UPDATE maintenance.work_order_operations
                SET status = 'completada',
                    completed_at = SYSDATETIME(),
                    actual_minutes = ?,
                    labor_cost_eur = ?,
                    machine_cost_eur = ?,
                    modified_at = SYSDATETIME(), modified_by = ?
                WHERE id = ? AND work_order_id = ? AND is_active = 1
            """, [
                op_actual_minutes, total_labor_cost, machine_cost,
                staff_id, op_id_str, wo_id_str,
            ])

    except HTTPException:
        raise
    except (TypeError, ValueError, KeyError, IndexError) as e:
        logger.debug("Data type/structure error completing operation %s: %s", op_id_str, str(e))
        raise HTTPException(
            status_code=400,
            detail="Error en los datos de la operación. Contacte administrador."
        )
    except Exception as e:
        logger.error(
            "Error al completar operación %s de WO %s: %s",
            op_id_str, wo_id_str, e, exc_info=True,
        )
        raise HTTPException(
            status_code=500,
            detail="Error al completar la operación. Contacte administrador."
        )

    logger.info(
        "Operación %s completada en WO %s: labor=%.2f EUR, machine=%.2f EUR, minutes=%.1f",
        op_id_str, wo_id_str, total_labor_cost, machine_cost, op_actual_minutes,
    )
    return {
        "message": "Operación completada",
        "status": "completada",
        "actual_minutes": op_actual_minutes,
        "labor_cost_eur": float(total_labor_cost),
        "machine_cost_eur": float(machine_cost),
    }

# ── Endpoints de staff (personal asignado) ────────────────────────────────

@router.get("/{wo_id}/operations/{op_id}/staff")
@catch_api_errors
def list_operation_staff(
    wo_id: UUID,
    op_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar personal asignado a una operación."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "os.")
    _get_operation_or_404(db, wo_id, op_id)

    sql = f"""
        SELECT os.id, os.staff_id, os.role,
               os.started_at, os.completed_at, os.actual_minutes,
               os.chr_snapshot_eur_hour, os.labor_cost_eur,
               os.notes, os.created_at,
               CONCAT(s.first_name, ' ', s.last_name) AS staff_name,
               s.employee_code
        FROM maintenance.work_order_operation_staff os
        JOIN box00_adn.staff s ON s.id = os.staff_id
        WHERE os.operation_id = ? AND os.is_active = 1
        AND {rls_sql}
        ORDER BY os.created_at ASC
    """
    return db.execute_query(sql, [str(op_id)] + rls_params)

@router.post("/{wo_id}/operations/{op_id}/staff", status_code=201)
@catch_api_errors
def assign_staff(
    wo_id: UUID,
    op_id: UUID,
    data: StaffAssignmentBulk,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Asignar personal (uno o múltiples operarios) a una operación."""
    op = _get_operation_or_404(db, wo_id, op_id)

    if op["status"] in ("completada", "cancelada"):
        raise HTTPException(
            status_code=400,
            detail="No se puede asignar personal a operaciones completadas o canceladas"
        )

    staff_ids = [str(a.staff_id) for a in data.assignments]
    if not staff_ids:
        return {"assigned_ids": [], "skipped_already_assigned": 0}

    placeholders = ",".join(["?"] * len(staff_ids))
    found_rows = db.execute_query(
        f"""SELECT s.id AS staff_id,
                   (SELECT TOP 1 iq.chr_eur_hour
                    FROM rrhh.iluo_qualifications iq
                    WHERE iq.staff_id = s.id AND iq.is_active = 1
                    ORDER BY iq.qualified_at DESC) AS chr_snapshot
            FROM box00_adn.staff s
            WHERE s.id IN ({placeholders}) AND s.is_active = 1""",
        staff_ids,
    )
    found_map = {str(row["staff_id"]): row.get("chr_snapshot") for row in found_rows}
    missing = [sid for sid in staff_ids if sid not in found_map]
    if missing:
        raise HTTPException(status_code=404, detail=f"Staff no encontrado o inactivo: {missing}")

    existing_rows = db.execute_query(
        f"""SELECT staff_id
            FROM maintenance.work_order_operation_staff
            WHERE operation_id = ? AND staff_id IN ({placeholders}) AND is_active = 1""",
        [str(op_id)] + staff_ids,
    )
    already_assigned = {str(r["staff_id"]) for r in existing_rows}

    to_insert = [a for a in data.assignments if str(a.staff_id) not in already_assigned]
    if not to_insert:
        return {"assigned_ids": [], "skipped_already_assigned": len(already_assigned)}

    payload = [
        {
            "operation_id": str(op_id),
            "staff_id": str(a.staff_id),
            "role": a.role,
            "chr_snapshot": float(found_map[str(a.staff_id)]) if found_map.get(str(a.staff_id)) is not None else None,
            "notes": a.notes,
            "created_by": str(current_user["staff_id"]),
        }
        for a in to_insert
    ]
    inserted = db.execute_query(
        """DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
           INSERT INTO maintenance.work_order_operation_staff
               (operation_id, staff_id, role, chr_snapshot_eur_hour, started_at, notes, created_by)
           OUTPUT INSERTED.id INTO @tmp
           SELECT
               CAST(j.operation_id AS UNIQUEIDENTIFIER),
               CAST(j.staff_id     AS UNIQUEIDENTIFIER),
               j.role,
               j.chr_snapshot,
               SYSDATETIME(),
               j.notes,
               CAST(j.created_by   AS UNIQUEIDENTIFIER)
           FROM OPENJSON(?) WITH (
               operation_id NVARCHAR(50)   '$.operation_id',
               staff_id     NVARCHAR(50)   '$.staff_id',
               role         NVARCHAR(100)  '$.role',
               chr_snapshot DECIMAL(18,4)  '$.chr_snapshot',
               notes        NVARCHAR(MAX)  '$.notes',
               created_by   NVARCHAR(50)   '$.created_by'
           ) j;
           SELECT id FROM @tmp;""",
        [json.dumps(payload)],
    )
    assigned_ids = [str(r["id"]) for r in inserted]

    if assigned_ids and op["status"] == "pendiente":
        db.execute_non_query(
            """UPDATE maintenance.work_order_operations
               SET status = 'asignada', modified_at = SYSDATETIME(), modified_by = ?
               WHERE id = ? AND is_active = 1""",
            [current_user["staff_id"], str(op_id)],
        )

    logger.info(
        "Staff asignado a operación %s de WO %s: %d operarios por %s",
        op_id, wo_id, len(assigned_ids), current_user["staff_id"],
    )
    return {"assigned_ids": assigned_ids, "skipped_already_assigned": len(already_assigned)}

@router.delete("/{wo_id}/operations/{op_id}/staff/{staff_assignment_id}")
@catch_api_errors
def remove_staff(
    wo_id: UUID,
    op_id: UUID,
    staff_assignment_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Quitar un operario de una operación (soft delete)."""
    # Verificar que la asignación existe
    assignment = db.execute_query(
        """SELECT id, operation_id FROM maintenance.work_order_operation_staff
           WHERE id = ? AND operation_id = ? AND is_active = 1""",
        [str(staff_assignment_id), str(op_id)]
    )
    if not assignment:
        raise HTTPException(status_code=404, detail="Asignación de staff no encontrada")

    sql = """
        UPDATE maintenance.work_order_operation_staff
        SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND is_active = 1
    """
    db.execute_non_query(sql, [current_user["staff_id"], str(staff_assignment_id)])

    logger.info(
        "Staff assignment %s eliminado de operación %s por %s",
        staff_assignment_id, op_id, current_user["staff_id"],
    )
    return {"message": "Asignación eliminada"}

# ── Schemas para auto-carga de fases ──────────────────────────────────────

class AutoLoadPhasesRequest(BaseModel):
    """Solicitud de auto-carga de fases desde plantilla."""
    component_def_id: Optional[UUID] = None
    die_id: UUID
    quantity: int = Field(1, ge=1, description="Cantidad de piezas")

# ── Helpers para auto-carga ───────────────────────────────────────────────

@catch_api_errors
def _get_template_phases(db: Database, die_id: UUID, component_def_id: Optional[UUID]) -> List[dict]:
    """Obtiene fases de plantilla: primero por componente, fallback por tipo de troquel."""

    # 1. Si hay component_def_id, buscar en component_phase_templates
    if component_def_id:
        phases = db.execute_query("""
            SELECT cpt.phase_type_id, cpt.sequence_order, cpt.estimated_minutes,
                   cpt.is_subcontracted, cpt.default_supplier_id, cpt.notes,
                   mpt.name AS phase_name, mpt.code AS phase_code
            FROM engineering.component_phase_templates cpt
            JOIN master.manufacturing_phase_types mpt ON mpt.id = cpt.phase_type_id
            WHERE cpt.component_def_id = ? AND cpt.is_active = 1
            ORDER BY cpt.sequence_order
        """, [str(component_def_id)])
        if phases:
            return phases

    # 2. Buscar en machining_templates por component_category (Migración 097)
    if component_def_id:
        phases = db.execute_query("""
            SELECT mt.phase_type_id, mt.sequence_order, mt.estimated_minutes,
                   CAST(0 AS BIT) AS is_subcontracted, NULL AS default_supplier_id, mt.notes,
                   mpt.name AS phase_name, mpt.code AS phase_code
            FROM engineering.die_components dc
            JOIN engineering.machining_templates mt
                ON mt.component_category = dc.component_category
                AND mt.template_type = 'fabricacion'
                AND mt.is_active = 1
            JOIN master.manufacturing_phase_types mpt ON mpt.id = mt.phase_type_id
            WHERE dc.id = ?
            ORDER BY mt.sequence_order
        """, [str(component_def_id)])
        if phases:
            return phases

    # 3. Fallback: buscar plantilla por process_type del troquel
    #    Mapeo process_type.code -> template_type
    phases = db.execute_query("""
        SELECT mtp.phase_type_id, mtp.sequence_order, mtp.estimated_minutes,
               mtp.is_subcontracted, mtp.default_supplier_id, mtp.notes,
               mpt.name AS phase_name, mpt.code AS phase_code
        FROM engineering.dies d
        JOIN engineering.process_types pt ON pt.id = d.process_type_id
        CROSS APPLY (
            SELECT TOP 1 mt.id AS template_id
            FROM engineering.manufacturing_templates mt
            WHERE mt.is_active = 1
              AND (
                  mt.template_type = CASE
                      WHEN pt.code LIKE '%stamp%' THEN 'stamping_die'
                      WHEN pt.code LIKE '%progress%' THEN 'progressive_die'
                      WHEN pt.code LIKE '%transfer%' THEN 'transfer_die'
                      WHEN pt.code LIKE '%trim%' OR pt.code LIKE '%cut%' THEN 'trim_die'
                      ELSE 'custom'
                  END
                  OR mt.template_type = 'custom'
              )
            ORDER BY CASE WHEN mt.template_type != 'custom' THEN 0 ELSE 1 END
        ) best_tpl
        JOIN engineering.manufacturing_template_phases mtp
            ON mtp.template_id = best_tpl.template_id AND mtp.is_active = 1
        JOIN master.manufacturing_phase_types mpt ON mpt.id = mtp.phase_type_id
        WHERE d.id = ?
        ORDER BY mtp.sequence_order
    """, [str(die_id)])
    return phases

@catch_api_errors
def _find_best_machine(db: Database, phase_code: str) -> Optional[dict]:
    """Busca la máquina menos cargada compatible con el tipo de fase.
    Mapea phase_code -> machine_category de forma heurística."""

    # Mapeo heurístico fase -> categoría de máquina
    # Incluye códigos de Mig 097 (prep_raw, prog_cnc, finish_mill, etc.)
    _PHASE_TO_MACHINE = {
        # CNC Fresadora
        "roughing": "cnc_mill", "finish_mill": "cnc_mill", "CNC_MILL": "cnc_mill",
        "rough_mill": "cnc_mill", "rough": "cnc_mill", "drill": "cnc_mill",
        # CNC Torno
        "turning": "cnc_lathe", "turn": "cnc_lathe",
        # EDM
        "edm": "edm_sink", "EDM_SINK": "edm_sink",
        "edm_wire": "edm_wire", "EDM_WIRE": "edm_wire",
        # Rectificado
        "grinding": "grinder", "surface_grind": "grinder", "grind": "grinder",
        "cylindrical_grind": "grinder",
        # Sierra
        "raw": "saw", "prep_raw": "saw",
        # CMM / Metrología
        "inspection": "cmm", "quality_check": "cmm", "metro": "cmm",
        # Banco
        "fitting": "bench",
        # Subcontratados (sin máquina)
        "heat_treatment": None, "heat": None, "coat": None,
    }

    category = _PHASE_TO_MACHINE.get(phase_code, "UNKNOWN")
    if category is None:
        # Fase subcontratada (heat, coat) - no necesita máquina
        return None
    if category == "UNKNOWN":
        # Intentar buscar cualquier máquina con menos carga
        result = db.execute_query("""
            SELECT TOP 1 machine_id, asset_code, machine_name, machine_category,
                   total_estimated_minutes, load_status
            FROM maintenance.v_machine_workload
            WHERE load_status != 'overloaded'
            ORDER BY total_estimated_minutes ASC
        """)
        return result[0] if result else None

    result = db.execute_query("""
        SELECT TOP 1 machine_id, asset_code, machine_name, machine_category,
               total_estimated_minutes, load_status
        FROM maintenance.v_machine_workload
        WHERE machine_category = ? AND load_status != 'overloaded'
        ORDER BY total_estimated_minutes ASC
    """, [category])
    if result:
        return result[0]

    # Fallback: cualquier máquina de esa categoría
    result = db.execute_query("""
        SELECT TOP 1 machine_id, asset_code, machine_name, machine_category,
               total_estimated_minutes, load_status
        FROM maintenance.v_machine_workload
        WHERE machine_category = ?
        ORDER BY total_estimated_minutes ASC
    """, [category])
    return result[0] if result else None

@catch_api_errors
def _find_best_operator(db: Database, phase_type_id: UUID) -> Optional[dict]:
    """Busca el operador cualificado menos cargado para un tipo de fase."""

    # Buscar operadores con ILUO qualification para esta fase
    result = db.execute_query("""
        SELECT TOP 1 ow.staff_id, ow.operator_name, ow.employee_code,
               ow.total_estimated_minutes, ow.load_status,
               iq.level AS iluo_level
        FROM maintenance.v_operator_workload ow
        JOIN rrhh.iluo_qualifications iq
            ON iq.staff_id = ow.staff_id
            AND iq.phase_type_id = ?
            AND iq.is_active = 1
            AND iq.level >= ISNULL(iq.required_level, 'I')
        WHERE ow.load_status != 'overloaded'
        ORDER BY ow.total_estimated_minutes ASC
    """, [str(phase_type_id)])
    if result:
        return result[0]

    # Fallback: cualquier operador menos cargado (sin filtro ILUO)
    result = db.execute_query("""
        SELECT TOP 1 staff_id, operator_name, employee_code,
               total_estimated_minutes, load_status
        FROM maintenance.v_operator_workload
        WHERE load_status != 'overloaded'
        ORDER BY total_estimated_minutes ASC
    """)
    return result[0] if result else None

@catch_api_errors
def auto_load_phases_logic(
    db: Database, wo_id: UUID, die_id: UUID,
    component_def_id: Optional[UUID], quantity: int,
    created_by: str
) -> List[dict]:
    """Lógica reutilizable de auto-carga de fases.
    Retorna lista de operaciones creadas con sugerencias de máquina y operador."""

    phases = _get_template_phases(db, die_id, component_def_id)
    if not phases:
        return []

    created_ops = []
    for phase in phases:
        # Buscar mejor máquina y operador
        best_machine = _find_best_machine(db, phase.get("phase_code", ""))
        best_operator = _find_best_operator(db, phase["phase_type_id"])

        machine_id = best_machine["machine_id"] if best_machine else None
        operator_id = best_operator["staff_id"] if best_operator else None

        sql = """
            DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
            INSERT INTO maintenance.work_order_operations
                (work_order_id, sequence_order, phase_type_id, operation_name,
                 operation_description, estimated_minutes, machine_id,
                 assigned_operator_id, component_def_id, quantity,
                 is_subcontracted, status, notes, created_by)
            OUTPUT INSERTED.id INTO @tmp
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'pendiente', ?, ?)
                    SELECT id FROM @tmp;
        """
        params = [
            str(wo_id),
            phase["sequence_order"],
            str(phase["phase_type_id"]),
            phase.get("phase_name", "Fase sin nombre"),
            phase.get("notes"),
            phase.get("estimated_minutes"),
            str(machine_id) if machine_id else None,
            str(operator_id) if operator_id else None,
            str(component_def_id) if component_def_id else None,
            quantity,
            1 if phase.get("is_subcontracted") else 0,
            phase.get("notes"),
            created_by,
        ]
        result = db.execute_query(sql, params)
        op_id = result[0]["id"] if result else None

        created_ops.append({
            "operation_id": op_id,
            "sequence_order": phase["sequence_order"],
            "phase_name": phase.get("phase_name"),
            "phase_code": phase.get("phase_code"),
            "estimated_minutes": phase.get("estimated_minutes"),
            "quantity": quantity,
            "machine_suggestion": {
                "machine_id": best_machine["machine_id"] if best_machine else None,
                "asset_code": best_machine.get("asset_code") if best_machine else None,
                "machine_name": best_machine.get("machine_name") if best_machine else None,
                "load_status": best_machine.get("load_status") if best_machine else None,
            } if best_machine else None,
            "operator_suggestion": {
                "staff_id": best_operator["staff_id"] if best_operator else None,
                "operator_name": best_operator.get("operator_name") if best_operator else None,
                "load_status": best_operator.get("load_status") if best_operator else None,
            } if best_operator else None,
        })

    return created_ops

# ── Endpoints de auto-carga de fases ──────────────────────────────────────

@router.post("/{wo_id}/auto-load-phases", status_code=201)
@catch_api_errors
def auto_load_phases(
    wo_id: UUID,
    data: AutoLoadPhasesRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Auto-cargar fases desde plantilla para un componente/troquel.

    1. Busca plantilla por component_def_id (component_phase_templates)
    2. Fallback: plantilla genérica por tipo de troquel (manufacturing_templates)
    3. Para cada fase: sugiere máquina (menos cargada) y operador (cualificado + menos cargado)
    4. Crea las operaciones en la OT
    """
    wo = _get_wo_or_404(db, wo_id)
    if wo["status"] in ("completed", "cancelled"):
        raise HTTPException(
            status_code=400,
            detail="No se pueden auto-cargar fases en una OT completada o cancelada"
        )

    created_ops = auto_load_phases_logic(
        db, wo_id, data.die_id, data.component_def_id,
        data.quantity, current_user["staff_id"]
    )

    if not created_ops:
        raise HTTPException(
            status_code=404,
            detail="No se encontraron plantillas de fases para este componente/troquel"
        )

    logger.info(
        "Auto-cargadas %d fases en WO %s (die=%s, component=%s, qty=%d) por %s",
        len(created_ops), wo_id, data.die_id, data.component_def_id,
        data.quantity, current_user["staff_id"],
    )
    return {"operations": created_ops, "count": len(created_ops)}

@router.get("/{wo_id}/component-phases-preview")
@catch_api_errors
def component_phases_preview(
    wo_id: UUID,
    die_id: UUID = Query(..., description="ID del troquel"),
    component_def_id: Optional[UUID] = Query(None, description="ID del componente (opcional)"),
    quantity: int = Query(1, ge=1, description="Cantidad"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vista previa de fases que se auto-cargarían SIN crearlas.

    Retorna las fases con sugerencias de máquina y operador para que el
    frontend muestre un preview antes de confirmar.
    """
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    _get_wo_or_404(db, wo_id)

    phases = _get_template_phases(db, die_id, component_def_id)
    if not phases:
        return {"phases": [], "count": 0, "source": "none"}

    # Determinar origen
    source = "component_template" if component_def_id else "die_template"
    if component_def_id:
        check = db.execute_query(f"""
            SELECT COUNT(*) AS cnt FROM engineering.component_phase_templates
            WHERE component_def_id = ? AND is_active = 1
            AND {rls_sql}
        """, [str(component_def_id)] + rls_params)
        if not check or check[0]["cnt"] == 0:
            source = "die_template_fallback"

    preview = []
    for phase in phases:
        best_machine = _find_best_machine(db, phase.get("phase_code", ""))
        best_operator = _find_best_operator(db, phase["phase_type_id"])

        preview.append({
            "sequence_order": phase["sequence_order"],
            "phase_type_id": str(phase["phase_type_id"]),
            "phase_name": phase.get("phase_name"),
            "phase_code": phase.get("phase_code"),
            "estimated_minutes": phase.get("estimated_minutes"),
            "total_minutes": (phase.get("estimated_minutes") or 0) * quantity,
            "is_subcontracted": bool(phase.get("is_subcontracted")),
            "machine_suggestion": {
                "machine_id": str(best_machine["machine_id"]) if best_machine else None,
                "asset_code": best_machine.get("asset_code") if best_machine else None,
                "machine_name": best_machine.get("machine_name") if best_machine else None,
                "load_status": best_machine.get("load_status") if best_machine else None,
                "current_hours": float(best_machine.get("total_estimated_minutes", 0)) / 60.0 if best_machine else 0,
            } if best_machine else None,
            "operator_suggestion": {
                "staff_id": str(best_operator["staff_id"]) if best_operator else None,
                "operator_name": best_operator.get("operator_name") if best_operator else None,
                "load_status": best_operator.get("load_status") if best_operator else None,
                "current_hours": float(best_operator.get("total_estimated_minutes", 0)) / 60.0 if best_operator else 0,
            } if best_operator else None,
        })

    return {"phases": preview, "count": len(preview), "source": source, "quantity": quantity}

# ── DELETE operación ────────────────────────────────────────────────────

@router.delete("/{wo_id}/operations/{op_id}")
@catch_api_errors
def delete_operation(
    wo_id: UUID,
    op_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Eliminar (soft-delete) una operación de una OT.
    Bloquea eliminación de fases marcadas como Metrología (is_non_deletable en plantilla)."""
    wo = _get_wo_or_404(db, wo_id)
    if wo["status"] in ("completed", "cancelled"):
        raise HTTPException(status_code=400, detail="No se pueden eliminar operaciones en una OT completada o cancelada")

    op = db.execute_query(
        """SELECT id, operation_name, status, phase_type_id
           FROM maintenance.work_order_operations
           WHERE id = ? AND work_order_id = ? AND is_active = 1""",
        [str(op_id), str(wo_id)]
    )
    if not op:
        raise HTTPException(status_code=404, detail="Operación no encontrada en esta OT")

    op_row = op[0]
    if op_row["status"] in ("completada", "cancelada"):
        raise HTTPException(status_code=400, detail="No se pueden eliminar operaciones completadas o canceladas")

    # Check if phase is non-deletable (metrología)
    op_name = str(op_row.get("operation_name") or "").lower()
    if "metrolog" in op_name:
        raise HTTPException(status_code=403, detail="Esta fase de Metrología no se puede eliminar (obligatoria)")

    # Also check via phase_type if it maps to a non-deletable template phase
    if op_row.get("phase_type_id"):
        non_del = db.execute_query("""
            SELECT TOP 1 mtp.is_non_deletable
            FROM engineering.machining_template_phases mtp
            WHERE mtp.phase_type_id = ? AND mtp.is_non_deletable = 1 AND mtp.is_active = 1
        """, [str(op_row["phase_type_id"])])
        if non_del:
            raise HTTPException(status_code=403, detail="Esta fase no se puede eliminar (marcada como obligatoria en la plantilla)")

    db.execute_non_query("""
        UPDATE maintenance.work_order_operations
        SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
        WHERE id = ? AND work_order_id = ? AND is_active = 1
    """, [current_user["staff_id"], str(op_id), str(wo_id)])

    logger.info("Operación %s eliminada de WO %s por %s", op_id, wo_id, current_user["staff_id"])
    return {"message": "Operación eliminada"}

# ── Reordenar operaciones ───────────────────────────────────────────────

class ReorderItem(BaseModel):
    operation_id: UUID
    sequence_order: int = Field(..., ge=1)

class ReorderRequest(BaseModel):
    operations: List[ReorderItem]

@router.put("/{wo_id}/operations-reorder")
@catch_api_errors
def reorder_operations(
    wo_id: UUID,
    data: ReorderRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Reordenar operaciones de una OT."""
    wo = _get_wo_or_404(db, wo_id)
    if wo["status"] in ("completed", "cancelled"):
        raise HTTPException(status_code=400, detail="No se pueden reordenar operaciones en una OT completada o cancelada")

    import json as _json
    ops_json = _json.dumps([
        {"id": str(item.operation_id), "sequence_order": item.sequence_order}
        for item in data.operations
    ])
    db.execute_non_query("""
        UPDATE tgt
        SET tgt.sequence_order = src.sequence_order,
            tgt.modified_at    = SYSDATETIME(),
            tgt.modified_by    = ?
        FROM maintenance.work_order_operations tgt
        INNER JOIN OPENJSON(?) WITH (
            id             NVARCHAR(36) '$.id',
            sequence_order INT          '$.sequence_order'
        ) src ON tgt.id = CAST(src.id AS UNIQUEIDENTIFIER)
        WHERE tgt.work_order_id = ? AND tgt.is_active = 1
    """, [current_user["staff_id"], ops_json, str(wo_id)])

    logger.info("Reordenadas %d operaciones en WO %s por %s", len(data.operations), wo_id, current_user["staff_id"])
    return {"message": f"Reordenadas {len(data.operations)} operaciones"}

# ── Aplicar plantilla de mecanizado por template_id ──────────────────────

@router.post("/{wo_id}/apply-template/{template_id}", status_code=201)
@catch_api_errors
def apply_machining_template(
    wo_id: UUID,
    template_id: UUID,
    clear_existing: bool = Query(False, description="Si True, elimina operaciones existentes antes de aplicar"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Aplicar una plantilla de mecanizado (machining_templates) a una OT.
    Crea operaciones a partir de las fases de la plantilla seleccionada."""
    wo = _get_wo_or_404(db, wo_id)
    if wo["status"] in ("completed", "cancelled"):
        raise HTTPException(status_code=400, detail="No se puede aplicar plantilla en una OT completada o cancelada")

    # Verify template exists
    tpl = db.execute_query("""
        SELECT id, template_code, template_name, component_category
        FROM engineering.machining_templates
        WHERE id = ? AND is_active = 1
    """, [str(template_id)])
    if not tpl:
        raise HTTPException(status_code=404, detail="Plantilla de mecanizado no encontrada")

    # Get template phases
    phases = db.execute_query("""
        SELECT id, phase_name, phase_type, phase_order, machine_category,
               estimated_minutes, is_subcontracted, is_mandatory, is_non_deletable, notes
        FROM engineering.machining_template_phases
        WHERE template_id = ? AND is_active = 1
        ORDER BY phase_order
    """, [str(template_id)])

    if not phases:
        raise HTTPException(status_code=404, detail="La plantilla no tiene fases definidas")

    # Optionally clear existing operations
    if clear_existing:
        db.execute_non_query("""
            UPDATE maintenance.work_order_operations
            SET is_active = 0, modified_at = SYSDATETIME(), modified_by = ?
            WHERE work_order_id = ? AND is_active = 1
              AND status NOT IN ('completada', 'cancelada')
        """, [current_user["staff_id"], str(wo_id)])

    # Find max current sequence_order
    max_seq = db.execute_scalar("""
        SELECT ISNULL(MAX(sequence_order), 0)
        FROM maintenance.work_order_operations
        WHERE work_order_id = ? AND is_active = 1
    """, [str(wo_id)]) or 0
    if clear_existing:
        max_seq = 0

    # Pre-fetch one machine per distinct category (1 query vs N) — NEWID() for random pick
    import json as _json
    from uuid import uuid4 as _uuid4
    needed_categories = list({p["machine_category"] for p in phases if p.get("machine_category")})
    machine_by_category: dict = {}
    if needed_categories:
        cats_json = _json.dumps([{"cat": c} for c in needed_categories])
        machine_rows = db.execute_query("""
            SELECT ranked.machine_category, ranked.id
            FROM (
                SELECT m.machine_category, m.id,
                       ROW_NUMBER() OVER (PARTITION BY m.machine_category ORDER BY NEWID()) AS rn
                FROM master.machines m
                INNER JOIN OPENJSON(?) WITH (cat NVARCHAR(100) '$.cat') cats
                       ON m.machine_category = cats.cat
                WHERE m.is_active = 1 AND m.status = 'operational'
            ) ranked
            WHERE ranked.rn = 1
        """, [cats_json])
        machine_by_category = {row["machine_category"]: str(row["id"]) for row in machine_rows}

    # Build rows with Python-generated UUIDs for OUTPUT simulation
    template_note = f"Desde plantilla: {tpl[0]['template_name']}"
    staff_id = current_user["staff_id"]
    created_ops = []
    rows_for_insert = []
    for phase in phases:
        seq = (max_seq + phase["phase_order"]) if not clear_existing else phase["phase_order"]
        machine_id = machine_by_category.get(phase.get("machine_category") or "")
        new_id = str(_uuid4())
        rows_for_insert.append({
            "id": new_id,
            "seq": seq,
            "name": phase["phase_name"],
            "desc": phase.get("notes") or "",
            "est_min": phase.get("estimated_minutes"),
            "machine_id": machine_id or "",
            "is_sub": 1 if phase.get("is_subcontracted") else 0,
        })
        created_ops.append({
            "id": new_id,
            "sequence_order": seq,
            "phase_name": phase["phase_name"],
            "estimated_minutes": phase.get("estimated_minutes"),
            "is_non_deletable": bool(phase.get("is_non_deletable")),
            "machine_id": machine_id,
        })

    rows_json = _json.dumps(rows_for_insert)
    db.execute_non_query("""
        INSERT INTO maintenance.work_order_operations
            (id, work_order_id, sequence_order, operation_name,
             operation_description, estimated_minutes, machine_id,
             is_subcontracted, status, notes, created_by)
        SELECT CAST(j.id AS UNIQUEIDENTIFIER),
               CAST(? AS UNIQUEIDENTIFIER),
               j.seq, j.name, j.desc,
               NULLIF(j.est_min, 0),
               NULLIF(CAST(j.machine_id AS NVARCHAR(36)), ''),
               j.is_sub, 'pendiente', ?, ?
        FROM OPENJSON(?) WITH (
            id        NVARCHAR(36) '$.id',
            seq       INT          '$.seq',
            name      NVARCHAR(200) '$.name',
            desc      NVARCHAR(MAX) '$.desc',
            est_min   FLOAT         '$.est_min',
            machine_id NVARCHAR(36) '$.machine_id',
            is_sub    INT           '$.is_sub'
        ) j
    """, [str(wo_id), template_note, staff_id, rows_json])

    logger.info(
        "Plantilla '%s' aplicada a WO %s: %d fases creadas por %s",
        tpl[0]["template_name"], wo_id, len(created_ops), current_user["staff_id"],
    )
    return {
        "template": tpl[0]["template_name"],
        "operations": created_ops,
        "count": len(created_ops),
    }


# ── Endpoints de fases (of_component_phases) ─────────────────────────────

@router.post("/{wo_id}/phases", status_code=201)
@catch_api_errors
def create_phase(
    wo_id: UUID,
    data: PhaseCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Crear nueva fase dentro de una OT."""
    wo = _get_wo_or_404(db, wo_id)

    # No se pueden crear fases en OT completadas/canceladas
    if wo["status"] in ("completed", "cancelled"):
        raise HTTPException(
            status_code=400,
            detail="No se pueden crear fases en una OT completada o cancelada"
        )

    # Obtener el primer of_component de la OT (asumimos que hay al menos uno)
    of_comp = db.execute_query(
        "SELECT TOP(1) id FROM maintenance.of_components WHERE of_id = ? AND is_active = 1",
        [str(wo_id)]
    )
    if not of_comp:
        raise HTTPException(
            status_code=400,
            detail="La OT no tiene componentes asociados"
        )

    # Validar que phase_type_id existe
    phase_type = db.execute_query(
        "SELECT id FROM master.manufacturing_phase_types WHERE id = ? AND is_active = 1",
        [str(data.phase_type_id)]
    )
    if not phase_type:
        raise HTTPException(status_code=404, detail="Tipo de fase no encontrado")

    # Insertar nueva fase
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.of_component_phases
            (of_component_id, phase_type_id, sequence_order, estimated_minutes,
             notes, status, created_by, company_id)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, 'pending', ?, ?)
                SELECT id FROM @tmp;
    """
    result = db.execute_query(sql, [
        of_comp[0]["id"],
        str(data.phase_type_id),
        data.sequence_order,
        data.estimated_minutes,
        data.notes,
        current_user["staff_id"],
        wo["company_id"],
    ])

    logger.info(
        "Fase creada en WO %s: seq=%d por %s",
        wo_id, data.sequence_order, current_user["staff_id"]
    )
    return {"id": result[0]["id"], "message": "Fase creada"}


@router.put("/{wo_id}/phases/{phase_id}")
@catch_api_errors
def update_phase(
    wo_id: UUID,
    phase_id: UUID,
    data: PhaseUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Actualizar campos editables de una fase."""
    phase = _get_phase_or_404(db, wo_id, phase_id)

    # Solo se pueden editar fases en estado pending o in_progress
    if phase["status"] not in ("pending", "in_progress"):
        raise HTTPException(
            status_code=400,
            detail=f"No se pueden editar fases en estado '{phase['status']}'"
        )

    updates = []
    params = []

    if data.estimated_minutes is not None:
        updates.append("estimated_minutes = ?")
        params.append(data.estimated_minutes)

    if data.notes is not None:
        updates.append("notes = ?")
        params.append(data.notes)

    if data.operator_id is not None:
        updates.append("operator_id = ?")
        params.append(str(data.operator_id))

    if not updates:
        return {"message": "Sin cambios"}

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(phase_id))

    update_sql = f"""
        UPDATE maintenance.of_component_phases
        SET {', '.join(updates)}
        WHERE id = ?
    """

    db.execute_non_query(update_sql, params)

    logger.info(
        "Fase %s en WO %s actualizada por %s",
        phase_id, wo_id, current_user["staff_id"]
    )
    return {"message": "Fase actualizada"}


@router.put("/{wo_id}/phases/{phase_id}/reorder")
@catch_api_errors
def reorder_phase(
    wo_id: UUID,
    phase_id: UUID,
    data: PhaseReorder,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Reordenar una fase dentro de la OT."""
    phase = _get_phase_or_404(db, wo_id, phase_id)

    current_seq = phase["sequence_order"]
    new_seq = data.new_sequence

    if current_seq == new_seq:
        return {"message": "Sin cambios en la secuencia"}

    # Obtener todas las fases del mismo componente ordenadas
    all_phases = db.execute_query(
        """SELECT id, sequence_order FROM maintenance.of_component_phases
           WHERE of_component_id = ? AND is_active = 1
           ORDER BY sequence_order""",
        [phase["of_component_id"]]
    )

    # Validar nueva secuencia está en rango válido
    if new_seq < 1 or new_seq > len(all_phases):
        raise HTTPException(
            status_code=400,
            detail=f"Nueva secuencia fuera de rango (1-{len(all_phases)})"
        )

    # Reajustar secuencias
    if current_seq < new_seq:
        # Mover hacia adelante: decrementar fases intermedias
        db.execute_non_query(
            """UPDATE maintenance.of_component_phases
               SET sequence_order = sequence_order - 1,
                   modified_at = SYSDATETIME(), modified_by = ?
               WHERE of_component_id = ? AND is_active = 1
                 AND sequence_order > ? AND sequence_order <= ?""",
            [current_user["staff_id"], phase["of_component_id"], current_seq, new_seq]
        )
    else:
        # Mover hacia atrás: incrementar fases intermedias
        db.execute_non_query(
            """UPDATE maintenance.of_component_phases
               SET sequence_order = sequence_order + 1,
                   modified_at = SYSDATETIME(), modified_by = ?
               WHERE of_component_id = ? AND is_active = 1
                 AND sequence_order >= ? AND sequence_order < ?""",
            [current_user["staff_id"], phase["of_component_id"], new_seq, current_seq]
        )

    # Actualizar la fase actual a la nueva secuencia
    db.execute_non_query(
        """UPDATE maintenance.of_component_phases
           SET sequence_order = ?,
               modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ?""",
        [new_seq, current_user["staff_id"], str(phase_id)]
    )

    logger.info(
        "Fase %s reordenada en WO %s: seq %d -> %d por %s",
        phase_id, wo_id, current_seq, new_seq, current_user["staff_id"]
    )
    return {"message": "Fase reordenada", "old_sequence": current_seq, "new_sequence": new_seq}


@router.delete("/{wo_id}/phases/{phase_id}", status_code=204)
@catch_api_errors
def delete_phase(
    wo_id: UUID,
    phase_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("maintenance.write")),
):
    """Eliminar (soft delete) una fase de una OT."""
    phase = _get_phase_or_404(db, wo_id, phase_id)

    # Solo se pueden eliminar fases en estado pending
    if phase["status"] != "pending":
        raise HTTPException(
            status_code=400,
            detail=f"Solo se pueden eliminar fases en estado 'pending' (actual: '{phase['status']}')"
        )

    # Soft delete
    db.execute_non_query(
        """UPDATE maintenance.of_component_phases
           SET is_active = 0,
               modified_at = SYSDATETIME(), modified_by = ?
           WHERE id = ?""",
        [current_user["staff_id"], str(phase_id)]
    )

    logger.info(
        "Fase %s eliminada de WO %s por %s",
        phase_id, wo_id, current_user["staff_id"]
    )
    # 204 No Content
