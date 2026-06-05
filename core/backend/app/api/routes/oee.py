"""Rutas API para OEE (Overall Equipment Effectiveness) - PaverBD v27
Sistema Concilio: Calculo y seguimiento de disponibilidad, rendimiento y calidad
a partir de sesiones de tiempo de fabricacion."""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, status, Depends, Query
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, require_permission, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# -- Schemas de request ----------------------------------------------------------

class OEESnapshotCreate(BaseModel):
    """Datos para crear/calcular un snapshot OEE."""
    press_line_id: UUID
    snapshot_date: str = Field(..., description="Fecha del snapshot: YYYY-MM-DD")
    shift: str = Field(..., description="Turno: morning, afternoon, night")
    planned_minutes: Optional[float] = None
    good_parts: Optional[int] = None
    total_parts: Optional[int] = None
    ideal_cycle_seconds: Optional[float] = None

class OEECalculateRequest(BaseModel):
    """Parametros para calculo OEE desde sesiones de tiempo."""
    press_line_id: UUID
    date: str = Field(..., description="Fecha: YYYY-MM-DD")
    shift: str = Field(..., description="Turno: morning, afternoon, night")

# -- Constantes ------------------------------------------------------------------

_VALID_SHIFTS = {"morning", "afternoon", "night"}
_SHIFT_MINUTES = 480

# -- Endpoints: Root & Snapshots -------------------------------------------------

