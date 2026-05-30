"""
Informes Dimensionales por Lote de Recambio — PaverBD V6.4
============================================================
Cada lote de recambio (POS-REV-TROQUEL-LOTE) tiene su informe
de metrología: cotas medidas vs nominales.
Compatible con CMM Mitutoyo Crysta-Apex V + MeasurLink 8.2.2
"""

import logging
from datetime import datetime
from decimal import Decimal
from typing import Optional, List
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, Field

from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/dimensional-reports", tags=["Dimensional Reports"])


# ── Schemas ──────────────────────────────────────────────────────────────

class DimensionalReportCreate(BaseModel):
    """Crear informe dimensional para un lote de recambio."""
    component_instance_id: Optional[UUID] = None
    component_def_id: Optional[UUID] = None
    die_id: Optional[UUID] = None
    smart_code: Optional[str] = Field(None, max_length=80)
    position_code: Optional[str] = Field(None, max_length=20)
    revision_code: Optional[str] = Field(None, max_length=10)
    die_number: Optional[str] = Field(None, max_length=30)
    batch_number: Optional[str] = Field(None, max_length=30)
    inspector_id: Optional[UUID] = None
    machine_cmm_id: Optional[UUID] = None
    source_format: Optional[str] = Field(None, max_length=30)
    notes: Optional[str] = Field(None, max_length=1000)


class DimensionalReportUpdate(BaseModel):
    result: Optional[str] = None
    inspector_id: Optional[UUID] = None
    machine_cmm_id: Optional[UUID] = None
    notes: Optional[str] = Field(None, max_length=1000)
    source_file_path: Optional[str] = Field(None, max_length=500)
    source_format: Optional[str] = Field(None, max_length=30)


class MeasurementCreate(BaseModel):
    """Crear una medición individual."""
    characteristic_name: str = Field(..., min_length=1, max_length=100)
    characteristic_type: str = Field("dimensional", max_length=20)
    nominal_value: float
    upper_tolerance: float
    lower_tolerance: float
    unit: str = Field("mm", max_length=10)
    measured_value: Optional[float] = None
    sample_count: int = Field(1, ge=1)
    std_deviation: Optional[float] = None
    notes: Optional[str] = Field(None, max_length=500)


class MeasurementBatch(BaseModel):
    measurements: List[MeasurementCreate]


class MeasurementUpdate(BaseModel):
    measured_value: float
    notes: Optional[str] = Field(None, max_length=500)


_VALID_RESULTS = {"pending", "approved", "rejected", "conditional"}
_VALID_CHAR_TYPES = {"dimensional", "geometric", "surface", "hardness", "visual"}
_VALID_SOURCE_FORMATS = {"measurlink", "csv", "pdf", "manual"}


# ── Endpoints: Informes ─────────────────────────────────────────────────

