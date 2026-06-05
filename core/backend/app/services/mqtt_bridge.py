"""
Servicio MQTT Bridge — PaverBD Sprint 2
Integración paho-mqtt para recepción de mensajes IoT/PLC/LED.

Topics suscritos:
  iot/+/heartbeat  → eventos de latido de dispositivos IoT
  iot/+/anomaly    → anomalías detectadas por dispositivos
  plc/+/state      → cambios de estado en PLCs
  led/+/ack        → confirmaciones de comandos LED

Diseño:
  - Clase MQTTBridge con ciclo de vida startup/shutdown compatible con FastAPI.
  - Reconexión automática con backoff exponencial.
  - Modo dry-run si MQTT_DISABLED=true (útil para tests y entornos sin broker).
  - Llama a sp_filter_iot_event por cada mensaje recibido.
"""

import json
import logging
import threading
import time
from typing import Optional

from app.config import settings
from app.database import db

logger = logging.getLogger(__name__)

# Importación condicional de paho-mqtt
try:
    import paho.mqtt.client as mqtt
    _PAHO_AVAILABLE = True
except ImportError:
    _PAHO_AVAILABLE = False
    logger.warning("paho-mqtt no instalado. MQTT Bridge funcionará solo en modo dry-run.")


# ── Configuración de reconexión ──────────────────────────────────────────────
_RECONNECT_DELAY_MIN = 2    # segundos mínimo entre intentos
_RECONNECT_DELAY_MAX = 60   # segundos máximo (backoff exponencial)
_KEEPALIVE = 60             # segundos keepalive MQTT


