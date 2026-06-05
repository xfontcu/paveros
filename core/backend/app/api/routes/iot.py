"""Rutas API para IoT Heartbeat - PaverBD v27
Monitorizacion de dispositivos IoT con deteccion de anomalias.
Implementa la 'Ley del Latido': todo dispositivo debe enviar heartbeat cada 30s."""
import logging
from typing import Optional
from uuid import UUID
from fastapi import APIRouter, HTTPException, Query, Depends, Header, status
from pydantic import BaseModel, Field
from app.database import Database, get_db
from app.config import settings
from app.api.dependencies import get_current_user, rls_company_filter
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# -- Umbrales de anomalia por defecto ----------------------------------------
_ANOMALY_THRESHOLDS = {
    "vibration_mm_s": {"max": 10.0, "type": "high_vibration"},
    "temperature_c": {"max": 80.0, "type": "high_temperature"},
    "spindle_power_kw": {"max": 50.0, "type": "high_spindle_power"},
    "coolant_pressure_bar": {"max": 12.0, "type": "high_coolant_pressure"},
}


# -- Schemas ----------------------------------------------------------------

class HeartbeatCreate(BaseModel):
    """Datos del heartbeat enviado por un dispositivo IoT."""
    press_line_id: UUID
    device_id: str = Field(..., min_length=1, max_length=100)
    spindle_power_kw: Optional[float] = None
    vibration_mm_s: Optional[float] = None
    temperature_c: Optional[float] = None
    coolant_pressure_bar: Optional[float] = None
    humidity_pct: Optional[float] = None


# -- Auth helper para IoT (acepta API key O JWT) ----------------------------

@catch_api_errors
def _get_iot_api_key():
    """Retorna la clave IoT configurada, con fallback seguro."""
    return getattr(settings, "IOT_API_KEY", None)


@catch_api_errors
async def get_iot_or_user(
    x_iot_key: Optional[str] = Header(None, alias="X-IoT-Key"),
    db: Database = Depends(get_db),
):
    """Autenticacion dual: acepta header X-IoT-Key para M2M o delega a JWT.

    Para dispositivos IoT que envian heartbeat con API key, no se requiere JWT.
    Retorna un dict minimo con identificacion del origen.
    """
    iot_key = _get_iot_api_key()
    if x_iot_key and iot_key and x_iot_key == iot_key:
        return {"source": "iot_device", "staff_id": "IOT_SYSTEM", "security_level": 1}
    # Si no hay API key valida, se requiere JWT (se lanzara 401 si no hay token)
    return None


# -- Endpoints --------------------------------------------------------------

@router.post("/heartbeat", status_code=201)
@catch_api_errors
async def receive_heartbeat(
    data: HeartbeatCreate,
    x_iot_key: Optional[str] = Header(None, alias="X-IoT-Key"),
    db: Database = Depends(get_db),
):
    """Recibir heartbeat de dispositivo IoT.

    Autenticacion dual: acepta header X-IoT-Key para comunicacion M2M,
    o token JWT estandar. Detecta anomalias automaticamente si los valores
    exceden los umbrales definidos.
    """
    # Autenticacion: API key o JWT
    iot_key = _get_iot_api_key()
    authenticated = False
    auth_source = "unknown"

    if iot_key is None:
        # Sin API key configurada: rechazar heartbeats por seguridad
        logger.error("IOT_API_KEY no configurada. Heartbeat rechazado desde device_id=%s", data.device_id)
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="IOT_API_KEY no configurada. Heartbeat rechazado.",
        )

    if x_iot_key and x_iot_key == iot_key:
        authenticated = True
        auth_source = "iot_api_key"
    else:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Autenticacion IoT requerida: proporcione header X-IoT-Key valido o token JWT",
        )

    # Verificar que la linea de prensa existe
    press_line = db.execute_query(
        "SELECT id, company_id FROM engineering.press_lines WHERE id = ?",
        [str(data.press_line_id)]
    )
    if not press_line:
        raise HTTPException(status_code=404, detail="Linea de prensa no encontrada")

    # Deteccion de anomalias
    is_anomaly = 0
    anomaly_type = None
    anomaly_details = []

    payload = data.model_dump(exclude={"press_line_id", "device_id"})
    for field_name, threshold in _ANOMALY_THRESHOLDS.items():
        value = payload.get(field_name)
        if value is not None and value > threshold["max"]:
            is_anomaly = 1
            anomaly_details.append(f"{threshold['type']}:{value:.2f}>{threshold['max']}")

    if anomaly_details:
        anomaly_type = ";".join(anomaly_details)
        logger.warning(
            "Anomalia IoT detectada - device=%s, press_line=%s: %s",
            data.device_id, data.press_line_id, anomaly_type,
        )

    # Insertar heartbeat
    sql = """
        DECLARE @tmp TABLE (id UNIQUEIDENTIFIER);
        INSERT INTO maintenance.iot_heartbeats
            (press_line_id, device_id, heartbeat_at, device_status,
             spindle_power_kw, vibration_mm_s,
             temperature_c, coolant_pressure_bar, humidity_pct,
             is_anomaly, anomaly_type)
        OUTPUT INSERTED.id INTO @tmp
        VALUES (?, ?, SYSDATETIME(), 'online', ?, ?, ?, ?, ?, ?, ?)
                SELECT id FROM @tmp;
    """
    params = [
        str(data.press_line_id),
        data.device_id,
        data.spindle_power_kw,
        data.vibration_mm_s,
        data.temperature_c,
        data.coolant_pressure_bar,
        data.humidity_pct,
        is_anomaly,
        anomaly_type,
    ]
    result = db.execute_query(sql, params)

    response = {
        "id": result[0]["id"],
        "is_anomaly": bool(is_anomaly),
        "auth_source": auth_source,
    }
    if is_anomaly:
        response["anomaly_type"] = anomaly_type

    return response