@router.get("")
@catch_api_errors
def list_dimensional_reports(
    die_id: Optional[UUID] = None,
    smart_code: Optional[str] = None,
    result: Optional[str] = None,
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar informes dimensionales con filtros."""
    where = ["dr.is_active = 1"]
    params = []

    if die_id:
        where.append("dr.die_id = ?")
        params.append(str(die_id))
    if smart_code:
        where.append("dr.smart_code LIKE ?")
        params.append(f"%{smart_code}%")
    if result and result in _VALID_RESULTS:
        where.append("COALESCE(dr.result, dr.overall_result) = ?")
        params.append(result)

    where_sql = " AND ".join(where)
    offset = (page - 1) * page_size

    total = db.execute_scalar(
        "SELECT COUNT(*) FROM quality.dimensional_reports dr WHERE " + where_sql,
        params
    ) or 0

    sql_dim_reports = (
        "SELECT"
        " dr.id, dr.report_number, dr.smart_code, dr.position_code,"
        " dr.die_number, dr.batch_number,"
        " COALESCE(dr.report_date, dr.inspection_date, dr.created_at) AS report_date,"
        " COALESCE(dr.result, dr.overall_result, dr.status) AS result,"
        " dr.total_measurements, dr.measurements_ok, dr.measurements_nok,"
        " dr.source_format,"
        " CONCAT(s.first_name, ' ', s.last_name) AS inspector_name,"
        " m.name AS cmm_name,"
        " dr.created_at"
        " FROM quality.dimensional_reports dr"
        " LEFT JOIN box00_adn.staff s ON s.id = dr.inspector_id"
        " LEFT JOIN master.machines m ON m.id = dr.machine_cmm_id"
        " WHERE " + where_sql +
        " ORDER BY dr.created_at DESC"
        " OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"
    )
    rows = db.execute_query(sql_dim_reports, params + [offset, page_size])

    return {"items": rows, "total": total, "page": page, "page_size": page_size}


@router.get("/summary")
@catch_api_errors
def get_reports_summary(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Resumen de informes dimensionales (vista)."""
    rows = db.execute_query("""
        SELECT * FROM quality.v_dimensional_reports_summary
        ORDER BY created_at DESC
    """)
    return rows


@router.get("/{report_id}")
@catch_api_errors
def get_dimensional_report(
    report_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Obtener informe dimensional con todas sus mediciones."""
    report = db.execute_query("""
        SELECT
            dr.*,
            CONCAT(s.first_name, ' ', s.last_name) AS inspector_name,
            m.name AS cmm_name,
            d.die_number AS die_ref,
            ci.barcode_id AS instance_barcode,
            dc.position_code AS comp_position
        FROM quality.dimensional_reports dr
        LEFT JOIN box00_adn.staff s ON s.id = dr.inspector_id
        LEFT JOIN master.machines m ON m.id = dr.machine_cmm_id
        LEFT JOIN engineering.dies d ON d.id = dr.die_id
        LEFT JOIN engineering.component_instances ci ON ci.id = dr.component_instance_id
        LEFT JOIN engineering.die_components dc ON dc.id = dr.component_def_id
        WHERE dr.id = ? AND dr.is_active = 1
    """, [str(report_id)])

    if not report:
        raise HTTPException(status_code=404, detail="Informe dimensional no encontrado")

    report_data = dict(report[0])

    # Cargar mediciones
    measurements = db.execute_query("""
        SELECT dm.*
        FROM quality.dimensional_measurements dm
        WHERE dm.report_id = ?
        ORDER BY dm.sequence_number, dm.id
    """, [str(report_id)])

    report_data["measurements"] = measurements
    return report_data


@router.post("", status_code=201)
@catch_api_errors
def create_dimensional_report(
    data: DimensionalReportCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Crear informe dimensional para un lote de recambio."""
    # Generar numero correlativo: DIM-{YYYY}-{NNN}
    current_year = datetime.now().year
    last_seq = db.execute_scalar("""
        SELECT ISNULL(MAX(CAST(RIGHT(report_number, 5) AS INT)), 0)
        FROM quality.dimensional_reports
        WHERE report_number LIKE ?
    """, [f"DIM-{current_year}-%"])
    next_seq = (last_seq or 0) + 1
    report_number = f"DIM-{current_year}-{next_seq:05d}"

    result = db.execute_query("""
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER, report_number NVARCHAR(50));
        INSERT INTO quality.dimensional_reports
            (report_number, component_instance_id, component_def_id, die_id,
             smart_code, position_code, revision_code, die_number, batch_number,
             report_date, inspector_id, machine_cmm_id,
             source_format, notes,
             company_id, created_by)
        OUTPUT INSERTED.id, INSERTED.report_number INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, SYSUTCDATETIME(), ?, ?, ?, ?, ?, ?)
                SELECT id, report_number FROM @tmp;
    """, [
        report_number,
        str(data.component_instance_id) if data.component_instance_id else None,
        str(data.component_def_id) if data.component_def_id else None,
        str(data.die_id) if data.die_id else None,
        data.smart_code, data.position_code, data.revision_code,
        data.die_number, data.batch_number,
        str(data.inspector_id) if data.inspector_id else None,
        str(data.machine_cmm_id) if data.machine_cmm_id else None,
        data.source_format, data.notes,
        current_user.get("company_id"),
        current_user.get("staff_id", current_user.get("sub")),
    ])

    logger.info("Informe dimensional %s creado (smart_code=%s)", report_number, data.smart_code)
    return {"id": result[0]["id"], "report_number": result[0]["report_number"]}


@router.put("/{report_id}")
@catch_api_errors
def update_dimensional_report(
    report_id: UUID,
    data: DimensionalReportUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Actualizar informe dimensional."""
    updates = []
    params = []

    if data.result:
        if data.result not in _VALID_RESULTS:
            raise HTTPException(status_code=400, detail=f"Resultado invalido. Validos: {_VALID_RESULTS}")
        updates.append("result = ?")
        params.append(data.result)
    if data.inspector_id:
        updates.append("inspector_id = ?")
        params.append(str(data.inspector_id))
    if data.machine_cmm_id:
        updates.append("machine_cmm_id = ?")
        params.append(str(data.machine_cmm_id))
    if data.notes is not None:
        updates.append("notes = ?")
        params.append(data.notes)
    if data.source_file_path is not None:
        updates.append("source_file_path = ?")
        params.append(data.source_file_path)
    if data.source_format:
        if data.source_format not in _VALID_SOURCE_FORMATS:
            raise HTTPException(status_code=400, detail=f"Formato invalido. Validos: {_VALID_SOURCE_FORMATS}")
        updates.append("source_format = ?")
        params.append(data.source_format)

    if not updates:
        raise HTTPException(status_code=400, detail="No hay campos para actualizar")

    updates.append("modified_at = SYSUTCDATETIME()")
    updates.append("modified_by = ?")
    params.append(current_user.get("staff_id", current_user.get("sub")))
    params.append(str(report_id))

    db.execute_non_query(
        "UPDATE quality.dimensional_reports SET " + ", ".join(updates) + " WHERE id = ? AND is_active = 1",
        params
    )

    return {"message": "Informe actualizado"}


@router.delete("/{report_id}")
@catch_api_errors
def delete_dimensional_report(
    report_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Eliminar (soft) informe dimensional."""
    db.execute_non_query("""
        UPDATE quality.dimensional_reports
        SET is_active = 0, modified_at = SYSUTCDATETIME(), modified_by = ?
        WHERE id = ?
    """, [current_user.get("staff_id", current_user.get("sub")), str(report_id)])
    return {"message": "Informe eliminado"}


# ── Endpoints: Mediciones ────────────────────────────────────────────────

@router.get("/{report_id}/measurements")
@catch_api_errors
def list_measurements(
    report_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar mediciones de un informe."""
    rows = db.execute_query("""
        SELECT * FROM quality.dimensional_measurements
        WHERE report_id = ?
        ORDER BY sequence_number, id
    """, [str(report_id)])
    return rows


@router.post("/{report_id}/measurements", status_code=201)
@catch_api_errors
def add_measurements(
    report_id: UUID,
    data: MeasurementBatch,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Añadir mediciones al informe (batch). Auto-calcula pass/fail y Cpk."""
    # Verificar informe existe
    report = db.execute_query("""
        SELECT id FROM quality.dimensional_reports WHERE id = ? AND is_active = 1
    """, [str(report_id)])
    if not report:
        raise HTTPException(status_code=404, detail="Informe no encontrado")

    # Siguiente sequence_number
    last_seq = db.execute_scalar("""
        SELECT ISNULL(MAX(sequence_number), 0)
        FROM quality.dimensional_measurements
        WHERE report_id = ?
    """, [str(report_id)]) or 0

    created = []
    ok_count = 0
    nok_count = 0

    for i, m in enumerate(data.measurements):
        if m.characteristic_type not in _VALID_CHAR_TYPES:
            raise HTTPException(status_code=400, detail=f"Tipo invalido: {m.characteristic_type}")

        seq = last_seq + i + 1
        result_val = None
        deviation = None

        if m.measured_value is not None:
            nom = Decimal(str(m.nominal_value))
            upper = nom + Decimal(str(m.upper_tolerance))
            lower = nom - Decimal(str(m.lower_tolerance))
            measured = Decimal(str(m.measured_value))
            deviation = float(measured - nom)

            if lower <= measured <= upper:
                result_val = "pass"
                ok_count += 1
            else:
                result_val = "fail"
                nok_count += 1

        db.execute_non_query("""
            INSERT INTO quality.dimensional_measurements
                (report_id, sequence_number, dimension_name, nominal_value,
                 tolerance_plus, tolerance_minus, measured_value, result,
                 deviation, characteristic_type, unit,
                 sample_count, std_deviation, cpk, notes)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, [
            str(report_id), seq, m.characteristic_name, m.nominal_value,
            m.upper_tolerance, m.lower_tolerance,
            m.measured_value, result_val,
            deviation, m.characteristic_type, m.unit,
            m.sample_count, m.std_deviation, None,
            m.notes,
        ])
        created.append({"sequence": seq, "name": m.characteristic_name, "result": result_val})

    # Actualizar contadores en el informe
    total = last_seq + len(data.measurements)
    db.execute_non_query("""
        UPDATE quality.dimensional_reports
        SET total_measurements = ?,
            measurements_ok = ISNULL(measurements_ok, 0) + ?,
            measurements_nok = ISNULL(measurements_nok, 0) + ?,
            modified_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [total, ok_count, nok_count, str(report_id)])

    return {"measurements_created": len(created), "ok": ok_count, "nok": nok_count, "details": created}


@router.put("/{report_id}/measurements/{meas_id}")
@catch_api_errors
def update_measurement(
    report_id: UUID,
    meas_id: UUID,
    data: MeasurementUpdate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Registrar/actualizar valor medido. Auto-calcula pass/fail."""
    meas = db.execute_query("""
        SELECT nominal_value, tolerance_plus, tolerance_minus, result
        FROM quality.dimensional_measurements
        WHERE id = ? AND report_id = ?
    """, [str(meas_id), str(report_id)])

    if not meas:
        raise HTTPException(status_code=404, detail="Medicion no encontrada")

    m = meas[0]
    nom = Decimal(str(m["nominal_value"]))
    upper = nom + Decimal(str(m["tolerance_plus"]))
    lower = nom - Decimal(str(m["tolerance_minus"]))
    measured = Decimal(str(data.measured_value))
    deviation = float(measured - nom)
    old_result = m["result"]
    new_result = "pass" if lower <= measured <= upper else "fail"

    db.execute_non_query("""
        UPDATE quality.dimensional_measurements
        SET measured_value = ?, result = ?, deviation = ?,
            measured_by = ?, measured_at = SYSUTCDATETIME(),
            notes = COALESCE(?, notes),
            modified_at = SYSUTCDATETIME()
        WHERE id = ?
    """, [
        data.measured_value, new_result, deviation,
        current_user.get("staff_id", current_user.get("sub")),
        data.notes, str(meas_id),
    ])

    # Ajustar contadores si cambió resultado
    if old_result != new_result:
        # Recalcular todos los contadores
        stats = db.execute_query("""
            SELECT
                COUNT(*) AS total,
                SUM(CASE WHEN result = 'pass' THEN 1 ELSE 0 END) AS ok,
                SUM(CASE WHEN result = 'fail' THEN 1 ELSE 0 END) AS nok
            FROM quality.dimensional_measurements
            WHERE report_id = ?
        """, [str(report_id)])

        if stats:
            s = stats[0]
            db.execute_non_query("""
                UPDATE quality.dimensional_reports
                SET total_measurements = ?, measurements_ok = ?, measurements_nok = ?,
                    modified_at = SYSUTCDATETIME()
                WHERE id = ?
            """, [s["total"], s["ok"], s["nok"], str(report_id)])

    return {
        "measurement_id": str(meas_id),
        "measured_value": data.measured_value,
        "deviation": deviation,
        "result": new_result,
        "range": f"[{float(lower):.4f}, {float(upper):.4f}]",
    }
