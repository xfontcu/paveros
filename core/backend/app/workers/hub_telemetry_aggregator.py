"""
Hub Telemetry Aggregator Worker — ADR-025 (Worker 27)

Worker asyncio Hub-side que consume mesh.telemetry_inverse_buffer poblado
por Workers 26 (telemetry_inverse) de las cajas + agrega cross-cajas + push
Grafana/Loki centralizado.

Cierra el loop ADR-025 canal "telemetría inversa":
  Cajas → buffer local → Worker 26 push → buffer Hub → Worker 27 agrega → Grafana

⚠️ ESTADO H2 STUB:
  - Tabla mesh.telemetry_inverse_buffer existirá tras V603 apply
  - Agregación local (sin NATS broker producción)
  - Loki forwarder placeholder (logs locales hoy)

H3 producción:
  NATS broker recibe push tiempo real cada caja
  Worker 27 corre solo en Hub (no en cajas)
  Push agregaciones a Grafana time-series

Integración main.py (solo si caja es Hub central):
  if CAJA_ROLE == 'hub':
    task = asyncio.create_task(hub_telemetry_aggregator_loop(), name="hub_aggregator")
"""

import asyncio
import json
import logging
import os
from collections import defaultdict
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = int(os.environ.get("HUB_AGGREGATOR_POLL_INTERVAL", "60"))  # 1min
BATCH_SIZE: int = int(os.environ.get("HUB_AGGREGATOR_BATCH_SIZE", "100"))
MIN_BACKOFF: float = 30.0
MAX_BACKOFF: float = 600.0

CAJA_ROLE = os.environ.get("CAJA_ROLE", "caja")  # 'hub' | 'caja'


def _fetch_pending_batches() -> List[Dict[str, Any]]:
    """Lee buffer pending push_to_hub=0 ordenados por timestamp."""
    try:
        return db.execute_query(
            """SELECT TOP (?)
                id, caja_id, batch_timestamp, payload_json
               FROM mesh.telemetry_inverse_buffer WITH (NOLOCK)
               WHERE pushed_to_hub = 0 AND is_active = 1
               ORDER BY batch_timestamp""",
            (BATCH_SIZE,),
        )
    except Exception:
        logger.debug("mesh.telemetry_inverse_buffer no disponible (V603 pendiente)")
        return []


def _aggregate_batches(batches: List[Dict[str, Any]]) -> Dict[str, Any]:
    """Agrega batches cross-cajas por categoría métrica."""
    aggregated: Dict[str, Any] = {
        "cajas_reporting": set(),
        "tonnage_gate_combined": defaultdict(int),
        "bcp_critical_combined": defaultdict(int),
        "calibration_combined": defaultdict(int),
        "epi_alerts_combined": defaultdict(int),
        "audit_chain_total_rows_1h": 0,
        "audit_chain_null_hashes_1h": 0,
        "batches_processed": len(batches),
    }

    for batch in batches:
        try:
            payload = json.loads(batch.get("payload_json") or "{}")
        except Exception:
            continue
        aggregated["cajas_reporting"].add(batch.get("caja_id"))

        for k, v in payload.get("tonnage_gate", {}).items():
            aggregated["tonnage_gate_combined"][k] += int(v or 0)
        for k, v in payload.get("bcp_critical", {}).items():
            aggregated["bcp_critical_combined"][k] += int(v or 0)
        for k, v in payload.get("calibration", {}).items():
            aggregated["calibration_combined"][k] += int(v or 0)
        for k, v in payload.get("epi_alerts", {}).items():
            aggregated["epi_alerts_combined"][k] += int(v or 0)

        audit_chain = payload.get("audit_chain_1h", {})
        aggregated["audit_chain_total_rows_1h"] += int(audit_chain.get("rows_1h", 0))
        aggregated["audit_chain_null_hashes_1h"] += int(audit_chain.get("null_hashes_1h", 0))

    aggregated["cajas_reporting"] = list(aggregated["cajas_reporting"])
    aggregated["tonnage_gate_combined"] = dict(aggregated["tonnage_gate_combined"])
    aggregated["bcp_critical_combined"] = dict(aggregated["bcp_critical_combined"])
    aggregated["calibration_combined"] = dict(aggregated["calibration_combined"])
    aggregated["epi_alerts_combined"] = dict(aggregated["epi_alerts_combined"])
    return aggregated


def _push_aggregated_to_grafana(aggregated: Dict[str, Any]) -> bool:
    """Push agregación a Grafana/Loki (H3 NATS / H2 log only)."""
    logger.info(
        "Hub aggregated: %d cajas reporting, tonnage=%s, bcp=%s, audit_chain=%d rows %d null",
        len(aggregated["cajas_reporting"]),
        aggregated["tonnage_gate_combined"],
        aggregated["bcp_critical_combined"],
        aggregated["audit_chain_total_rows_1h"],
        aggregated["audit_chain_null_hashes_1h"],
    )
    return True  # H2 stub asume éxito


