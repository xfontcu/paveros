"""
Inspección Dimensional - Informes dimensionales por línea de fabricación.
Cada línea de of_components puede tener un informe con múltiples puntos de medición.
"""

import logging
from datetime import datetime
from decimal import Decimal, ROUND_HALF_UP
from uuid import UUID
from typing import Optional, List

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ─── Pydantic Schemas ───────────────────────────────────────────────────

class InspectionReportCreate(BaseModel):
    inspector_id: Optional[UUID] = None
    notes: Optional[str] = Field(None, max_length=1000)


class InspectionReportUpdate(BaseModel):
    status: Optional[str] = None
    inspector_id: Optional[UUID] = None
    notes: Optional[str] = Field(None, max_length=1000)
    overall_result: Optional[str] = None


class MeasurementCreate(BaseModel):
    dimension_name: str = Field(..., min_length=1, max_length=100)
    nominal_value: float
    tolerance_plus: float = Field(0.02, ge=0)
    tolerance_minus: float = Field(0.02, ge=0)
    measured_value: Optional[float] = None
    notes: Optional[str] = Field(None, max_length=500)


class MeasurementBatchCreate(BaseModel):
    measurements: List[MeasurementCreate]


class MeasurementUpdate(BaseModel):
    measured_value: float
    notes: Optional[str] = Field(None, max_length=500)


# ─── Helpers ────────────────────────────────────────────────────────────

@catch_api_errors
def _get_of_component_or_404(db: Database, of_id: UUID, line_id: UUID, current_user: dict = None):
    """Verificar que la línea de componente existe y pertenece a la OF (con RLS)."""
    if current_user:
        rls_sql, rls_params = rls_company_filter(current_user, "mo.")
        row = db.execute_query("""
            SELECT oc.id, oc.of_id, oc.component_def_id, oc.line_status
            FROM maintenance.of_components oc
            JOIN maintenance.manufacturing_orders mo ON mo.id = oc.of_id
            WHERE oc.id = ? AND oc.of_id = ? AND oc.is_active = 1 AND """ + rls_sql + """
        """, [str(line_id), str(of_id)] + rls_params)
    else:
        row = db.execute_query("""
            SELECT oc.id, oc.of_id, oc.component_def_id, oc.line_status
            FROM maintenance.of_components oc
            WHERE oc.id = ? AND oc.of_id = ? AND oc.is_active = 1
        """, [str(line_id), str(of_id)])
    if not row:
        raise HTTPException(status_code=404, detail="Linea de componente no encontrada")
    return row[0]


@catch_api_errors
def _recalculate_report_status(db: Database, report_id: str):
    """Recalcular overall_result y status del informe basado en mediciones."""
    measurements = db.execute_query("""
        SELECT measured_value, result
        FROM quality.dimensional_measurements
        WHERE report_id = ? AND is_active = 1
    """, [report_id])

    if not measurements:
        return

    total = len(measurements)
    measured = [m for m in measurements if m["measured_value"] is not None]
    passed = [m for m in measured if m["result"] == "pass"]
    failed = [m for m in measured if m["result"] == "fail"]

    if len(measured) == 0:
        status = "pending"
        overall = None
    elif len(failed) > 0:
        status = "failed"
        overall = "fail"
    elif len(passed) == total:
        status = "passed"
        overall = "pass"
    else:
        status = "in_progress"
        overall = None

    db.execute_non_query("""
        UPDATE quality.dimensional_reports
        SET status = ?, overall_result = ?, modified_at = SYSDATETIME()
        WHERE id = ?
    """, [status, overall, report_id])


# ─── Endpoints ──────────────────────────────────────────────────────────