@router.get("/status")
@catch_api_errors
def get_all_device_status(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Estado actual de todos los dispositivos IoT.

    Muestra ultimo heartbeat por dispositivo y marca aquellos sin heartbeat
    en los ultimos 30 segundos (Ley del Latido).
    """
    conditions = ["1=1"]
    params = []

    # RLS: filtrar por company_id a traves de press_lines
    rls_sql, rls_params = rls_company_filter(current_user, "pl.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    where = " AND ".join(conditions)

    sql = f"""
        WITH latest_heartbeat AS (
            SELECT h.press_line_id, h.device_id,
                   h.spindle_power_kw, h.vibration_mm_s, h.temperature_c,
                   h.coolant_pressure_bar, h.humidity_pct,
                   h.is_anomaly, h.anomaly_type, h.heartbeat_at,
                   ROW_NUMBER() OVER (
                       PARTITION BY h.press_line_id, h.device_id
                       ORDER BY h.heartbeat_at DESC
                   ) AS rn
            FROM maintenance.iot_heartbeats h
        )
        SELECT lh.press_line_id, lh.device_id,
               lh.spindle_power_kw, lh.vibration_mm_s, lh.temperature_c,
               lh.coolant_pressure_bar, lh.humidity_pct,
               lh.is_anomaly, lh.anomaly_type, lh.heartbeat_at,
               DATEDIFF(SECOND, lh.heartbeat_at, SYSDATETIME()) AS seconds_since_heartbeat,
               CASE WHEN DATEDIFF(SECOND, lh.heartbeat_at, SYSDATETIME()) > 30
                    THEN 1 ELSE 0 END AS heartbeat_missing,
               pl.name AS press_line_name
        FROM latest_heartbeat lh
        JOIN engineering.press_lines pl ON pl.id = lh.press_line_id
        WHERE lh.rn = 1 AND {where}
        ORDER BY heartbeat_missing DESC, lh.heartbeat_at DESC
    """
    return db.execute_query(sql, params)


@router.get("/status/{press_line_id}")
@catch_api_errors
def get_press_line_status(
    press_line_id: UUID,
    limit: int = Query(100, ge=1, le=1000),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Estado detallado de una linea de prensa: ultimos heartbeats e historial de anomalias."""
    press_line_id_str = str(press_line_id)

    # Verificar que la linea existe
    press_line = db.execute_query(
        "SELECT id, name FROM engineering.press_lines WHERE id = ?",
        [press_line_id_str]
    )
    if not press_line:
        raise HTTPException(status_code=404, detail="Linea de prensa no encontrada")

    # Ultimos heartbeats
    heartbeats = db.execute_query("""
        SELECT id, device_id, spindle_power_kw, vibration_mm_s, temperature_c,
               coolant_pressure_bar, humidity_pct, is_anomaly, anomaly_type, heartbeat_at
        FROM maintenance.iot_heartbeats
        WHERE press_line_id = ?
        ORDER BY heartbeat_at DESC
        OFFSET 0 ROWS FETCH NEXT ? ROWS ONLY
    """, [press_line_id_str, limit])

    # Resumen de anomalias recientes (ultimas 24h)
    anomaly_summary = db.execute_query("""
        SELECT anomaly_type, COUNT(*) AS count,
               MIN(heartbeat_at) AS first_occurrence,
               MAX(heartbeat_at) AS last_occurrence
        FROM maintenance.iot_heartbeats
        WHERE press_line_id = ? AND is_anomaly = 1
          AND heartbeat_at >= DATEADD(HOUR, -24, SYSDATETIME())
        GROUP BY anomaly_type
        ORDER BY count DESC
    """, [press_line_id_str])

    return {
        "press_line": press_line[0],
        "heartbeats": heartbeats,
        "anomaly_summary_24h": anomaly_summary,
    }


@router.get("/anomalies")
@catch_api_errors
def list_anomalies(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    press_line_id: Optional[UUID] = None,
    anomaly_type: Optional[str] = None,
    date_from: Optional[str] = None,
    date_to: Optional[str] = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Listar anomalias detectadas en dispositivos IoT (RLS por company_id)."""
    conditions = ["h.is_anomaly = 1"]
    params = []

    # RLS
    rls_sql, rls_params = rls_company_filter(current_user, "pl.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if press_line_id:
        conditions.append("h.press_line_id = ?")
        params.append(str(press_line_id))
    if anomaly_type:
        conditions.append("h.anomaly_type LIKE ?")
        params.append(f"%{anomaly_type}%")
    if date_from:
        conditions.append("h.heartbeat_at >= ?")
        params.append(date_from)
    if date_to:
        conditions.append("h.heartbeat_at <= ?")
        params.append(date_to)

    where = " AND ".join(conditions)
    offset = (page - 1) * page_size

    sql = f"""
        SELECT h.id, h.press_line_id, h.device_id, h.anomaly_type,
               h.spindle_power_kw, h.vibration_mm_s, h.temperature_c,
               h.coolant_pressure_bar, h.humidity_pct, h.heartbeat_at,
               pl.name AS press_line_name
        FROM maintenance.iot_heartbeats h
        JOIN engineering.press_lines pl ON pl.id = h.press_line_id
        WHERE {where}
        ORDER BY h.heartbeat_at DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """
    params.extend([offset, page_size])
    return db.execute_query(sql, params)


@router.get("/heartbeat-gaps")
@catch_api_errors
def detect_heartbeat_gaps(
    press_line_id: Optional[UUID] = None,
    hours_back: int = Query(24, ge=1, le=168, description="Ventana de busqueda en horas"),
    min_gap_seconds: int = Query(30, ge=10, le=600, description="Gap minimo a reportar (segundos)"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Detectar huecos de heartbeat superiores a 30 segundos (Ley del Latido).

    Analiza la secuencia de heartbeats y reporta intervalos donde no se
    recibio senal, indicando duracion y linea de prensa afectada.
    """
    conditions = ["1=1"]
    params = []

    # RLS
    rls_sql, rls_params = rls_company_filter(current_user, "pl.")
    conditions.append(rls_sql)
    params.extend(rls_params)

    if press_line_id:
        conditions.append("h.press_line_id = ?")
        params.append(str(press_line_id))

    where = " AND ".join(conditions)

    # Detectar gaps usando LAG() para comparar heartbeats consecutivos
    sql = f"""
        WITH ordered_beats AS (
            SELECT h.press_line_id, h.device_id, h.heartbeat_at,
                   LAG(h.heartbeat_at) OVER (
                       PARTITION BY h.press_line_id, h.device_id
                       ORDER BY h.heartbeat_at
                   ) AS prev_heartbeat_at
            FROM maintenance.iot_heartbeats h
            JOIN engineering.press_lines pl ON pl.id = h.press_line_id
            WHERE h.heartbeat_at >= DATEADD(HOUR, -?, SYSDATETIME())
              AND {where}
        )
        SELECT ob.press_line_id, ob.device_id,
               ob.prev_heartbeat_at AS gap_start,
               ob.heartbeat_at AS gap_end,
               DATEDIFF(SECOND, ob.prev_heartbeat_at, ob.heartbeat_at) AS gap_duration_seconds,
               pl.name AS press_line_name
        FROM ordered_beats ob
        JOIN engineering.press_lines pl ON pl.id = ob.press_line_id
        WHERE ob.prev_heartbeat_at IS NOT NULL
          AND DATEDIFF(SECOND, ob.prev_heartbeat_at, ob.heartbeat_at) > ?
        ORDER BY gap_duration_seconds DESC
    """
    # hours_back va primero (antes del WHERE inyectado)
    final_params = [hours_back] + params + [min_gap_seconds]

    gaps = db.execute_query(sql, final_params)

    logger.info(
        "Ley del Latido: %d gaps detectados (>%ds, ultimas %dh)",
        len(gaps), min_gap_seconds, hours_back,
    )

    return {
        "total_gaps": len(gaps),
        "min_gap_seconds": min_gap_seconds,
        "hours_analyzed": hours_back,
        "gaps": gaps,
    }
