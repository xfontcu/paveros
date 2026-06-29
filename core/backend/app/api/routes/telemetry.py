"""Rutas API para Telemetría IoT y OEE por Máquina — PaverBD v27
Consume las tablas existentes: iot_heartbeats (mig 06), mes_signals (mig 15),
machine_oee_snapshots (mig 23). Vista: v_machine_telemetry_latest (mig 23).

Mig 30: Nexus Box + Telemetry Aggregation
  - Token management (L5): generar, rotar, revocar
  - OEE Dashboard: v_oee_dashboard, oee_shifts, daily_summaries, press_configs
  - Aggregator endpoint: auth por token, llama a sp_record_oee_shift
"""
import logging
import secrets
import hashlib
from typing import Optional, List
from uuid import UUID
from datetime import date, datetime, timedelta
from fastapi import APIRouter, HTTPException, Query, Depends, Header
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.api.dependencies import get_current_user, require_security_level, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()

# ── Pydantic models ──────────────────────────────────────────────

class OEESnapshotCreate(BaseModel):
    snapshot_date: date
    shift: Optional[str] = Field(None, description="morning | afternoon | night")
    planned_minutes: float = Field(480.0, ge=0)
    operating_minutes: float = Field(0, ge=0)
    downtime_minutes: float = Field(0, ge=0)
    idle_minutes: float = Field(0, ge=0)
    setup_minutes: float = Field(0, ge=0)
    ideal_cycle_sec: Optional[float] = None
    total_pieces: int = Field(0, ge=0)
    good_pieces: int = Field(0, ge=0)
    rejected_pieces: int = Field(0, ge=0)
    performance_pct: Optional[float] = Field(None, ge=0, le=100)
    notes: Optional[str] = None

VALID_SHIFTS = frozenset({'morning', 'afternoon', 'night'})
VALID_SIGNAL_TYPES = frozenset({'stroke', 'cycle_start', 'cycle_stop', 'alarm'})

# ── Telemetry Dashboard (global) ──────────────────────────────────