class MQTTBridge:
    """Puente MQTT para PaverBD.

    Gestiona la conexión al broker MQTT, suscripción a topics y enrutado
    de mensajes al stored procedure sp_filter_iot_event de la BD.

    Ciclo de vida:
        bridge = MQTTBridge()
        bridge.start()   # en startup de FastAPI
        ...
        bridge.stop()    # en shutdown de FastAPI
    """

    # Topics suscritos con QoS 1 (at least once)
    TOPICS = [
        ("iot/+/heartbeat", 1),
        ("iot/+/anomaly",   1),
        ("plc/+/state",     1),
        ("led/+/ack",       1),
    ]

    def __init__(self) -> None:
        self._client: Optional[object] = None  # paho.mqtt.client.Client
        self._thread: Optional[threading.Thread] = None
        self._running = False
        self._reconnect_delay = _RECONNECT_DELAY_MIN
        self._dry_run = getattr(settings, "MQTT_DISABLED", True)  # por defecto deshabilitado

        if self._dry_run:
            logger.info("MQTT Bridge en modo DRY-RUN (MQTT_DISABLED=true). Sin conexión real.")

    # ── Callbacks paho ────────────────────────────────────────────────────────

    def _on_connect(self, client, userdata, flags, rc):
        if rc == 0:
            logger.info("MQTT Bridge conectado al broker %s:%d",
                        settings.MQTT_BROKER_HOST, settings.MQTT_BROKER_PORT)
            self._reconnect_delay = _RECONNECT_DELAY_MIN
            # Suscribir a todos los topics
            for topic, qos in self.TOPICS:
                client.subscribe(topic, qos)
                logger.debug("MQTT suscrito: %s (QoS %d)", topic, qos)
        else:
            logger.error("MQTT Bridge: error de conexión, código rc=%d", rc)

    def _on_disconnect(self, client, userdata, rc):
        if rc != 0:
            logger.warning("MQTT Bridge desconectado inesperadamente (rc=%d). Reconectando en %ds…",
                           rc, self._reconnect_delay)

    def _on_message(self, client, userdata, msg):
        """Callback principal: procesa cada mensaje MQTT recibido."""
        topic: str = msg.topic
        try:
            payload_raw = msg.payload.decode("utf-8", errors="replace")
        except Exception:
            payload_raw = str(msg.payload)

        logger.debug("MQTT mensaje recibido: topic=%s payload=%s", topic, payload_raw[:200])

        # Parsear topic → device_id y event_type
        parts = topic.split("/")
        if len(parts) < 3:
            logger.warning("MQTT topic con formato inesperado: %s", topic)
            return

        topic_prefix = parts[0]     # iot | plc | led
        device_id = parts[1]        # ID del dispositivo
        event_type = parts[2]       # heartbeat | anomaly | state | ack

        # Parsear payload JSON
        try:
            payload_dict = json.loads(payload_raw)
        except json.JSONDecodeError:
            payload_dict = {"raw": payload_raw}

        self._route_event(
            topic=topic,
            topic_prefix=topic_prefix,
            device_id=device_id,
            event_type=event_type,
            payload=payload_dict,
            payload_raw=payload_raw,
        )

    # ── Enrutado de eventos ───────────────────────────────────────────────────

    def _route_event(
        self,
        topic: str,
        topic_prefix: str,
        device_id: str,
        event_type: str,
        payload: dict,
        payload_raw: str,
    ) -> None:
        """Enruta el evento al SP correspondiente según topic_prefix y event_type."""
        try:
            # Llamar a sp_filter_iot_event para todos los eventos IoT/PLC
            # El SP se encarga de filtrar, deduplicar y persistir
            results = db.execute_query(
                "EXEC iot.sp_filter_iot_event @topic=?, @device_id=?, @event_type=?, @payload=?",
                (topic, device_id, event_type, payload_raw),
            )
            if results:
                logger.debug("sp_filter_iot_event resultado: %s", results[0])

            # Procesamiento específico por tipo
            if topic_prefix == "led" and event_type == "ack":
                self._handle_led_ack(device_id, payload)
            elif topic_prefix == "plc" and event_type == "state":
                self._handle_plc_state(device_id, payload)

        except Exception as exc:
            logger.error(
                "Error procesando mensaje MQTT topic=%s device=%s: %s",
                topic, device_id, exc,
            )

    def _handle_led_ack(self, device_id: str, payload: dict) -> None:
        """Procesa confirmación de comando LED — actualiza estado en BD."""
        try:
            ack_status = payload.get("status", "ok")
            command_id = payload.get("command_id")
            db.execute_query(
                "EXEC visual_management.sp_process_led_ack @device_id=?, @command_id=?, @ack_status=?",
                (device_id, command_id, ack_status),
            )
        except Exception as exc:
            logger.warning("Error procesando LED ACK device=%s: %s", device_id, exc)

    def _handle_plc_state(self, device_id: str, payload: dict) -> None:
        """Procesa cambio de estado PLC — persistir en registro de estados."""
        try:
            state_code = payload.get("state", payload.get("state_code", "unknown"))
            machine_id = payload.get("machine_id", device_id)
            db.execute_query(
                "EXEC iot.sp_register_plc_state @device_id=?, @machine_id=?, @state_code=?",
                (device_id, machine_id, state_code),
            )
        except Exception as exc:
            logger.warning("Error registrando estado PLC device=%s: %s", device_id, exc)

    # ── Ciclo de vida ─────────────────────────────────────────────────────────

    def _run_loop(self) -> None:
        """Bucle principal del bridge en hilo separado con reconexión automática."""
        while self._running:
            try:
                if not _PAHO_AVAILABLE:
                    logger.debug("MQTT dry-run: simulando bucle activo")
                    time.sleep(5)
                    continue

                import paho.mqtt.client as mqtt

                client = mqtt.Client(client_id=f"paverbd-bridge-{id(self)}", clean_session=True)
                self._client = client

                client.on_connect = self._on_connect
                client.on_disconnect = self._on_disconnect
                client.on_message = self._on_message

                # Autenticación si está configurada
                mqtt_user = getattr(settings, "MQTT_USER", "")
                mqtt_pass = getattr(settings, "MQTT_PASS", "")
                if mqtt_user:
                    client.username_pw_set(mqtt_user, mqtt_pass)

                client.connect(
                    host=settings.MQTT_BROKER_HOST,
                    port=settings.MQTT_BROKER_PORT,
                    keepalive=_KEEPALIVE,
                )
                client.loop_forever()

                # Si loop_forever() retorna, es una desconexión controlada
                if not self._running:
                    break

            except Exception as exc:
                if not self._running:
                    break
                logger.warning(
                    "MQTT Bridge: error de conexión (%s). Reintentando en %ds…",
                    exc, self._reconnect_delay,
                )
                time.sleep(self._reconnect_delay)
                # Backoff exponencial con límite máximo
                self._reconnect_delay = min(self._reconnect_delay * 2, _RECONNECT_DELAY_MAX)

        logger.info("MQTT Bridge: bucle principal terminado.")

    def start(self) -> None:
        """Inicia el bridge MQTT en un hilo de fondo."""
        if self._dry_run:
            logger.info("MQTT Bridge no iniciado (modo dry-run).")
            return

        if not getattr(settings, "MQTT_BROKER_HOST", ""):
            logger.warning("MQTT_BROKER_HOST no configurado. MQTT Bridge no iniciado.")
            return

        self._running = True
        self._thread = threading.Thread(
            target=self._run_loop,
            name="mqtt-bridge",
            daemon=True,
        )
        self._thread.start()
        logger.info(
            "MQTT Bridge iniciado → %s:%d",
            settings.MQTT_BROKER_HOST,
            settings.MQTT_BROKER_PORT,
        )

    def stop(self) -> None:
        """Detiene el bridge MQTT de forma controlada."""
        self._running = False
        if self._client is not None:
            try:
                self._client.disconnect()
                self._client.loop_stop()
            except Exception as exc:
                logger.debug("MQTT stop: %s", exc)
        if self._thread and self._thread.is_alive():
            self._thread.join(timeout=5)
        logger.info("MQTT Bridge detenido.")

    def publish(self, topic: str, payload: dict, qos: int = 1) -> bool:
        """Publica un mensaje en el broker MQTT.

        Usado por los endpoints de visual_management para enviar comandos LED.
        Retorna True si se pudo publicar, False en caso de error o dry-run.
        """
        if self._dry_run:
            logger.debug("MQTT dry-run publish: topic=%s payload=%s", topic, payload)
            return True

        if self._client is None:
            logger.warning("MQTT publish: cliente no conectado, topic=%s", topic)
            return False

        try:
            payload_str = json.dumps(payload, ensure_ascii=False)
            result = self._client.publish(topic, payload_str, qos=qos)
            if result.rc != 0:
                logger.warning("MQTT publish error rc=%d topic=%s", result.rc, topic)
                return False
            logger.debug("MQTT publicado: topic=%s", topic)
            return True
        except Exception as exc:
            logger.error("MQTT publish excepción: %s", exc)
            return False


# Instancia global singleton del bridge
mqtt_bridge = MQTTBridge()
