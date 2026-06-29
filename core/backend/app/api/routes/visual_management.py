"""
Rutas API — Visual Management (LED Balizas)
Sprint 2 — PaverBD v233

Endpoints:
  GET  /visual/led-devices        → Lista balizas LED (filtro por machine_id/company_id)
  GET  /visual/led-states/{id}    → Estado actual de una baliza
  POST /visual/led-command        → Publica comando a baliza (BD + MQTT)
  GET  /visual/visual-status      → Vista consolidada v_visual_status

Stored Procedures usados:
  visual_management.sp_publish_led_command  (V254)
  visual_management.sp_set_led_for_machine  (V246)
"""
import json
import logging
from typing import Optional

from fastapi import APIRouter, Depends, Query, HTTPException
from app.database import Database, get_db
from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors
from app.schemas.visual_management import LEDCommandCreate, LEDCommandResponse
from app.services.mqtt_bridge import mqtt_bridge

logger = logging.getLogger(__name__)

router = APIRouter()


# ── GET /visual/led-devices ───────────────────────────────────────────────────

@router.get("/led-devices")
@catch_api_errors
def list_led_devices(
    machine_id: Optional[str] = Query(default=None, description="Filtrar por máquina"),
    company_id: Optional[str] = Query(default=None, description="Filtrar por empresa"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Lista todos los dispositivos LED (balizas) registrados.

    Filtra opcionalmente por machine_id y/o company_id.
    RLS aplicado automáticamente por SESSION_CONTEXT.
    """
    conditions = ["1=1"]
    params = []

    if machine_id:
        conditions.append("d.machine_id = ?")
        params.append(machine_id)

    if company_id:
        conditions.append("d.company_id = ?")
        params.append(company_id)

    where = " AND ".join(conditions)

    sql = f"""
        SELECT
            d.id,
            d.device_code,
            d.device_type,
            d.machine_id,
            d.department_id,
            d.company_id,
            d.location_label,
            d.ip_address,
            d.mqtt_topic,
            d.is_active,
            d.created_at,
            m.name AS machine_name
        FROM visual_management.led_devices d
        LEFT JOIN master.machines m ON m.id = d.machine_id
        WHERE {where}
        ORDER BY d.device_code ASC
    """
    return db.execute_query(sql, params if params else None)


# ── GET /visual/led-states/{device_id} ───────────────────────────────────────

@router.get("/led-states/{device_id}")
@catch_api_errors
def get_led_state(
    device_id: str,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Estado actual de una baliza LED: color, patrón, último comando, último ACK."""
    rows = db.execute_query(
        """
        SELECT
            d.id,
            d.device_code,
            d.device_type,
            d.machine_id,
            d.department_id,
            d.company_id,
            d.location_label,
            d.ip_address,
            d.is_active,
            d.mqtt_topic,
            d.created_at,
            m.name AS machine_name
        FROM visual_management.led_devices d
        LEFT JOIN master.machines m ON m.id = d.machine_id
        WHERE d.id = ?
        """,
        (device_id,),
    )
    if not rows:
        raise HTTPException(status_code=404, detail=f"Baliza LED '{device_id}' no encontrada")
    return rows[0]


# ── POST /visual/led-command ──────────────────────────────────────────────────

@router.post("/led-command", response_model=LEDCommandResponse)
@catch_api_errors
def publish_led_command(
    data: LEDCommandCreate,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Publica un comando de color/patrón a una baliza LED.

    Flujo:
      1. Llama a sp_publish_led_command (V254) para registrar el comando en BD.
      2. Obtiene el topic MQTT del dispositivo.
      3. Publica el mensaje vía MQTT Bridge al broker.
    """
    staff_id = current_user.get("staff_id", "SYSTEM")

    # 1. Registrar comando en BD via SP
    try:
        sp_result = db.execute_query(
            """
            EXEC visual_management.sp_publish_led_command
                @device_id = ?,
                @color     = ?,
                @pattern   = ?,
                @duration_ms = ?,
                @issued_by = ?
            """,
            (
                data.device_id,
                data.color,
                data.pattern,
                data.duration_ms,
                staff_id,
            ),
        )
    except Exception as exc:
        logger.error("sp_publish_led_command error device=%s: %s", data.device_id, exc)
        raise HTTPException(status_code=502, detail=f"Error al registrar comando LED en BD: {exc}")

    command_id = sp_result[0].get("command_id") if sp_result else None

    # 2. Obtener topic MQTT del dispositivo
    device_rows = db.execute_query(
        "SELECT mqtt_topic FROM visual_management.led_devices WHERE id = ?",
        (data.device_id,),
    )
    mqtt_topic = device_rows[0].get("mqtt_topic") if device_rows else f"led/{data.device_id}/command"

    # 3. Publicar en MQTT
    mqtt_payload = {
        "command_id": command_id,
        "color": data.color,
        "pattern": data.pattern,
        "duration_ms": data.duration_ms,
    }
    published = mqtt_bridge.publish(mqtt_topic, mqtt_payload)

    return LEDCommandResponse(
        command_id=str(command_id) if command_id else None,
        device_id=data.device_id,
        color=data.color,
        pattern=data.pattern,
        duration_ms=data.duration_ms,
        mqtt_published=published,
        message="Comando publicado correctamente" if published else "Comando registrado en BD (MQTT no disponible)",
    )


# ── GET /visual/visual-status ─────────────────────────────────────────────────

@router.get("/visual-status")
@catch_api_errors
def get_visual_status(
    company_id: Optional[str] = Query(default=None, description="Filtrar por empresa"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Estado consolidado de visual management desde v_visual_status.

    Incluye máquinas, balizas activas, colores actuales y estados de proceso.
    """
    conditions = ["1=1"]
    params = []

    if company_id:
        conditions.append("company_id = ?")
        params.append(company_id)

    where = " AND ".join(conditions)

    try:
        return db.execute_query(
            f"SELECT * FROM visual_management.v_visual_status WHERE {where} ORDER BY machine_name",
            params if params else None,
        )
    except Exception as exc:
        # La vista puede no existir aún en entornos de desarrollo
        logger.warning("v_visual_status no disponible: %s", exc)
        return []