@router.get("/telemetry/dashboard")
@catch_api_errors
def telemetry_dashboard(
    category: Optional[str] = Query(None, description="Filtrar por categoría de máquina"),
    iot_only: bool = Query(False, description="Solo máquinas con IoT conectado"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Vista global: todas las máquinas con último estado de telemetría."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    sql = f"""
        SELECT machine_id, asset_code, machine_name, machine_category,
               machine_status, is_iot_connected, iot_device_id,
               target_oee_pct, target_availability_pct,
               last_heartbeat_at, last_device_status,
               last_spindle_power_kw, last_vibration_mm_s, last_temperature_c,
               last_coolant_pressure_bar, last_humidity_pct,
               last_is_anomaly, last_anomaly_type,
               minutes_since_heartbeat, effective_status,
               mtbf_hours, mttr_hours, total_hours_operated
        FROM maintenance.v_machine_telemetry_latest
        WHERE {rls_sql}
    """
    params = list(rls_params)

    if category:
        sql += " AND machine_category = ?"
        params.append(category)
    if iot_only:
        sql += " AND is_iot_connected = 1"

    sql += " ORDER BY effective_status, machine_name"
    return db.execute_query(sql, params)

# ── Machine-specific Telemetry ────────────────────────────────────

@router.get("/machines/{machine_id}/telemetry")
@catch_api_errors
def get_machine_telemetry(
    machine_id: UUID,
    limit: int = Query(100, ge=1, le=1000),
    hours: int = Query(24, ge=1, le=168, description="Ventana temporal en horas (max 7 días)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Últimos N heartbeats de una máquina (por iot_device_id)."""
    # Obtener iot_device_id
    machine = db.execute_query(
        "SELECT iot_device_id, name FROM master.machines WHERE id = ? AND is_active = 1",
        [str(machine_id)]
    )
    if not machine:
        raise HTTPException(404, "Máquina no encontrada")
    device_id = machine[0].get("iot_device_id")
    if not device_id:
        return {"machine_id": str(machine_id), "machine_name": machine[0]["name"],
                "message": "Máquina sin dispositivo IoT asignado", "heartbeats": []}

    heartbeats = db.execute_query(
        """SELECT TOP(?) id, device_id, heartbeat_at, device_status,
                  spindle_power_kw, vibration_mm_s, temperature_c,
                  coolant_pressure_bar, humidity_pct,
                  is_anomaly, anomaly_type, anomaly_detail
           FROM maintenance.iot_heartbeats
           WHERE device_id = ?
             AND heartbeat_at >= DATEADD(HOUR, -?, SYSDATETIME())
           AND {rls_sql}
           ORDER BY heartbeat_at DESC""",
        [limit, device_id, hours]
    )

    return {
        "machine_id": str(machine_id),
        "machine_name": machine[0]["name"],
        "device_id": device_id,
        "count": len(heartbeats),
        "heartbeats": heartbeats,
    }

@router.get("/machines/{machine_id}/telemetry/latest")
@catch_api_errors
def get_machine_telemetry_latest(
    machine_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Último heartbeat de una máquina + estado derivado."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    rows = db.execute_query(
        f"""SELECT machine_id, asset_code, machine_name, machine_category,
                  machine_status, is_iot_connected, iot_device_id,
                  target_oee_pct, target_availability_pct,
                  target_performance_pct, target_quality_pct,
                  last_heartbeat_at, last_device_status,
                  last_spindle_power_kw, last_vibration_mm_s, last_temperature_c,
                  last_coolant_pressure_bar, last_humidity_pct,
                  last_is_anomaly, last_anomaly_type,
                  minutes_since_heartbeat, effective_status,
                  mtbf_hours, mttr_hours, total_hours_operated
           FROM maintenance.v_machine_telemetry_latest
           WHERE machine_id = ? AND {rls_sql}""",
        [str(machine_id)] + list(rls_params)
    )
    if not rows:
        raise HTTPException(404, "Máquina no encontrada")
    return rows[0]

@router.get("/machines/{machine_id}/signals")
@catch_api_errors
def get_machine_signals(
    machine_id: UUID,
    signal_type: Optional[str] = Query(None, description="stroke | cycle_start | cycle_stop | alarm"),
    hours: int = Query(24, ge=1, le=168),
    limit: int = Query(200, ge=1, le=1000),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Señales OEE de una máquina (telemetry.oee_shifts por machine_id)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "os.")
    if signal_type and signal_type not in VALID_SIGNAL_TYPES:
        raise HTTPException(422, f"signal_type debe ser: {', '.join(sorted(VALID_SIGNAL_TYPES))}")

    # Verificar que la máquina existe
    machine = db.execute_query(
        "SELECT id FROM master.machines WHERE id = ? AND is_active = 1",
        [str(machine_id)]
    )
    if not machine:
        raise HTTPException(404, "Máquina no encontrada")

    # telemetry.oee_shifts indexed by machine_id; data_input_type maps to signal origin
    sql = f"""
        SELECT TOP(?) os.id, os.machine_id, os.shift_date, os.shift_number,
               os.data_input_type AS signal_type,
               os.total_strokes AS signal_value, os.recorded_at,
               os.uptime_minutes, os.downtime_minutes,
               os.total_parts_produced, os.good_parts, os.scrap_parts,
               os.oee_pct, os.availability_pct, os.performance_pct, os.quality_pct
        FROM telemetry.oee_shifts os
        WHERE os.machine_id = ? AND os.is_active = 1
          AND os.recorded_at >= DATEADD(HOUR, -?, SYSDATETIME())
          AND {rls_sql}
    """
    params = [limit, str(machine_id), hours] + list(rls_params)

    if signal_type:
        sql += " AND os.data_input_type = ?"
        params.append(signal_type)

    sql += " ORDER BY os.recorded_at DESC"
    return db.execute_query(sql, params)

# ── OEE por Máquina ───────────────────────────────────────────────

@router.get("/machines/{machine_id}/oee")
@catch_api_errors
def get_machine_oee(
    machine_id: UUID,
    start_date: Optional[date] = Query(None),
    end_date: Optional[date] = Query(None),
    limit: int = Query(30, ge=1, le=365),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""OEE snapshots de una máquina."""
    sql = f"""
        SELECT TOP(?) id, machine_id, snapshot_date, shift,
               planned_minutes, operating_minutes, downtime_minutes,
               idle_minutes, setup_minutes,
               ideal_cycle_sec, total_pieces, good_pieces, rejected_pieces,
               availability_pct, performance_pct, quality_pct, oee_pct,
               notes, created_at
        FROM maintenance.machine_oee_snapshots
        WHERE machine_id = ? AND is_active = 1
    AND {rls_sql}
    """
    params = [limit, str(machine_id)]

    if start_date:
        sql += " AND snapshot_date >= ?"
        params.append(start_date.isoformat())
    if end_date:
        sql += " AND snapshot_date <= ?"
        params.append(end_date.isoformat())

    sql += " ORDER BY snapshot_date DESC, shift"

    snapshots = db.execute_query(sql, params)

    # También devolver targets de la máquina
    machine = db.execute_query(
        """SELECT target_oee_pct, target_availability_pct,
                  target_performance_pct, target_quality_pct
           FROM master.machines WHERE id = ? AND is_active = 1""",
        [str(machine_id)]
    )

    return {
        "machine_id": str(machine_id),
        "targets": machine[0] if machine else None,
        "snapshots": snapshots,
    }

@router.post("/machines/{machine_id}/oee", status_code=201)
@catch_api_errors
def create_oee_snapshot(
    machine_id: UUID,
    data: OEESnapshotCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Registrar un snapshot OEE manual para una máquina."""
    if data.shift and data.shift not in VALID_SHIFTS:
        raise HTTPException(422, f"shift debe ser: {', '.join(sorted(VALID_SHIFTS))}")

    if data.good_pieces > data.total_pieces:
        raise HTTPException(422, "good_pieces no puede ser mayor que total_pieces")

    # Verificar máquina existe
    machine = db.execute_query(
        "SELECT id FROM master.machines WHERE id = ? AND is_active = 1",
        [str(machine_id)]
    )
    if not machine:
        raise HTTPException(404, "Máquina no encontrada")

    # Calcular oee_pct si tenemos performance
    availability = ((data.planned_minutes - data.downtime_minutes) / data.planned_minutes * 100
                     if data.planned_minutes > 0 else 0)
    quality = (data.good_pieces / data.total_pieces * 100
               if data.total_pieces > 0 else 100)
    oee = None
    if data.performance_pct is not None:
        oee = round(availability * data.performance_pct * quality / 10000, 2)

    new_id = db.execute_insert_returning_id(
        """INSERT INTO maintenance.machine_oee_snapshots
           (machine_id, snapshot_date, shift,
            planned_minutes, operating_minutes, downtime_minutes,
            idle_minutes, setup_minutes,
            ideal_cycle_sec, total_pieces, good_pieces, rejected_pieces,
            performance_pct, notes, company_id, created_by)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        [str(machine_id), data.snapshot_date.isoformat(), data.shift,
         data.planned_minutes, data.operating_minutes, data.downtime_minutes,
         data.idle_minutes, data.setup_minutes,
         data.ideal_cycle_sec, data.total_pieces, data.good_pieces, data.rejected_pieces,
         data.performance_pct, data.notes,
         current_user["company_id"], current_user["staff_id"]]
    )

    # Actualizar oee_pct calculado (la columna computed no cubre performance)
    if oee is not None:
        db.execute_non_query(
            "UPDATE maintenance.machine_oee_snapshots SET oee_pct = ? WHERE id = ?",
            [oee, new_id]
        )

    return {
        "id": new_id,
        "availability_pct": round(availability, 2),
        "performance_pct": data.performance_pct,
        "quality_pct": round(quality, 2),
        "oee_pct": oee,
        "message": "Snapshot OEE registrado",
    }

# ══════════════════════════════════════════════════════════════════════════════
# MIGRACIÓN 30: Nexus Box + Telemetry Aggregation
# ══════════════════════════════════════════════════════════════════════════════

# ── Pydantic models (Mig 30) ─────────────────────────────────────────────────

class TokenCreate(BaseModel):
    token_name: str = Field(..., min_length=3, max_length=100)
    service_name: str = Field("telemetry-aggregator", max_length=100)
    expires_days: int = Field(365, ge=1, le=3650)
    company_id: Optional[int] = Field(None, description="NULL = todas las empresas")

class TokenRotate(BaseModel):
    old_token_id: UUID
    new_token_name: Optional[str] = None
    expires_days: int = Field(365, ge=1, le=3650)

class OEEShiftRecord(BaseModel):
    machine_id: UUID
    shift_date: date
    shift_number: int = Field(..., ge=1, le=3)
    total_strokes: int = Field(..., ge=0)
    uptime_minutes: int = Field(..., ge=0)
    downtime_minutes: int = Field(..., ge=0)
    setup_minutes: int = Field(0, ge=0)
    shift_duration_minutes: int = Field(480, ge=0)
    total_parts_produced: Optional[int] = Field(None, ge=0)
    good_parts: Optional[int] = Field(None, ge=0)
    scrap_parts: Optional[int] = Field(None, ge=0)
    source_file_path: Optional[str] = None
    source_file_hash: Optional[str] = None
    data_input_type: str = Field("aggregator", pattern="^(aggregator|plc_file|manual|api)$")

# ── Aggregator Token Auth dependency ─────────────────────────────────────────

@catch_api_errors
async def validate_aggregator_token(
    x_aggregator_token: str = Header(..., description="Token del servicio aggregator"),
    db: Database = Depends(get_db),
):
    """Valida token del aggregator (SHA-256 hash match). Alternativa a JWT para servicios."""
    valid = db.execute_scalar(
        """SELECT id FROM telemetry.aggregator_tokens
           WHERE token_hash = HASHBYTES('SHA2_256', CAST(? AS VARCHAR(128)))
             AND is_active = 1 AND expires_at > GETDATE()""",
        [x_aggregator_token],
    )
    if not valid:
        raise HTTPException(status_code=401, detail="Token de aggregator inválido o expirado")

    db.execute_non_query(
        "UPDATE telemetry.aggregator_tokens SET last_used_at = GETDATE() WHERE id = ?",
        [str(valid)],
    )
    return {"token_id": str(valid), "authenticated": True}

# ══════════════════════════════════════════════════════════════════════════════
# TOKEN MANAGEMENT (L5 — Soberano)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/telemetry/tokens")
@catch_api_errors
def list_tokens(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Lista todos los tokens de aggregator (sin mostrar el hash)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    return db.execute_query(f"""
        SELECT id, token_name, service_name, company_id, permissions,
               issued_at, expires_at, last_used_at, is_active,
               CASE WHEN expires_at < GETDATE() THEN 'expired'
                    WHEN is_active = 0 THEN 'revoked'
                    ELSE 'active' END AS status
        FROM telemetry.aggregator_tokens
        WHERE {rls_sql}
        ORDER BY is_active DESC, expires_at DESC
    """, rls_params)

@router.post("/telemetry/tokens", status_code=201)
@catch_api_errors
def create_token(
    data: TokenCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Genera un nuevo token de aggregator. Devuelve el token en CLARO una sola vez."""
    # Generar token seguro (64 chars URL-safe)
    plaintext_token = secrets.token_urlsafe(48)
    expires_at = (datetime.now() + timedelta(days=data.expires_days)).strftime("%Y-%m-%d %H:%M:%S")

    new_id = db.execute_insert_returning_id(
        """INSERT INTO telemetry.aggregator_tokens
           (token_name, token_hash, service_name, company_id, expires_at, created_by)
           VALUES (?, HASHBYTES('SHA2_256', CAST(? AS VARCHAR(128))), ?, ?, ?, ?)""",
        [data.token_name, plaintext_token, data.service_name,
         current_user["company_id"], expires_at, current_user["staff_id"]],
    )

    logger.info("Token '%s' creado por %s (expira %s)", data.token_name, current_user["email"], expires_at)

    return {
        "id": new_id,
        "token_name": data.token_name,
        "plaintext_token": plaintext_token,
        "expires_at": expires_at,
        "WARNING": "Guarda este token ahora. NO se puede recuperar después.",
    }

@router.delete("/telemetry/tokens/{token_id}")
@catch_api_errors
def revoke_token(
    token_id: UUID,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Revoca (desactiva) un token de aggregator."""
    affected = db.execute_non_query(
        "UPDATE telemetry.aggregator_tokens SET is_active = 0 WHERE id = ?",
        [str(token_id)],
    )
    if not affected:
        raise HTTPException(404, "Token no encontrado")
    logger.info("Token %s revocado por %s", token_id, current_user["email"])
    return {"message": "Token revocado", "token_id": str(token_id)}

@router.post("/telemetry/tokens/rotate")
@catch_api_errors
def rotate_token(
    data: TokenRotate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(5)),
):
    """Rotación: crea token nuevo y revoca el antiguo atómicamente."""
    # Verificar que el token antiguo existe
    old = db.execute_query(
        "SELECT token_name, service_name, company_id FROM telemetry.aggregator_tokens WHERE id = ? AND is_active = 1",
        [str(data.old_token_id)],
    )
    if not old:
        raise HTTPException(404, "Token antiguo no encontrado o ya revocado")

    old_info = old[0]
    new_name = data.new_token_name or f"{old_info['token_name']}-rotated"
    plaintext_token = secrets.token_urlsafe(48)
    expires_at = (datetime.now() + timedelta(days=data.expires_days)).strftime("%Y-%m-%d %H:%M:%S")

    # Crear nuevo
    new_id = db.execute_insert_returning_id(
        """INSERT INTO telemetry.aggregator_tokens
           (token_name, token_hash, service_name, company_id, expires_at, created_by)
           VALUES (?, HASHBYTES('SHA2_256', CAST(? AS VARCHAR(128))), ?, ?, ?, ?)""",
        [new_name, plaintext_token, old_info["service_name"],
         old_info.get("company_id"), expires_at, current_user["staff_id"]],
    )

    # Revocar antiguo
    db.execute_non_query(
        "UPDATE telemetry.aggregator_tokens SET is_active = 0 WHERE id = ?",
        [str(data.old_token_id)],
    )

    logger.info("Token rotado: %s → %s por %s", data.old_token_id, new_id, current_user["email"])

    return {
        "old_token_id": str(data.old_token_id),
        "old_token_status": "revoked",
        "new_token_id": new_id,
        "new_token_name": new_name,
        "plaintext_token": plaintext_token,
        "expires_at": expires_at,
        "WARNING": "Guarda este token ahora. NO se puede recuperar después.",
    }

# ══════════════════════════════════════════════════════════════════════════════
# OEE DASHBOARD (Mig 30 — v_oee_dashboard + oee_shifts + daily_summaries)
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/telemetry/oee-dashboard")
@catch_api_errors
def oee_dashboard(
    shift_date: Optional[date] = Query(None, description="Fecha del turno (default: hoy)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Dashboard OEE: última info por prensa con estado y umbrales."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    target_date = shift_date or date.today()

    rows = db.execute_query(f"""
        SELECT machine_id, asset_code, machine_name, company_id,
               shift_date, shift_number, total_strokes,
               uptime_minutes, downtime_minutes,
               oee_pct, availability_pct, performance_pct, quality_pct,
               total_parts_produced, scrap_parts, machine_cost_eur,
               die_id, die_number, strokes_since_sharpen, sharpen_limit_strokes,
               die_sharpen_needed,
               oee_warning_pct, oee_critical_pct, oee_emergency_pct,
               oee_status, data_input_type, recorded_at
        FROM telemetry.v_oee_dashboard
        WHERE shift_date = ?
        AND {rls_sql}
        ORDER BY oee_status DESC, oee_pct ASC
    """, [target_date.isoformat()] + rls_params)

    # Resumen
    active = [r for r in rows if r.get("oee_pct") is not None]
    avg_oee = round(sum(r["oee_pct"] for r in active) / len(active), 1) if active else None

    return {
        "date": target_date.isoformat(),
        "total_presses": len(rows),
        "with_data": len(active),
        "avg_oee_pct": avg_oee,
        "alerts": len([r for r in rows if r.get("oee_status") in ("critical", "emergency")]),
        "die_sharpen_needed": len([r for r in rows if r.get("die_sharpen_needed") == 1]),
        "presses": rows,
    }

@router.get("/telemetry/oee-shifts")
@catch_api_errors
def list_oee_shifts(
    machine_id: Optional[UUID] = Query(None),
    start_date: Optional[date] = Query(None),
    end_date: Optional[date] = Query(None),
    limit: int = Query(100, ge=1, le=1000),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Lista OEE shifts con filtros por máquina y rango de fechas."""
    sql = f"""SELECT TOP(?) id, machine_id, company_id, die_id, manufacturing_order_id,
               shift_date, shift_number, total_strokes, target_strokes,
               shift_duration_minutes, uptime_minutes, downtime_minutes, setup_minutes,
               availability_pct, performance_pct, quality_pct, oee_pct,
               total_parts_produced, good_parts, scrap_parts,
               machine_cost_eur, die_strokes_synced,
               data_input_type, source_file_hash, recorded_at
        FROM telemetry.oee_shifts WHERE is_active = 1 AND {rls_sql}"""
    params: list = [limit] + list(rls_params)

    if machine_id:
        sql += " AND machine_id = ?"
        params.append(str(machine_id))
    if start_date:
        sql += " AND shift_date >= ?"
        params.append(start_date.isoformat())
    if end_date:
        sql += " AND shift_date <= ?"
        params.append(end_date.isoformat())

    sql += " ORDER BY shift_date DESC, shift_number DESC"
    return db.execute_query(sql, params)

@router.get("/telemetry/daily-summaries")
@catch_api_errors
def list_daily_summaries(
    machine_id: Optional[UUID] = Query(None),
    start_date: Optional[date] = Query(None),
    end_date: Optional[date] = Query(None),
    limit: int = Query(90, ge=1, le=365),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "")
    f"""Resúmenes diarios de OEE por máquina."""
    sql = f"""SELECT TOP(?) id, machine_id, company_id, summary_date,
               total_strokes, total_uptime_minutes, total_downtime_minutes,
               total_setup_minutes, shifts_worked,
               total_parts_produced, total_good_parts, total_scrap_parts,
               oee_daily_pct, availability_daily_pct, performance_daily_pct, quality_daily_pct,
               total_machine_cost_eur, dies_used_json, generated_at
        FROM telemetry.daily_summaries WHERE is_active = 1 AND {rls_sql}"""
    params: list = [limit] + list(rls_params)

    if machine_id:
        sql += " AND machine_id = ?"
        params.append(str(machine_id))
    if start_date:
        sql += " AND summary_date >= ?"
        params.append(start_date.isoformat())
    if end_date:
        sql += " AND summary_date <= ?"
        params.append(end_date.isoformat())

    sql += " ORDER BY summary_date DESC"
    return db.execute_query(sql, params)

@router.get("/telemetry/press-configs")
@catch_api_errors
def list_press_configs(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Configuraciones de prensas (umbrales OEE, velocidades, turnos)."""
    # RLS: company_id filter
    rls_sql, rls_params = rls_company_filter(current_user, "pc.")
    return db.execute_query(f"""
        SELECT pc.id, pc.machine_id, m.asset_code, m.name AS machine_name,
               pc.nominal_strokes_per_minute, pc.min_strokes_per_minute, pc.max_strokes_per_minute,
               pc.oee_warning_pct, pc.oee_critical_pct, pc.oee_emergency_pct,
               pc.data_input_type, pc.input_endpoint, pc.poll_interval_seconds,
               pc.shift_1_start, pc.shift_2_start, pc.shift_3_start,
               pc.shifts_per_day, pc.works_saturdays, pc.works_sundays,
               pc.buffer_minutes, pc.aggregate_interval_minutes, pc.ignore_simulation
        FROM telemetry.press_configurations pc
        JOIN master.machines m ON m.id = pc.machine_id
        WHERE pc.is_active = 1 AND {rls_sql}
        ORDER BY m.asset_code
    """, rls_params)

@router.put("/telemetry/press-configs/{config_id}")
@catch_api_errors
def update_press_config(
    config_id: UUID,
    oee_warning_pct: Optional[float] = Query(None, ge=0, le=100),
    oee_critical_pct: Optional[float] = Query(None, ge=0, le=100),
    oee_emergency_pct: Optional[float] = Query(None, ge=0, le=100),
    nominal_spm: Optional[int] = Query(None, ge=10, le=200),
    shifts_per_day: Optional[int] = Query(None, ge=1, le=3),
    data_input_type: Optional[str] = Query(None, pattern="^(aggregator|plc_file|manual|api)$"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Actualiza configuración de una prensa (L3+ supervisor)."""
    sets, params = [], []
    if oee_warning_pct is not None:
        sets.append("oee_warning_pct = ?"); params.append(oee_warning_pct)
    if oee_critical_pct is not None:
        sets.append("oee_critical_pct = ?"); params.append(oee_critical_pct)
    if oee_emergency_pct is not None:
        sets.append("oee_emergency_pct = ?"); params.append(oee_emergency_pct)
    if nominal_spm is not None:
        sets.append("nominal_strokes_per_minute = ?"); params.append(nominal_spm)
    if shifts_per_day is not None:
        sets.append("shifts_per_day = ?"); params.append(shifts_per_day)
    if data_input_type is not None:
        sets.append("data_input_type = ?"); params.append(data_input_type)

    if not sets:
        raise HTTPException(422, "No hay campos para actualizar")

    sets.append("modified_at = GETDATE()")
    params.append(str(config_id))

    db.execute_non_query(
        f"UPDATE telemetry.press_configurations SET {', '.join(sets)} WHERE id = ?",
        params,
    )
    return {"message": "Configuración actualizada", "config_id": str(config_id)}

# ══════════════════════════════════════════════════════════════════════════════
# AGGREGATOR ENDPOINT (auth por token, no JWT)
# ══════════════════════════════════════════════════════════════════════════════

@router.post("/telemetry/aggregator/record-shift", status_code=201)
@catch_api_errors
def aggregator_record_shift(
    data: OEEShiftRecord,
    db: Database = Depends(get_db),
    token_info: dict = Depends(validate_aggregator_token),
):
    """Endpoint para el Telemetry Aggregator: registra OEE turno via SP.
    Auth: Header X-Aggregator-Token (no JWT)."""
    # Obtener company_id de la máquina
    machine = db.execute_query(
        "SELECT company_id FROM master.machines WHERE id = ? AND is_active = 1",
        [str(data.machine_id)],
    )
    if not machine:
        raise HTTPException(404, f"Máquina {data.machine_id} no encontrada")

    company_id = machine[0]["company_id"]

    # Llamar al SP que hace todo: OEE calc + die strokes + alerts
    db.execute_non_query(
        """EXEC telemetry.sp_record_oee_shift
            @machine_id = ?, @company_id = ?,
            @shift_date = ?, @shift_number = ?,
            @total_strokes = ?,
            @uptime_minutes = ?, @downtime_minutes = ?,
            @setup_minutes = ?, @shift_duration_minutes = ?,
            @total_parts_produced = ?, @good_parts = ?, @scrap_parts = ?,
            @data_input_type = ?,
            @source_file_path = ?, @source_file_hash = ?,
            @recorded_by = ?""",
        [str(data.machine_id), company_id,
         data.shift_date.isoformat(), data.shift_number,
         data.total_strokes,
         data.uptime_minutes, data.downtime_minutes,
         data.setup_minutes, data.shift_duration_minutes,
         data.total_parts_produced, data.good_parts, data.scrap_parts,
         data.data_input_type,
         data.source_file_path, data.source_file_hash,
         f"aggregator-token:{token_info['token_id'][:8]}"],
    )

    # Leer el resultado
    result = db.execute_query(
        """SELECT oee_pct, availability_pct, performance_pct, quality_pct,
                  machine_cost_eur, die_strokes_synced
           FROM telemetry.oee_shifts
           WHERE machine_id = ? AND shift_date = ? AND shift_number = ?""",
        [str(data.machine_id), data.shift_date.isoformat(), data.shift_number],
    )

    return {
        "message": "OEE shift registrado via SP",
        "machine_id": str(data.machine_id),
        "shift_date": data.shift_date.isoformat(),
        "shift_number": data.shift_number,
        "result": result[0] if result else None,
    }

# ══════════════════════════════════════════════════════════════════════════════
# NEXUS BOX HEALTH
# ══════════════════════════════════════════════════════════════════════════════

@router.get("/telemetry/nexus-health")
@catch_api_errors
def nexus_box_health(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Estado de salud de todas las cajas Nexus (L3+ supervisor)."""
    rls_sql, rls_params = rls_company_filter(current_user)
    return db.execute_query(f"""
        SELECT box_id, box_code, box_name, scope_type, company_id,
               box_status, stats_events_24h, stats_last_event_at,
               parent_box_code, simulation_active,
               active_channels, pending_events
        FROM nexus.v_box_health
        WHERE {rls_sql}
        ORDER BY scope_type DESC, company_id
    """, rls_params or None)
