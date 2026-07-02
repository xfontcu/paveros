"""
═══════════════════════════════════════════════════════════════════════
 ALERT MANAGER — GAP 4 Operacional
 PaverBD — Grupo Paver
 2026-06-30

 Reglas implementadas (ADR Panel 47 expertos):
   R1: CPU > 80%          → CRITICAL → email alertas-paveros@
   R2: Memoria > 85%      → CRITICAL → email alertas-paveros@
   R3: Latencia p99 > 5s  → CRITICAL → email alertas-paveros@
   R4: RLS fail-closed     → CRITICAL → email alertas-paveros@ (inmediato)

 Pipeline:
   1. health_monitor_loop recopila métricas
   2. AlertManager.evaluate(metrics) evalúa reglas
   3. Si dispara: registra en maintenance.alert_log
   4. Si no hay alerta activa reciente (cooldown 15min): envía email
   5. NotificationService.notify_critical_alert() → SMTP → alertas-paveros@

 Diseño:
   - Sin dependencias externas (usa smtplib stdlib + NotificationService existente)
   - Cooldown 15 min por regla para evitar tormentas de alertas
   - Auto-resolución al bajar del umbral
   - Triple verificación: disparo → log BD → email → confirmación
═══════════════════════════════════════════════════════════════════════
"""

import logging
import time
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from typing import Optional

logger = logging.getLogger("app.services.alert_manager")

# ─── Constantes ────────────────────────────────────────────────────────────
ALERT_COOLDOWN_SECONDS = 900   # 15 min entre alertas del mismo tipo
RLS_COOLDOWN_SECONDS = 60      # RLS fail-closed: cooldown corto (60s), es crítico

# Email operacional destino
ALERT_EMAIL_OPERATIONAL = "alertas-paveros@paver.es"


# ─── Reglas de alerta ──────────────────────────────────────────────────────
@dataclass
class AlertRule:
    name: str
    metric_key: str        # clave en el dict de métricas
    threshold: float
    severity: str          # INFO | WARNING | CRITICAL
    message_template: str  # {value} y {threshold} serán reemplazados
    cooldown_seconds: int = ALERT_COOLDOWN_SECONDS


ALERT_RULES: list[AlertRule] = [
    AlertRule(
        name="cpu_high",
        metric_key="cpu_percent",
        threshold=80.0,
        severity="CRITICAL",
        message_template="CPU al {value:.1f}% supera el umbral de {threshold:.0f}%.",
    ),
    AlertRule(
        name="memory_high",
        metric_key="memory_percent",
        threshold=85.0,
        severity="CRITICAL",
        message_template="Memoria al {value:.1f}% supera el umbral de {threshold:.0f}%.",
    ),
    AlertRule(
        name="latency_high",
        metric_key="latency_p99_ms",
        threshold=5000.0,
        severity="CRITICAL",
        message_template="Latencia p99 = {value:.0f}ms supera el umbral de {threshold:.0f}ms (5s).",
    ),
    AlertRule(
        name="rls_fail_closed",
        metric_key="rls_fail_closed_violated",
        threshold=1.0,
        severity="CRITICAL",
        message_template="RLS fail-closed VIOLADO: {value:.0f} violaciones detectadas. ACCIÓN INMEDIATA.",
        cooldown_seconds=RLS_COOLDOWN_SECONDS,
    ),
]


# ─── Estado de alertas (en memoria, por proceso) ────────────────────────────
@dataclass
class AlertState:
    """Estado interno de una regla de alerta."""
    last_fired_at: Optional[float] = None    # epoch seconds
    is_active: bool = False
    consecutive_triggers: int = 0
    total_fired: int = 0