def _mark_batches_pushed(batches: List[Dict[str, Any]]) -> int:
    """Marca batches procesados como pushed_to_hub=1."""
    count = 0
    for batch in batches:
        try:
            db.execute_non_query(
                """UPDATE mesh.telemetry_inverse_buffer
                   SET pushed_to_hub = 1, pushed_at = GETDATE()
                   WHERE id = ?""",
                (batch.get("id"),),
            )
            count += 1
        except Exception:
            # CRITICAL: silenciar este error causaría que el batch se reprocese
            # indefinidamente (pushed_to_hub=0 nunca actualizado → datos duplicados).
            logger.error(
                "Hub aggregator: _mark_batches_pushed falló para batch id=%s — se duplicará en próximo ciclo",
                batch.get("id"), exc_info=True,
            )
    return count


def _create_aggregation_alert_if_anomaly(aggregated: Dict[str, Any]) -> None:
    """Alertas cross-caja: si CRITICAL_OVERLOAD en >1 caja, ALERT Director P0."""
    critical_overload_count = aggregated["tonnage_gate_combined"].get("CRITICAL_OVERLOAD", 0)
    if critical_overload_count > 0:
        try:
            db.execute_non_query(
                """INSERT INTO knowledge.action_items
                    (id, title, priority, status, source_table, source_id,
                     metadata_json, created_at, created_by)
                   VALUES (NEWID(), ?, 'P0', 'open',
                           'mesh.telemetry_inverse_buffer', NULL,
                           ?, GETDATE(), 'hub_telemetry_aggregator')""",
                (
                    f"CROSS-CAJA Tonnage CRITICAL_OVERLOAD detectado en {critical_overload_count} prensa(s) del enjambre",
                    f'{{"alert_type":"tonnage_critical_cross_caja",'
                    f'"count":{critical_overload_count},'
                    f'"cajas_reporting":{json.dumps(aggregated["cajas_reporting"])}}}',
                ),
            )
        except Exception:
            # HIGH: alerta P0 Tonnage CRITICAL no insertada — Director no verá el evento
            logger.error(
                "Hub aggregator: alerta P0 TONNAGE_CRITICAL no pudo insertarse (count=%d)",
                critical_overload_count, exc_info=True,
            )

    # Audit chain breaks cross-caja
    if aggregated["audit_chain_null_hashes_1h"] > 0:
        try:
            db.execute_non_query(
                """INSERT INTO knowledge.action_items
                    (id, title, priority, status, source_table, source_id,
                     metadata_json, created_at, created_by)
                   VALUES (NEWID(), ?, 'P0', 'open',
                           'mesh.telemetry_inverse_buffer', NULL,
                           ?, GETDATE(), 'hub_telemetry_aggregator')""",
                (
                    f"CROSS-CAJA Audit chain breaks detectados: {aggregated['audit_chain_null_hashes_1h']} null hashes en 1h",
                    f'{{"alert_type":"audit_chain_break_cross_caja",'
                    f'"null_hashes":{aggregated["audit_chain_null_hashes_1h"]}}}',
                ),
            )
        except Exception:
            # HIGH: alerta P0 audit chain break no insertada — Director no verá el evento
            logger.error(
                "Hub aggregator: alerta P0 AUDIT_CHAIN_BREAK no pudo insertarse (null_hashes=%d)",
                aggregated["audit_chain_null_hashes_1h"], exc_info=True,
            )


def _process_aggregation_cycle() -> Dict[str, Any]:
    if CAJA_ROLE != "hub":
        # Solo Hub agrega
        return {"role": CAJA_ROLE, "action": "skipped"}

    batches = _fetch_pending_batches()
    if not batches:
        return {"role": "hub", "action": "no_pending"}

    aggregated = _aggregate_batches(batches)
    _push_aggregated_to_grafana(aggregated)
    pushed = _mark_batches_pushed(batches)
    _create_aggregation_alert_if_anomaly(aggregated)

    return {
        "role": "hub",
        "action": "aggregated",
        "batches_processed": len(batches),
        "marked_pushed": pushed,
        "cajas_count": len(aggregated["cajas_reporting"]),
    }


async def hub_telemetry_aggregator_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("Hub telemetry aggregator iniciado (role=%s · poll cada %ds)",
                CAJA_ROLE, POLL_INTERVAL_SECONDS)

    while True:
        try:
            result = await asyncio.to_thread(_process_aggregation_cycle)
            if result.get("action") == "aggregated":
                logger.info("Hub aggregator cycle: %s", result)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("Hub aggregator cancelado.")
            raise
        except Exception:
            logger.exception("Hub aggregator loop error")
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
