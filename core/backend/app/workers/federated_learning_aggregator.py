"""
Federated Learning Aggregator Worker — ADR-036 Director 2026-05-30 mesh directiva

Worker asyncio que cada noche (2 AM) consolida weights enviadas por las cajas
del enjambre y produce un modelo agregado (FedProx) que se redistribuye.

⚠️ ESTADO: SKELETON / STUB H2.
  - Flower framework NO instalado todavía (H3 hardware)
  - NATS broker NO operativo todavía
  - Esta implementación simula el ciclo pero NO entrena modelo real
  - Tests cubren contratos + deduplicación + flujo
  - Reemplazar _aggregate_weights_fedprox + _broadcast_weights con
    Flower + NATS cuando hardware H3 llegue

Patrón objetivo (ADR-036):
  1) Hub poll cada noche: SELECT FROM ai.federated_uploads
     WHERE batch_window = TODAY AND status = 'pending'
  2) Si >= MIN_BOXES_QUORUM cajas enviaron weights:
     - Verify cosign signature de cada upload
     - Aggregate via FedProx (Byzantine-fault-tolerant: descarta outliers via Krum)
     - Guardar modelo agregado en ai.federated_aggregated_models
     - Broadcast nuevo modelo por canal "modelos" del mesh
     - SLA: <60s desde aggregate completo hasta última caja aplica
  3) Audit: cada paso registra en audit_ledger (chain hash V580)

Cumplimiento:
  - ADR-036 mesh + federated learning bidireccional
  - GDPR Art. 25 privacy by design (solo weights, NO raw data)
  - Differential privacy ε=1.0 default (configurable per modelo)

Integración main.py:
  from app.workers.federated_learning_aggregator import federated_learning_loop
  task = asyncio.create_task(federated_learning_loop(), name="federated_learning")
"""

import asyncio
import logging
import os
from datetime import datetime
from typing import Any, Dict, List

from app.database import db

logger = logging.getLogger(__name__)

POLL_INTERVAL_SECONDS: int = int(os.environ.get("FED_LEARN_POLL_INTERVAL", "3600"))  # 1h
MIN_BOXES_QUORUM: int = int(os.environ.get("FED_LEARN_MIN_BOXES", "3"))
MIN_BACKOFF: float = 60.0
MAX_BACKOFF: float = 1800.0


def _fetch_pending_uploads(batch_window: str) -> List[Dict[str, Any]]:
    """Lee uploads cajas pendientes de agregar.

    Tabla ai.federated_uploads (V601 pendiente — stub returns [] gracefully).
    """
    try:
        return db.execute_query(
            """SELECT upload_id, box_id, model_type, weights_blob_path,
                      cosign_signature, sample_count, uploaded_at
               FROM ai.federated_uploads
               WHERE batch_window = ? AND status = 'pending'""",
            (batch_window,),
        )
    except Exception:
        logger.debug("ai.federated_uploads tabla no existe aún (V601 pendiente)")
        return []


def _verify_cosign_signature(upload: Dict[str, Any]) -> bool:
    """Verifica cosign signature del blob de weights.

    H2 stub: siempre True. H3: descargar blob + cosign verify --key pub.key.
    """
    sig = upload.get("cosign_signature")
    if not sig:
        return False
    return True  # stub


def _aggregate_weights_fedprox(uploads: List[Dict[str, Any]]) -> Dict[str, Any] | None:
    """FedProx aggregator (Byzantine-fault-tolerant).

    H2 stub: devuelve dict simulado.
    H3: usar Flower client.aggregate_fit() con FedProx strategy + Krum filter.
    """
    if len(uploads) < MIN_BOXES_QUORUM:
        return None
    return {
        "model_type": uploads[0].get("model_type"),
        "n_clients": len(uploads),
        "aggregation_method": "FedProx_stub",
        "outliers_filtered": 0,
        "timestamp": datetime.utcnow().isoformat() + "Z",
    }