class AlertManager:
    """
    Evaluador de reglas de alerta + disparador email + registro BD.

    Uso:
        manager = AlertManager()
        await manager.evaluate(metrics, pool)
    """

    def __init__(self) -> None:
        # Estado por regla
        self._states: dict[str, AlertState] = {
            rule.name: AlertState() for rule in ALERT_RULES
        }
        self._notification_service = None  # lazy init

    def _get_notification_service(self):
        if self._notification_service is None:
            try:
                from app.services.notification_service import NotificationService
                self._notification_service = NotificationService()
            except Exception as exc:
                logger.warning("AlertManager: no se pudo cargar NotificationService: %s", exc)
        return self._notification_service

    def _get_recipients(self) -> list[str]:
        """Construye la lista de destinatarios desde config + email operacional fijo."""
        recipients = [ALERT_EMAIL_OPERATIONAL]
        try:
            from app.config import settings
            extra = getattr(settings, "ALERT_RECIPIENTS", "")
            if extra:
                for addr in extra.split(","):
                    addr = addr.strip()
                    if addr and addr not in recipients:
                        recipients.append(addr)
        except Exception:
            pass
        return recipients

    async def evaluate(self, metrics: dict, pool=None) -> list[dict]:
        """
        Evalúa todas las reglas contra las métricas entregadas.

        Args:
            metrics: dict con claves como cpu_percent, memory_percent, latency_p99_ms,
                     rls_fail_closed_violated.
            pool: pool de conexiones BD (para registrar en alert_log).

        Returns:
            Lista de alertas disparadas en esta evaluación.
        """
        fired = []
        now = time.time()

        for rule in ALERT_RULES:
            value = metrics.get(rule.metric_key)
            if value is None:
                continue

            state = self._states[rule.name]
            triggered = float(value) >= rule.threshold

            if triggered:
                state.consecutive_triggers += 1
                in_cooldown = (
                    state.last_fired_at is not None
                    and (now - state.last_fired_at) < rule.cooldown_seconds
                )
                if not in_cooldown:
                    # Disparar alerta
                    msg = rule.message_template.format(
                        value=float(value), threshold=rule.threshold
                    )
                    alert = {
                        "rule_name": rule.name,
                        "severity": rule.severity,
                        "metric_name": rule.metric_key,
                        "metric_value": float(value),
                        "threshold_value": rule.threshold,
                        "alert_message": msg,
                    }
                    state.last_fired_at = now
                    state.is_active = True
                    state.total_fired += 1

                    logger.warning(
                        "ALERT [%s] %s: %s",
                        rule.severity, rule.name, msg
                    )

                    # 1. Registrar en BD
                    email_sent, recipients_str = await self._log_to_db(pool, alert)
                    alert["email_sent"] = email_sent
                    alert["email_recipients"] = recipients_str

                    fired.append(alert)
                else:
                    remaining = int(rule.cooldown_seconds - (now - state.last_fired_at))
                    logger.debug(
                        "AlertManager: regla '%s' en cooldown (%ds restantes)",
                        rule.name, remaining
                    )
            else:
                # Auto-resolución
                if state.is_active:
                    logger.info(
                        "AlertManager: regla '%s' resuelta (valor=%s, umbral=%s)",
                        rule.name, value, rule.threshold
                    )
                    await self._resolve_in_db(pool, rule.name)
                    state.is_active = False
                    state.consecutive_triggers = 0

        return fired

    async def _log_to_db(self, pool, alert: dict) -> tuple[bool, str]:
        """
        Registra la alerta en maintenance.alert_log y envía email.

        Returns: (email_sent: bool, recipients_str: str)
        """
        recipients = self._get_recipients()
        recipients_str = ", ".join(recipients)
        email_sent = False

        # Enviar email PRIMERO (antes de registrar resultado en BD)
        svc = self._get_notification_service()
        if svc is not None:
            try:
                sent_count = svc.notify_critical_alert(
                    alert_type=alert["severity"],
                    title=f"[{alert['rule_name'].upper()}] Alerta operacional PaverBD",
                    detail=alert["alert_message"],
                    recipients=recipients,
                )
                email_sent = sent_count > 0
            except Exception as exc:
                logger.error("AlertManager: error enviando email: %s", exc)

        # Registrar en BD
        try:
            if pool is not None:
                conn = pool.get_connection()
                try:
                    cursor = conn.cursor()
                    # Verify table exists (fail-safe)
                    cursor.execute(
                        "SELECT 1 FROM INFORMATION_SCHEMA.TABLES "
                        "WHERE TABLE_SCHEMA='maintenance' AND TABLE_NAME='alert_log'"
                    )
                    if cursor.fetchone():
                        cursor.execute(
                            """
                            INSERT INTO maintenance.alert_log
                                (rule_name, severity, metric_name, metric_value,
                                 threshold_value, alert_message, email_sent,
                                 email_recipients, email_sent_at)
                            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                            """,
                            alert["rule_name"],
                            alert["severity"],
                            alert["metric_name"],
                            alert["metric_value"],
                            alert["threshold_value"],
                            alert["alert_message"][:1000],
                            1 if email_sent else 0,
                            recipients_str[:500] if email_sent else None,
                            datetime.utcnow() if email_sent else None,
                        )
                        conn.commit()
                    cursor.close()
                finally:
                    pool.return_connection(conn)
        except Exception as exc:
            logger.error("AlertManager: error registrando alert_log en BD: %s", exc)

        return email_sent, recipients_str

    async def _resolve_in_db(self, pool, rule_name: str) -> None:
        """Marca como resueltas las alertas activas de esta regla en BD."""
        try:
            if pool is not None:
                conn = pool.get_connection()
                try:
                    cursor = conn.cursor()
                    cursor.execute(
                        """
                        UPDATE maintenance.alert_log
                        SET is_active = 0, resolved_at = SYSUTCDATETIME()
                        WHERE rule_name = ? AND is_active = 1
                        """,
                        rule_name,
                    )
                    conn.commit()
                    cursor.close()
                finally:
                    pool.return_connection(conn)
        except Exception as exc:
            logger.debug("AlertManager: error al resolver alerta '%s': %s", rule_name, exc)

    def get_status(self) -> dict:
        """Devuelve el estado actual de todas las reglas para endpoints de monitoreo."""
        return {
            rule.name: {
                "is_active": self._states[rule.name].is_active,
                "total_fired": self._states[rule.name].total_fired,
                "consecutive_triggers": self._states[rule.name].consecutive_triggers,
                "last_fired_at": (
                    datetime.utcfromtimestamp(self._states[rule.name].last_fired_at).isoformat()
                    if self._states[rule.name].last_fired_at else None
                ),
                "threshold": rule.threshold,
                "severity": rule.severity,
            }
            for rule in ALERT_RULES
        }

    async def test_fire(self, rule_name: str, pool=None) -> dict:
        """
        Dispara una alerta de test sin verificar cooldown.
        Usado por endpoint POST /health/alerts/test.
        """
        rule = next((r for r in ALERT_RULES if r.name == rule_name), None)
        if rule is None:
            return {"error": f"Regla '{rule_name}' no encontrada"}

        alert = {
            "rule_name": rule.name,
            "severity": rule.severity,
            "metric_name": rule.metric_key,
            "metric_value": rule.threshold + 1.0,  # valor sintético sobre umbral
            "threshold_value": rule.threshold,
            "alert_message": f"[TEST] {rule.message_template.format(value=rule.threshold+1.0, threshold=rule.threshold)}",
        }

        # Reset cooldown for test
        self._states[rule.name].last_fired_at = None
        email_sent, recipients_str = await self._log_to_db(pool, alert)
        self._states[rule.name].total_fired += 1
        self._states[rule.name].last_fired_at = time.time()

        return {
            "fired": True,
            "rule_name": rule_name,
            "email_sent": email_sent,
            "recipients": recipients_str,
            "alert_message": alert["alert_message"],
        }


# ─── Singleton global ──────────────────────────────────────────────────────
_alert_manager: Optional[AlertManager] = None


def get_alert_manager() -> AlertManager:
    """Devuelve el singleton AlertManager."""
    global _alert_manager
    if _alert_manager is None:
        _alert_manager = AlertManager()
        logger.info("AlertManager inicializado con %d reglas.", len(ALERT_RULES))
    return _alert_manager