@router.get("/{of_id}/components/{line_id}/inspection")
@catch_api_errors
def get_inspection_report(
    of_id: UUID,
    line_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener informe dimensional para una linea de componente."""
    _get_of_component_or_404(db, of_id, line_id, current_user)

    report = db.execute_query("""
        SELECT dr.*,
               CONCAT(s.first_name, ' ', s.last_name) AS inspector_name
        FROM quality.dimensional_reports dr
        LEFT JOIN box00_adn.staff s ON s.id = dr.inspector_id
        WHERE dr.of_component_id = ? AND dr.is_active = 1
    """, [str(line_id)])

    if not report:
        return None

    report_data = report[0]

    # Cargar mediciones
    measurements = db.execute_query("""
        SELECT dm.*,
               CONCAT(s.first_name, ' ', s.last_name) AS measured_by_name
        FROM quality.dimensional_measurements dm
        LEFT JOIN box00_adn.staff s ON s.id = dm.measured_by
        WHERE dm.report_id = ? AND dm.is_active = 1
        ORDER BY dm.sequence_number
    """, [str(report_data["id"])])

    report_data["measurements"] = measurements
    return report_data


@router.post("/{of_id}/components/{line_id}/inspection", status_code=201)
@catch_api_errors
def create_inspection_report(
    of_id: UUID,
    line_id: UUID,
    data: InspectionReportCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Crear informe dimensional para una linea de componente."""
    _get_of_component_or_404(db, of_id, line_id, current_user)

    # Verificar que no exista ya un informe activo
    existing = db.execute_query("""
        SELECT id FROM quality.dimensional_reports
        WHERE of_component_id = ? AND is_active = 1
    """, [str(line_id)])
    if existing:
        raise HTTPException(status_code=400, detail="Ya existe un informe dimensional para esta linea")

    # Generar numero secuencial: DIR-{YYYY}-{NNNNN}
    current_year = datetime.now().year
    last_seq = db.execute_scalar("""
        SELECT ISNULL(MAX(CAST(RIGHT(report_number, 5) AS INT)), 0)
        FROM quality.dimensional_reports
        WHERE report_number LIKE ?
    """, [f"DIR-{current_year}-%"])
    next_seq = (last_seq or 0) + 1
    report_number = f"DIR-{current_year}-{next_seq:05d}"

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, report_number NVARCHAR(50));
        INSERT INTO quality.dimensional_reports
            (of_component_id, report_number, inspector_id, notes,
             company_id, created_by)
        OUTPUT INSERTED.id, INSERTED.report_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?)
                SELECT id, report_number FROM @tmp;
    """, [
        str(line_id), report_number,
        str(data.inspector_id) if data.inspector_id else None,
        data.notes,
        current_user["company_id"],
        current_user["staff_id"],
    ])

    logger.info("Informe dimensional %s creado para linea %s", report_number, line_id)
    return {"id": result[0]["id"], "report_number": result[0]["report_number"]}


@router.put("/{of_id}/components/{line_id}/inspection/{report_id}")
@catch_api_errors
def update_inspection_report(
    of_id: UUID,
    line_id: UUID,
    report_id: UUID,
    data: InspectionReportUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar informe dimensional."""
    _get_of_component_or_404(db, of_id, line_id, current_user)

    updates = []
    params = []
    if data.status:
        valid_statuses = ("pending", "in_progress", "passed", "failed", "conditional")
        if data.status not in valid_statuses:
            raise HTTPException(status_code=400, detail=f"Estado invalido. Validos: {valid_statuses}")
        updates.append("status = ?")
        params.append(data.status)
    if data.inspector_id:
        updates.append("inspector_id = ?")
        params.append(str(data.inspector_id))
    if data.notes is not None:
        updates.append("notes = ?")
        params.append(data.notes)
    if data.overall_result:
        updates.append("overall_result = ?")
        params.append(data.overall_result)

    if not updates:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    updates.append("modified_at = SYSDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user["staff_id"])
    params.append(str(report_id))

    db.execute_non_query("""
        UPDATE quality.dimensional_reports
        SET """ + ', '.join(updates) + """
        WHERE id = ? AND of_component_id = ? AND is_active = 1
    """, params + [str(line_id)])

    return {"message": "Informe actualizado"}


@router.get("/{of_id}/components/{line_id}/inspection/{report_id}/measurements")
@catch_api_errors
def list_measurements(
    of_id: UUID,
    line_id: UUID,
    report_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar mediciones de un informe dimensional."""
    measurements = db.execute_query("""
        SELECT dm.*,
               CONCAT(s.first_name, ' ', s.last_name) AS measured_by_name
        FROM quality.dimensional_measurements dm
        LEFT JOIN box00_adn.staff s ON s.id = dm.measured_by
        WHERE dm.report_id = ? AND dm.is_active = 1
        ORDER BY dm.sequence_number
    """, [str(report_id)])
    return measurements


@router.post("/{of_id}/components/{line_id}/inspection/{report_id}/measurements", status_code=201)
@catch_api_errors
def add_measurements(
    of_id: UUID,
    line_id: UUID,
    report_id: UUID,
    data: MeasurementBatchCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Añadir puntos de medicion al informe (batch)."""
    _get_of_component_or_404(db, of_id, line_id, current_user)

    # Obtener ultimo sequence_number
    last_seq = db.execute_scalar("""
        SELECT ISNULL(MAX(sequence_number), 0)
        FROM quality.dimensional_measurements
        WHERE report_id = ? AND is_active = 1
    """, [str(report_id)]) or 0

    created = []
    for i, m in enumerate(data.measurements):
        seq = last_seq + i + 1

        # Si tiene measured_value, calcular resultado
        result = None
        measured_at = None
        measured_by = None
        if m.measured_value is not None:
            nom = Decimal(str(m.nominal_value))
            lower = nom - Decimal(str(m.tolerance_minus))
            upper = nom + Decimal(str(m.tolerance_plus))
            result = "pass" if lower <= Decimal(str(m.measured_value)) <= upper else "fail"
            measured_at = "SYSDATETIME()"
            measured_by = current_user["staff_id"]

        if m.measured_value is not None:
            db.execute_non_query("""
                INSERT INTO quality.dimensional_measurements
                    (report_id, sequence_number, dimension_name, nominal_value,
                     tolerance_plus, tolerance_minus, measured_value, result,
                     measured_by, measured_at, notes)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, SYSDATETIME(), ?)
            """, [
                str(report_id), seq, m.dimension_name, m.nominal_value,
                m.tolerance_plus, m.tolerance_minus,
                m.measured_value, result,
                current_user["staff_id"], m.notes,
            ])
        else:
            db.execute_non_query("""
                INSERT INTO quality.dimensional_measurements
                    (report_id, sequence_number, dimension_name, nominal_value,
                     tolerance_plus, tolerance_minus, notes)
                VALUES (?, ?, ?, ?, ?, ?, ?)
            """, [
                str(report_id), seq, m.dimension_name, m.nominal_value,
                m.tolerance_plus, m.tolerance_minus, m.notes,
            ])

        created.append({"sequence": seq, "dimension": m.dimension_name, "result": result})

    # Recalcular estado del informe
    _recalculate_report_status(db, str(report_id))

    return {"measurements_created": len(created), "details": created}


@router.put("/{of_id}/components/{line_id}/inspection/{report_id}/measurements/{meas_id}")
@catch_api_errors
def update_measurement(
    of_id: UUID,
    line_id: UUID,
    report_id: UUID,
    meas_id: UUID,
    data: MeasurementUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Registrar valor medido. Auto-calcula pass/fail."""
    _get_of_component_or_404(db, of_id, line_id, current_user)

    # Obtener nominal y tolerancias
    meas = db.execute_query("""
        SELECT nominal_value, tolerance_plus, tolerance_minus
        FROM quality.dimensional_measurements
        WHERE id = ? AND report_id = ? AND is_active = 1
    """, [str(meas_id), str(report_id)])

    if not meas:
        raise HTTPException(status_code=404, detail="Medicion no encontrada")

    m = meas[0]
    nominal = Decimal(str(m["nominal_value"]))
    tol_minus = Decimal(str(m["tolerance_minus"]))
    tol_plus = Decimal(str(m["tolerance_plus"]))
    measured = Decimal(str(data.measured_value))
    lower = nominal - tol_minus
    upper = nominal + tol_plus
    result = "pass" if lower <= measured <= upper else "fail"

    db.execute_non_query("""
        UPDATE quality.dimensional_measurements
        SET measured_value = ?, result = ?,
            measured_by = ?, measured_at = SYSDATETIME(),
            notes = COALESCE(?, notes),
            modified_at = SYSDATETIME()
        WHERE id = ?
    """, [
        data.measured_value, result,
        current_user["staff_id"],
        data.notes,
        str(meas_id),
    ])

    # Recalcular estado del informe
    _recalculate_report_status(db, str(report_id))

    return {
        "measurement_id": str(meas_id),
        "measured_value": data.measured_value,
        "result": result,
        "nominal": float(nominal),
        "range": f"[{float(lower):.4f}, {float(upper):.4f}]",
    }