def _persist_aggregated_model(aggregated: Dict[str, Any], batch_window: str) -> str | None:
    """Persiste modelo agregado en ai.federated_aggregated_models.

    Returns model_version id si OK, None si falló.
    """
    try:
        rows = db.execute_query(
            """INSERT INTO ai.federated_aggregated_models
                (id, batch_window, model_type, n_clients,
                 aggregation_method, metadata_json, created_at)
               OUTPUT INSERTED.id
               VALUES (NEWID(), ?, ?, ?, ?, ?, GETDATE())""",
            (batch_window, aggregated["model_type"], aggregated["n_clients"],
             aggregated["aggregation_method"], str(aggregated)),
        )
        return rows[0].get("id") if rows else None
    except Exception:
        logger.debug("ai.federated_aggregated_models tabla no existe aún (V601)")
        return None


def _broadcast_weights(model_id: str) -> int:
    """Broadcast nuevo modelo a todas las cajas vía canal 'modelos' del mesh.

    H2 stub: marca uploads como 'broadcasted' (simulación).
    H3: NATS publish a subject 'enjambre.models.update' + payload cifrado.
    """
    logger.info("FedLearn broadcast model %s (H2 stub — H3 NATS pendiente)", model_id)
    return 0  # boxes notified count


def _mark_uploads_processed(uploads: List[Dict[str, Any]], model_id: str | None) -> None:
    for u in uploads:
        try:
            db.execute_non_query(
                """UPDATE ai.federated_uploads
                   SET status = 'aggregated', aggregated_model_id = ?, processed_at = GETDATE()
                   WHERE upload_id = ?""",
                (model_id, u.get("upload_id")),
            )
        except Exception:
            # CRITICAL: silenciar este error causaría re-agregación indefinida del mismo
            # upload en cada ciclo nocturno (status='pending' nunca se actualiza).
            logger.error(
                "FedLearn: _mark_uploads_processed falló para upload_id=%s — se reagregará mañana",
                u.get("upload_id"), exc_info=True,
            )


def _process_federated_cycle() -> Dict[str, Any]:
    batch_window = datetime.utcnow().strftime("%Y-%m-%d")
    uploads = _fetch_pending_uploads(batch_window)

    if not uploads:
        return {"status": "no_uploads", "batch_window": batch_window}

    # Verify signatures
    valid_uploads = [u for u in uploads if _verify_cosign_signature(u)]
    rejected = len(uploads) - len(valid_uploads)
    if rejected > 0:
        logger.warning("FedLearn: %d uploads cosign signature inválida (rechazados)", rejected)

    if len(valid_uploads) < MIN_BOXES_QUORUM:
        return {
            "status": "quorum_not_met",
            "batch_window": batch_window,
            "valid_uploads": len(valid_uploads),
            "quorum_needed": MIN_BOXES_QUORUM,
        }

    # Aggregate
    aggregated = _aggregate_weights_fedprox(valid_uploads)
    if not aggregated:
        return {"status": "aggregation_failed", "batch_window": batch_window}

    # Persist + broadcast
    model_id = _persist_aggregated_model(aggregated, batch_window)
    boxes_notified = _broadcast_weights(model_id) if model_id else 0
    _mark_uploads_processed(valid_uploads, model_id)

    logger.info("FedLearn cycle OK: model=%s n_clients=%d broadcast=%d",
                model_id, aggregated["n_clients"], boxes_notified)

    return {
        "status": "aggregated",
        "batch_window": batch_window,
        "model_id": model_id,
        "n_clients": aggregated["n_clients"],
        "boxes_notified": boxes_notified,
    }


async def federated_learning_loop() -> None:
    backoff = MIN_BACKOFF
    logger.info("Federated Learning aggregator iniciado (poll cada %ds · quorum %d)",
                POLL_INTERVAL_SECONDS, MIN_BOXES_QUORUM)

    while True:
        try:
            result = await asyncio.to_thread(_process_federated_cycle)
            if result.get("status") == "aggregated":
                logger.info("FedLearn aggregated: %s", result)
            backoff = MIN_BACKOFF
            await asyncio.sleep(POLL_INTERVAL_SECONDS)
        except asyncio.CancelledError:
            logger.info("FedLearn worker cancelado.")
            raise
        except Exception:
            logger.exception("FedLearn loop error.")
            await asyncio.sleep(backoff)
            backoff = min(backoff * 2, MAX_BACKOFF)