@router.get("/")
@catch_api_errors
def oee_overview(
    days: int = Query(30, ge=1, le=365),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Resumen OEE general: promedios ultimos N dias."""
    conditions = ["1=1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    conditions.append("s.snapshot_date >= DATEADD(DAY, ?, CAST(SYSDATETIME() AS DATE))")
    params.append(-days)
    where = " AND ".join(conditions)
    sql = f"""
        SELECT
            COUNT(*) AS snapshot_count,
            ROUND(AVG(s.oee_pct), 2) AS avg_oee,
            ROUND(AVG(s.availability_pct), 2) AS avg_availability,
            ROUND(AVG(s.performance_pct), 2) AS avg_performance,
            ROUND(AVG(s.quality_pct), 2) AS avg_quality,
            ROUND(MIN(s.oee_pct), 2) AS min_oee,
            ROUND(MAX(s.oee_pct), 2) AS max_oee
        FROM maintenance.oee_snapshots s
        WHERE {where}
    """
    result = db.execute_query(sql, params)
    return result[0] if result else {}

@router.get("/snapshots")
@catch_api_errors
def list_oee_snapshots(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    press_line_id: Optional[UUID] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    shift: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar snapshots OEE con filtros y paginacion (RLS por company_id)."""
    conditions = ["1=1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if press_line_id:
        conditions.append("s.press_line_id = ?")
        params.append(str(press_line_id))
    if date_from:
        conditions.append("s.snapshot_date >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("s.snapshot_date <= ?")
        params.append(date_to)
    if shift:
        conditions.append("s.shift = ?")
        params.append(shift)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT s.id, s.press_line_id, s.snapshot_date, s.shift,
               s.availability_pct, s.performance_pct, s.quality_pct, s.oee_pct,
               s.planned_minutes, s.run_minutes,
               s.breakdown_minutes, s.good_parts, s.total_parts,
               s.created_at,
               pl.name AS press_line_name
        FROM maintenance.oee_snapshots s
        JOIN engineering.press_lines pl ON pl.id = s.press_line_id
        WHERE {where}
        ORDER BY s.snapshot_date DESC, s.shift
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])

    count_sql = f"""
        SELECT COUNT(*) FROM maintenance.oee_snapshots s
        JOIN engineering.press_lines pl ON pl.id = s.press_line_id
        WHERE {where}
    """
    count_params = params[:-2]
    total = db.execute_scalar(count_sql, count_params) or 0
    items = db.execute_query(sql, params)

    return {"items": items, "total": total, "page": page, "page_size": page_size}

@router.get("/snapshots/{snapshot_id}")
@catch_api_errors
def get_oee_snapshot(
    snapshot_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    f"""Detalle de un snapshot OEE."""
    sql = f"""
        SELECT s.*, pl.name AS press_line_name,
               CONCAT(st.first_name, ' ', st.last_name) AS created_by_name
        FROM maintenance.oee_snapshots s
        JOIN engineering.press_lines pl ON pl.id = s.press_line_id
        LEFT JOIN box00_adn.staff st ON st.id = s.created_by
        WHERE s.id = ?
    AND {rls_sql}
    """
    result = db.execute_query(sql, [str(snapshot_id)] + rls_params)
    if not result:
        raise HTTPException(status_code=404, detail="Snapshot OEE no encontrado")
    return result[0]

@router.post("/snapshots", status_code=201)
@catch_api_errors
def create_oee_snapshot(
    data: OEESnapshotCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Crear snapshot OEE."""
    if data.shift not in _VALID_SHIFTS:
        raise HTTPException(
            status_code=400,
            detail=f"Turno invalido: '{data.shift}'. Validos: {', '.join(sorted(_VALID_SHIFTS))}"
        )

    pl = db.execute_query(
        "SELECT id, name FROM engineering.press_lines WHERE id = ? AND is_active = 1",
        [str(data.press_line_id)]
    )
    if not pl:
        raise HTTPException(status_code=404, detail="Linea de prensa no encontrada")

    existing = db.execute_scalar("""
        SELECT COUNT(*) FROM maintenance.oee_snapshots
        WHERE press_line_id = ? AND snapshot_date = ? AND shift = ?
    """, [str(data.press_line_id), data.snapshot_date, data.shift])
    if existing and existing > 0:
        raise HTTPException(status_code=409, detail="Ya existe un snapshot para esta linea/fecha/turno")

    oee_data = _calculate_oee_from_sessions(db, str(data.press_line_id), data.snapshot_date, data.shift)

    planned_minutes = data.planned_minutes or _SHIFT_MINUTES
    run_minutes = oee_data["production_minutes"]
    downtime = oee_data["breakdown_minutes"] + oee_data["setup_minutes"]

    availability_pct = ((planned_minutes - downtime) / planned_minutes * 100) if planned_minutes > 0 else 0
    availability_pct = max(0, min(100, availability_pct))

    if data.total_parts and data.ideal_cycle_seconds:
        ideal_output = (run_minutes * 60) / data.ideal_cycle_seconds if run_minutes > 0 else 0
        performance_pct = (data.total_parts / ideal_output * 100) if ideal_output > 0 else 0
    else:
        available_time = planned_minutes - downtime
        performance_pct = (run_minutes / available_time * 100) if available_time > 0 else 0
    performance_pct = max(0, min(100, performance_pct))

    good_parts = data.good_parts or 0
    total_parts = data.total_parts or 0
    quality_pct = (good_parts / total_parts * 100) if total_parts > 0 else 100

    oee_pct = (availability_pct * performance_pct * quality_pct) / 10000

    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.oee_snapshots
            (company_id, press_line_id, snapshot_date, shift,
             availability_pct, performance_pct, quality_pct, oee_pct,
             planned_minutes, run_minutes,
             setup_minutes, idle_minutes, breakdown_minutes,
             good_parts, total_parts, ideal_cycle_seconds, created_by)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        current_user["company_id"],
        str(data.press_line_id), data.snapshot_date, data.shift,
        round(availability_pct, 2), round(performance_pct, 2), round(quality_pct, 2), round(oee_pct, 2),
        planned_minutes, run_minutes,
        oee_data["setup_minutes"], oee_data["idle_minutes"], oee_data["breakdown_minutes"],
        good_parts, total_parts, data.ideal_cycle_seconds, current_user["staff_id"],
    ]
    result = db.execute_query(sql, params)

    return {
        "id": result[0]["id"],
        "oee_pct": round(oee_pct, 2),
        "availability_pct": round(availability_pct, 2),
        "performance_pct": round(performance_pct, 2),
        "quality_pct": round(quality_pct, 2),
    }

# -- Endpoints: Analisis y tendencias -------------------------------------------

@router.get("/by-press-line")
@catch_api_errors
def oee_by_press_line(
    days: int = Query(30, ge=1, le=365, description="Ultimos N dias"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Resumen OEE agrupado por linea de prensa (ultimos N dias)."""
    conditions = ["1=1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    conditions.append("s.snapshot_date >= DATEADD(DAY, ?, CAST(SYSDATETIME() AS DATE))")
    params.append(-days)

    where = " AND ".join(conditions)

    sql = f"""
        SELECT pl.id AS press_line_id, pl.name AS press_line_name,
               COUNT(*) AS snapshot_count,
               ROUND(AVG(s.oee_pct), 2) AS avg_oee,
               ROUND(AVG(s.availability_pct), 2) AS avg_availability,
               ROUND(AVG(s.performance_pct), 2) AS avg_performance,
               ROUND(AVG(s.quality_pct), 2) AS avg_quality,
               ROUND(MIN(s.oee_pct), 2) AS min_oee,
               ROUND(MAX(s.oee_pct), 2) AS max_oee
        FROM maintenance.oee_snapshots s
        JOIN engineering.press_lines pl ON pl.id = s.press_line_id
        WHERE {where}
        GROUP BY pl.id, pl.name
        ORDER BY avg_oee DESC
    """
    return db.execute_query(sql, params)

@router.get("/trends")
@catch_api_errors
def oee_trends(
    press_line_id: Optional[UUID] = None,
    months: int = Query(3, ge=1, le=24, description="Ultimos N meses"),
    group_by: str = Query("daily", description="Agrupacion: daily, weekly"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Tendencias OEE en el tiempo para graficos."""
    conditions = ["1=1"]
    params = []

    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "s.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    conditions.append("s.snapshot_date >= DATEADD(MONTH, ?, CAST(SYSDATETIME() AS DATE))")
    params.append(-months)

    if press_line_id:
        conditions.append("s.press_line_id = ?")
        params.append(str(press_line_id))

    where = " AND ".join(conditions)

    if group_by == "weekly":
        date_expr = "DATEADD(WEEK, DATEDIFF(WEEK, 0, s.snapshot_date), 0)"
        date_alias = "week_start"
    else:
        date_expr = "s.snapshot_date"
        date_alias = "date"

    sql = f"""
        SELECT {date_expr} AS {date_alias},
               ROUND(AVG(s.oee_pct), 2) AS avg_oee,
               ROUND(AVG(s.availability_pct), 2) AS avg_availability,
               ROUND(AVG(s.performance_pct), 2) AS avg_performance,
               ROUND(AVG(s.quality_pct), 2) AS avg_quality,
               COUNT(*) AS data_points
        FROM maintenance.oee_snapshots s
        JOIN engineering.press_lines pl ON pl.id = s.press_line_id
        WHERE {where}
        GROUP BY {date_expr}
        ORDER BY {date_expr}
    """
    return db.execute_query(sql, params)

# -- Endpoint: Calculo OEE desde sesiones ----------------------------------------

@router.post("/calculate-from-sessions")
@catch_api_errors
def calculate_oee_from_sessions_endpoint(
    data: OEECalculateRequest,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Calcular OEE desde datos de sesiones de tiempo (sin persistir snapshot)."""
    if data.shift not in _VALID_SHIFTS:
        raise HTTPException(
            status_code=400,
            detail=f"Turno invalido: '{data.shift}'. Validos: {', '.join(sorted(_VALID_SHIFTS))}"
        )

    session_data = _calculate_oee_from_sessions(db, str(data.press_line_id), data.date, data.shift)

    planned_minutes = _SHIFT_MINUTES
    downtime = session_data["breakdown_minutes"] + session_data["setup_minutes"]
    actual_prod = session_data["production_minutes"]

    availability = ((planned_minutes - downtime) / planned_minutes * 100) if planned_minutes > 0 else 0
    availability = max(0, min(100, availability))

    available_time = planned_minutes - downtime
    performance = (actual_prod / available_time * 100) if available_time > 0 else 0
    performance = max(0, min(100, performance))

    quality = 100.0
    oee = (availability * performance * quality) / 10000

    return {
        "press_line_id": str(data.press_line_id),
        "date": data.date,
        "shift": data.shift,
        "planned_minutes": planned_minutes,
        "session_breakdown": session_data,
        "availability_pct": round(availability, 2),
        "performance_pct": round(performance, 2),
        "quality_pct": round(quality, 2),
        "oee_pct": round(oee, 2),
    }

# -- Funcion interna de calculo --------------------------------------------------

@catch_api_errors
def _calculate_oee_from_sessions(
    db: Database,
    press_line_id: str,
    date: str,
    shift: str,
) -> dict:
    """Agrega minutos por tipo de sesion desde of_time_sessions."""
    sessions = db.execute_query("""
        SELECT ts.session_type,
               ISNULL(SUM(DATEDIFF(MINUTE, ts.started_at, ISNULL(ts.ended_at, SYSDATETIME()))), 0) AS total_minutes
        FROM maintenance.of_time_sessions ts
        JOIN maintenance.manufacturing_orders o ON o.id = ts.of_id
        WHERE o.press_line_id = ?
          AND CAST(ts.started_at AS DATE) = ?
        GROUP BY ts.session_type
    """, [press_line_id, date])

    result = {
        "setup_minutes": 0,
        "production_minutes": 0,
        "idle_minutes": 0,
        "breakdown_minutes": 0,
        "quality_check_minutes": 0,
        "changeover_minutes": 0,
        "total_tracked_minutes": 0,
    }

    for row in sessions:
        session_type = row["session_type"]
        minutes = float(row["total_minutes"])
        key = f"{session_type}_minutes"
        if key in result:
            result[key] = minutes
        result["total_tracked_minutes"] += minutes

    return result
