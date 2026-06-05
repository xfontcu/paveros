"""
Reminder Worker — PaverBD v27 (Sprint 3 / M-17)

Worker asyncio que cada hora consulta recordatorios pendientes y los marca
como enviados. Prepara lista para futuro envío via M365.

Fuentes de recordatorios:
  1. knowledge.v_pending_actions WHERE debe_recordar_hoy = 1
  2. engineering.v_milestone_reminders WHERE debe_recordar_hoy = 1

Para cada recordatorio:
  - Actualiza last_reminder_sent = GETDATE()
  - Incrementa reminder_count
  - Log de actividad

Diseño:
  - Loop asyncio con POLL_INTERVAL = 3600s (1 hora).
  - asyncio.to_thread para queries bloqueantes.
  - Backoff exponencial ante errores de BD.

Integración:
  from app.workers.reminder_worker import reminder_worker_loop
  task = asyncio.create_task(reminder_worker_loop(), name="reminder_worker")
"""

import asyncio
import logging
from typing import List, Dict, Any

from app.database import db

logger = logging.getLogger(__name__)

# ── Configuración ─────────────────────────────────────────────────────────────

POLL_INTERVAL_SECONDS: int = 3600   # Cada hora
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 600.0


# ── Lógica: consultar y procesar recordatorios ──────────────────────────────


def _process_pending_actions() -> int:
    """
    Consulta knowledge.v_pending_actions con debe_recordar_hoy = 1.
    Actualiza last_reminder_sent y reminder_count para cada uno.
    Retorna número de recordatorios procesados.
    """
    try:
        rows: List[Dict[str, Any]] = db.execute_query(
            """SELECT id, title, assigned_to_name, reminder_count
               FROM knowledge.v_pending_actions
               WHERE debe_recordar_hoy = 1"""
        )
    except Exception as e:
        # Vista puede no existir aún — no es error fatal
        logger.debug("Vista knowledge.v_pending_actions no disponible.")
        return 0

    for row in rows:
        action_id = row.get("id")
        if not action_id:
            continue

        db.execute_non_query(
            """UPDATE knowledge.action_items
               SET last_reminder_sent = GETDATE(),
                   reminder_count = ISNULL(reminder_count, 0) + 1
               WHERE id = ?""",
            (action_id,),
        )
        logger.info(
            "Recordatorio enviado: acción '%s' → %s (envío #%d)",
            row.get("title", "?"),
            row.get("assigned_to_name", "?"),
            (row.get("reminder_count") or 0) + 1,
        )

    return len(rows)


def _process_milestone_reminders() -> int:
    """
    Consulta engineering.v_milestone_reminders con debe_recordar_hoy = 1.
    Actualiza last_reminder_sent y reminder_count para cada milestone.
    Retorna número de recordatorios procesados.
    """
    try:
        rows: List[Dict[str, Any]] = db.execute_query(
            """SELECT id, milestone_name, project_name, reminder_count
               FROM engineering.v_milestone_reminders
               WHERE debe_recordar_hoy = 1"""
        )
    except Exception as e:
        # Vista puede no existir aún — no es error fatal
        logger.debug("Vista engineering.v_milestone_reminders no disponible.")
        return 0

    for row in rows:
        milestone_id = row.get("id")
        if not milestone_id:
            continue

        db.execute_non_query(
            """UPDATE engineering.project_milestones
               SET last_reminder_sent = GETDATE(),
                   reminder_count = ISNULL(reminder_count, 0) + 1
               WHERE id = ?""",
            (milestone_id,),
        )
        logger.info(
            "Recordatorio milestone: '%s' (proyecto: %s, envío #%d)",
            row.get("milestone_name", "?"),
            row.get("project_name", "?"),
            (row.get("reminder_count") or 0) + 1,
        )

    return len(rows)


# ── Loop principal ────────────────────────────────────────────────────────────


async def reminder_worker_loop() -> None:
    """
    Loop asyncio que procesa recordatorios pendientes cada hora.

    Consulta dos fuentes:
      1. knowledge.v_pending_actions (acciones de reuniones/know-how)
      2. engineering.v_milestone_reminders (hitos de proyectos externos)

    Futuro: envío real via M365 / SMTP cuando SMTP_ENABLED = True.
    """
    logger.info(
        "Reminder worker iniciado — poll=%ds (cada hora)",
        POLL_INTERVAL_SECONDS,
    )

    consecutive_errors: int = 0
    backoff: float = MIN_BACKOFF

    while True:
        try:
            # ── Fuente 1: acciones pendientes (knowledge) ──
            actions_sent = await asyncio.to_thread(_process_pending_actions)

            # ── Fuente 2: milestones de ingeniería ──
            milestones_sent = await asyncio.to_thread(_process_milestone_reminders)

            total = actions_sent + milestones_sent

            if total > 0:
                logger.info(
                    "Reminder worker: %d recordatorio(s) procesados "
                    "(%d acciones, %d milestones).",
                    total,
                    actions_sent,
                    milestones_sent,
                )
            else:
                logger.debug(
                    "Reminder worker: sin recordatorios pendientes. "
                    "Próximo check en %ds.",
                    POLL_INTERVAL_SECONDS,
                )

            # Reset backoff
            if consecutive_errors > 0:
                logger.info(
                    "Reminder worker recuperado tras %d error(es).",
                    consecutive_errors,
                )
            consecutive_errors = 0
            backoff = MIN_BACKOFF

            await asyncio.sleep(POLL_INTERVAL_SECONDS)

        except asyncio.CancelledError:
            logger.info("Reminder worker detenido por CancelledError.")
            return

        except Exception as exc:
            consecutive_errors += 1
            logger.error(
                "Reminder worker — error: %s. Backoff: %.0fs.",
                exc,
                backoff,
            )
            try:
                await asyncio.sleep(backoff)
            except asyncio.CancelledError:
                logger.info("Reminder worker detenido durante backoff.")
                return
            backoff = min(backoff * 2.0, MAX_BACKOFF)
