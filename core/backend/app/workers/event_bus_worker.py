"""
GAP 1 — Distributed Event Bus Worker (Redis Streams + BD replay/recovery)
========================================================================

Transporte distribuido para los 68 eventos del bus PaverOS con garantía
de NO pérdida bajo crash (worker o Redis).

Arquitectura (durable-first, at-least-once):

    publish(event) ──► (1) maintenance.sp_event_bus_snapshot_upsert  [BD: durable]
                       (2) Redis XADD paveros:event_bus              [transporte]
                       (3) sp_event_bus_snapshot_upsert(stream_id)   [BD: liga stream_id]

    consumer loop  ──► XREADGROUP (consumer group + offset Redis)
                       │  por cada evento: handler(event)
                       │    ok    -> XACK + sp_event_bus_commit_offset(snapshot_id)
                       │    fail  -> retry_count++; si > MAX_RETRIES ->
                       │             sp_event_bus_dead_letter (DLQ) + XACK
                       └─ offset durable persiste en
                          maintenance.event_bus_consumer_offset

    recovery       ──► al arrancar: sp_event_bus_replay(group, offset)
                       re-emite/re-procesa lo que quedó 'pending'/'failed'
                       posterior al último offset confirmado en BD. Esto cubre:
                         - crash del worker antes de XACK
                         - pérdida del stream Redis (TTL/MAXLEN/flush)
                         - reinicio limpio sin Redis disponible

Verificación integrada (run_self_test):
    (A) publish_event OK         -> snapshot en BD + (si Redis) stream_id
    (B) offset tracking en BD     -> event_bus_consumer_offset avanza
    (C) recovery test             -> simula crash (sin commit) + replay desde offset

Dependencias: redis (opcional). Si REDIS_URL vacío o Redis no disponible,
el worker degrada a modo BD-only (replay-driven polling) sin pérdida.

Integración (lifespan FastAPI):
    from app.workers.event_bus_worker import event_bus_worker_loop, get_event_bus
    task = asyncio.create_task(event_bus_worker_loop(), name="event_bus_worker")
    # publicar:  get_event_bus().publish_event("spare_part_created", {...})
"""

from __future__ import annotations

import asyncio
import json
import logging
import socket
import threading
import uuid
from typing import Any, Callable, Dict, List, Optional, Tuple

from app.config import settings
from app.database import db

logger = logging.getLogger(__name__)

# ── Configuración ─────────────────────────────────────────────────────────────

STREAM_NAME: str = "paveros:event_bus"
CONSUMER_GROUP: str = "paveros_core"
CONSUMER_NAME: str = f"{socket.gethostname()}-{uuid.uuid4().hex[:8]}"

MAX_RETRIES: int = 5                 # tras esto → DLQ
BLOCK_MS: int = 5000                 # XREADGROUP block timeout
READ_COUNT: int = 50                 # eventos por lectura
STREAM_MAXLEN: int = 100_000         # cap aproximado del stream (XADD MAXLEN ~)
IDLE_POLL_SECONDS: int = 5           # polling BD-only cuando no hay Redis
COMMIT_BATCH: int = 50               # commit de offset cada N eventos

# Catálogo de los 68 event types soportados (validación de publish).
# Se carga lazy desde master.zt_nexus_event_bus_event_type + nexus.event_bus.
_known_event_types: Optional[set[str]] = None
_known_lock = threading.Lock()


def _load_known_event_types() -> set[str]:
    global _known_event_types
    if _known_event_types is not None:
        return _known_event_types
    with _known_lock:
        if _known_event_types is not None:
            return _known_event_types
        types: set[str] = set()
        try:
            rows = db.execute_query(
                "SELECT code FROM master.zt_nexus_event_bus_event_type WHERE is_active = 1"
            ) or []
            for r in rows:
                code = r[0] if not isinstance(r, dict) else r.get("code")
                if code:
                    types.add(str(code))
        except Exception as e:  # noqa: BLE001
            logger.debug("event_bus: no se pudo cargar catálogo event_type (%s)", e)
        # Unir con los tipos ya vistos en el bus (cobertura de los 68 reales)
        try:
            rows = db.execute_query(
                "SELECT DISTINCT event_type FROM nexus.event_bus"
            ) or []
            for r in rows:
                et = r[0] if not isinstance(r, dict) else r.get("event_type")
                if et:
                    types.add(str(et))
        except Exception:  # noqa: BLE001
            pass
        _known_event_types = types
        return types


# ── Cliente Redis (lazy, opcional) ────────────────────────────────────────────

_redis = None  # None=sin probar, False=no disponible, obj=cliente


def _get_redis():
    """Cliente Redis o None. Mismo patrón que rls_cache.py / auth_cache.py."""
    global _redis
    if _redis is not None:
        return _redis if _redis is not False else None
    if not getattr(settings, "REDIS_URL", ""):
        _redis = False
        return None
    try:
        import redis  # import perezoso

        client = redis.from_url(
            settings.REDIS_URL,
            decode_responses=True,
            socket_connect_timeout=2,
            socket_timeout=2,
            health_check_interval=30,
        )
        client.ping()
        _redis = client
        logger.info("event_bus: Redis Streams conectado (%s)", settings.REDIS_URL)
        return _redis
    except Exception as e:  # noqa: BLE001
        logger.warning("event_bus: Redis no disponible (%s) → modo BD-only replay", e)
        _redis = False
        return None


def _ensure_group(r) -> None:
    """Crea el consumer group si no existe (idempotente)."""
    try:
        # MKSTREAM crea el stream si no existe; id '0' lee desde el principio.
        r.xgroup_create(STREAM_NAME, CONSUMER_GROUP, id="0", mkstream=True)
        logger.info("event_bus: consumer group '%s' creado en '%s'", CONSUMER_GROUP, STREAM_NAME)
    except Exception as e:  # noqa: BLE001
        # BUSYGROUP = ya existe → OK
        if "BUSYGROUP" not in str(e):
            logger.debug("event_bus: xgroup_create (%s)", e)


# ── BD helpers (durable log + offset) ─────────────────────────────────────────

def _snapshot_upsert(
    event_id: str,
    event_type: str,
    payload_json: str,
    event_category: Optional[str] = None,
    stream_id: Optional[str] = None,
    correlation_id: Optional[str] = None,
    causation_id: Optional[str] = None,
) -> Optional[int]:
    """Registra/actualiza el snapshot durable. Devuelve snapshot_id."""
    sql = """
        SET NOCOUNT ON;
        DECLARE @sid BIGINT;
        EXEC maintenance.sp_event_bus_snapshot_upsert
            @event_id=?, @event_type=?, @event_category=?, @payload_json=?,
            @stream_name=?, @stream_id=?, @correlation_id=?, @causation_id=?,
            @snapshot_id=@sid OUTPUT;
        SELECT @sid;
    """
    return db.execute_scalar(
        sql,
        (event_id, event_type, event_category, payload_json,
         STREAM_NAME, stream_id, correlation_id, causation_id),
    )


def _commit_offset(snapshot_id: int, stream_id: Optional[str]) -> int:
    """Confirma el offset del consumer group en BD. Devuelve nº marcados delivered."""
    sql = """
        SET NOCOUNT ON;
        DECLARE @c INT;
        EXEC maintenance.sp_event_bus_commit_offset
            @stream_name=?, @consumer_group=?, @snapshot_id=?, @stream_id=?,
            @committed_count=@c OUTPUT;
        SELECT @c;
    """
    c = db.execute_scalar(sql, (STREAM_NAME, CONSUMER_GROUP, int(snapshot_id), stream_id))
    return int(c) if c is not None else 0


def _dead_letter(
    event_id: str, event_type: str, payload_json: str,
    error_message: str, retry_count: int, stream_id: Optional[str] = None,
) -> None:
    sql = """
        EXEC maintenance.sp_event_bus_dead_letter
            @event_id=?, @stream_name=?, @consumer_group=?, @stream_id=?,
            @event_type=?, @payload_json=?, @error_message=?, @retry_count=?;
    """
    db.execute_non_query(
        sql,
        (event_id, STREAM_NAME, CONSUMER_GROUP, stream_id,
         event_type, payload_json, error_message[:1000], int(retry_count)),
    )


def _bump_retry(event_id: str, retry_count: int) -> None:
    """Persiste el retry_count incrementado de un snapshot (recovery BD-only).

    Sin esto, un evento 'poison' en modo BD-only se replay-aría infinitamente
    porque cada ciclo releería retry_count=0 y nunca alcanzaría MAX_RETRIES.
    """
    db.execute_non_query(
        "UPDATE maintenance.event_bus_snapshot SET retry_count = ? WHERE event_id = ?",
        (int(retry_count), event_id),
    )


def _replay_pending(from_snapshot_id: Optional[int] = None, batch_size: int = 500) -> List[dict]:
    """Devuelve eventos no confirmados posteriores al offset (recovery)."""
    sql = """
        SET NOCOUNT ON;
        EXEC maintenance.sp_event_bus_replay
            @stream_name=?, @consumer_group=?, @from_snapshot_id=?, @batch_size=?;
    """
    rows = db.execute_query(sql, (STREAM_NAME, CONSUMER_GROUP, from_snapshot_id, batch_size)) or []
    out: List[dict] = []
    for r in rows:
        if isinstance(r, dict):
            out.append(r)
        else:
            out.append({
                "snapshot_id": r[0], "event_id": str(r[1]), "stream_id": r[2],
                "event_type": r[3], "event_category": r[4], "payload_json": r[5],
                "correlation_id": r[6], "causation_id": r[7], "status": r[8],
                "retry_count": r[9], "published_at": r[10],
            })
    return out


# ── Event Bus (publish API) ───────────────────────────────────────────────────

class DistributedEventBus:
    """Publica eventos al bus distribuido con persistencia durable garantizada."""

    def __init__(self) -> None:
        self._handlers: Dict[str, List[Callable[[dict], None]]] = {}
        self._stats = {"published": 0, "consumed": 0, "dead_lettered": 0, "replayed": 0}
        self._stats_lock = threading.Lock()

    # ── publish ──
    def publish_event(
        self,
        event_type: str,
        payload: Dict[str, Any],
        event_category: Optional[str] = None,
        correlation_id: Optional[str] = None,
        causation_id: Optional[str] = None,
        validate: bool = True,
    ) -> Dict[str, Any]:
        """
        Publica un evento. DURABLE-FIRST:
          1. snapshot en BD (status=pending)  -> sobrevive a crash de Redis
          2. XADD a Redis Streams              -> transporte caliente
          3. liga stream_id al snapshot        -> permite XACK/replay coherente

        Devuelve {event_id, snapshot_id, stream_id, transport}.
        Nunca lanza por fallo de Redis: si Redis cae, el evento queda 'pending'
        en BD y será entregado por replay.
        """
        event_id = str(uuid.uuid4())
        payload_json = json.dumps(payload, default=str, ensure_ascii=False)

        if validate:
            known = _load_known_event_types()
            if known and event_type not in known:
                logger.warning(
                    "event_bus: event_type '%s' no está en el catálogo (%d conocidos). "
                    "Se publica igualmente (extensible).", event_type, len(known)
                )

        # (1) Durable-first
        snapshot_id = _snapshot_upsert(
            event_id, event_type, payload_json, event_category,
            stream_id=None, correlation_id=correlation_id, causation_id=causation_id,
        )

        # (2) Transporte Redis (best-effort)
        stream_id: Optional[str] = None
        transport = "bd_only"
        r = _get_redis()
        if r is not None:
            try:
                fields = {
                    "event_id": event_id,
                    "event_type": event_type,
                    "event_category": event_category or "",
                    "payload_json": payload_json,
                    "snapshot_id": str(snapshot_id) if snapshot_id is not None else "",
                    "correlation_id": correlation_id or "",
                    "causation_id": causation_id or "",
                }
                stream_id = r.xadd(STREAM_NAME, fields, maxlen=STREAM_MAXLEN, approximate=True)
                transport = "redis_stream"
                # (3) ligar stream_id (idempotente)
                _snapshot_upsert(event_id, event_type, payload_json, event_category,
                                 stream_id=stream_id, correlation_id=correlation_id,
                                 causation_id=causation_id)
            except Exception as e:  # noqa: BLE001
                logger.warning(
                    "event_bus: XADD falló (%s) — evento %s queda pending en BD (replay)",
                    e, event_id,
                )

        with self._stats_lock:
            self._stats["published"] += 1

        return {
            "event_id": event_id,
            "snapshot_id": snapshot_id,
            "stream_id": stream_id,
            "transport": transport,
        }

    # ── handlers ──
    def register_handler(self, event_type: str, handler: Callable[[dict], None]) -> None:
        self._handlers.setdefault(event_type, []).append(handler)

    def _dispatch(self, event: dict) -> None:
        """Invoca handlers registrados. Lanza si alguno falla (→ retry/DLQ)."""
        for h in self._handlers.get(event["event_type"], []):
            h(event)
        # default: si no hay handler, se considera consumido (log durable basta)

    def stats(self) -> Dict[str, Any]:
        with self._stats_lock:
            return dict(self._stats)


_bus: Optional[DistributedEventBus] = None
_bus_lock = threading.Lock()


def get_event_bus() -> DistributedEventBus:
    global _bus
    if _bus is None:
        with _bus_lock:
            if _bus is None:
                _bus = DistributedEventBus()
    return _bus


# ── Consumer loop (Redis) ─────────────────────────────────────────────────────

def _parse_stream_fields(fields: Dict[str, str]) -> dict:
    return {
        "event_id": fields.get("event_id"),
        "event_type": fields.get("event_type"),
        "event_category": fields.get("event_category") or None,
        "payload_json": fields.get("payload_json") or "{}",
        "snapshot_id": int(fields["snapshot_id"]) if fields.get("snapshot_id") else None,
        "correlation_id": fields.get("correlation_id") or None,
        "causation_id": fields.get("causation_id") or None,
    }


def _process_one(bus: DistributedEventBus, event: dict, stream_id: Optional[str]) -> Tuple[bool, str]:
    """Procesa un evento. Devuelve (ok, error_message)."""
    try:
        bus._dispatch(event)
        return True, ""
    except Exception as e:  # noqa: BLE001
        return False, f"{type(e).__name__}: {e}"


def _consume_redis_batch(bus: DistributedEventBus, r) -> int:
    """Una iteración XREADGROUP. Devuelve nº de eventos procesados."""
    resp = r.xreadgroup(
        CONSUMER_GROUP, CONSUMER_NAME,
        {STREAM_NAME: ">"}, count=READ_COUNT, block=BLOCK_MS,
    )
    if not resp:
        return 0

    processed = 0
    max_snapshot_committed: Optional[int] = None
    last_stream_id: Optional[str] = None

    for _stream, messages in resp:
        for stream_id, fields in messages:
            event = _parse_stream_fields(fields)
            ok, err = _process_one(bus, event, stream_id)
            snap = event.get("snapshot_id")

            if ok:
                r.xack(STREAM_NAME, CONSUMER_GROUP, stream_id)
                with bus._stats_lock:
                    bus._stats["consumed"] += 1
                if snap is not None:
                    max_snapshot_committed = (
                        snap if max_snapshot_committed is None
                        else max(max_snapshot_committed, snap)
                    )
                    last_stream_id = stream_id
                processed += 1
            else:
                # retry / DLQ basado en pending-entries-list idle count
                retry = _redis_retry_count(r, stream_id)
                if retry >= MAX_RETRIES:
                    try:
                        _dead_letter(
                            event["event_id"], event["event_type"],
                            event["payload_json"], err, retry, stream_id,
                        )
                    finally:
                        r.xack(STREAM_NAME, CONSUMER_GROUP, stream_id)  # sacar del PEL
                    with bus._stats_lock:
                        bus._stats["dead_lettered"] += 1
                    logger.error(
                        "event_bus: evento %s → DLQ tras %d intentos: %s",
                        event["event_id"], retry, err,
                    )
                else:
                    # NO ack: queda en PEL, se re-entrega (at-least-once)
                    logger.warning(
                        "event_bus: evento %s fallo (intento %d/%d): %s — re-entrega",
                        event["event_id"], retry, MAX_RETRIES, err,
                    )

    # commit de offset durable (monótono) tras procesar el batch
    if max_snapshot_committed is not None:
        try:
            _commit_offset(max_snapshot_committed, last_stream_id)
        except Exception as e:  # noqa: BLE001
            logger.warning("event_bus: commit_offset falló (%s) — replay lo cubrirá", e)

    return processed


def _redis_retry_count(r, stream_id: str) -> int:
    """Nº de entregas de un mensaje (PEL delivery count) → base para retry/DLQ."""
    try:
        pend = r.xpending_range(STREAM_NAME, CONSUMER_GROUP, min=stream_id, max=stream_id, count=1)
        if pend:
            return int(pend[0].get("times_delivered", 1))
    except Exception:  # noqa: BLE001
        pass
    return 1


# ── Recovery / replay (BD) ────────────────────────────────────────────────────

def _run_recovery(bus: DistributedEventBus) -> int:
    """
    RECOVERY: re-procesa eventos pending/failed posteriores al offset confirmado.
    Cubre crash del worker, pérdida del stream Redis y arranque BD-only.
    Devuelve nº de eventos recuperados.
    """
    recovered = 0
    batch = _replay_pending(from_snapshot_id=None, batch_size=500)
    if not batch:
        return 0

    logger.info("event_bus: RECOVERY — %d evento(s) pendientes a replay", len(batch))
    last_snapshot: Optional[int] = None
    for ev in batch:
        try:
            payload = json.loads(ev.get("payload_json") or "{}")
        except Exception:  # noqa: BLE001
            payload = {}
        event = {
            # Normalizar a minúsculas: SQL Server devuelve UNIQUEIDENTIFIER en
            # mayúsculas, pero uuid4() los emite en minúsculas. Sin esto, la
            # correlación event_id publicado ↔ event_id recuperado falla.
            "event_id": str(ev["event_id"]).lower(),
            "event_type": ev["event_type"],
            "event_category": ev.get("event_category"),
            "payload": payload,
            "payload_json": ev.get("payload_json") or "{}",
            "snapshot_id": ev["snapshot_id"],
            "replayed": True,
        }
        ok, err = _process_one(bus, event, ev.get("stream_id"))
        if ok:
            last_snapshot = ev["snapshot_id"]
            recovered += 1
            with bus._stats_lock:
                bus._stats["replayed"] += 1
        else:
            retry = int(ev.get("retry_count") or 0) + 1
            if retry >= MAX_RETRIES:
                # Poison event: a DLQ y avanzar offset para no bloquear el bus.
                _dead_letter(event["event_id"], event["event_type"],
                             event["payload_json"], err, retry, ev.get("stream_id"))
                with bus._stats_lock:
                    bus._stats["dead_lettered"] += 1
                last_snapshot = ev["snapshot_id"]  # avanzar (sp marca status=failed)
                logger.error(
                    "event_bus: replay evento %s → DLQ tras %d intentos: %s",
                    event["event_id"], retry, err,
                )
            else:
                # Persistir el retry incrementado: imprescindible en BD-only para
                # que el evento progrese hacia DLQ y NO se replay-e infinitamente.
                _bump_retry(event["event_id"], retry)
                logger.warning("event_bus: replay evento %s falló (%s), reintento %d/%d",
                               event["event_id"], err, retry, MAX_RETRIES)
                break  # detener para preservar orden / no saltar offset

    if last_snapshot is not None:
        try:
            _commit_offset(last_snapshot, None)
        except Exception as e:  # noqa: BLE001
            logger.warning("event_bus: commit_offset (recovery) falló (%s)", e)
    return recovered


# ── Loop principal ────────────────────────────────────────────────────────────

async def event_bus_worker_loop() -> None:
    """
    Loop asyncio: recovery al arrancar + consumer continuo.
    - Con Redis: XREADGROUP (push, consumer group, offset Redis + BD).
    - Sin Redis: polling de replay BD cada IDLE_POLL_SECONDS (sin pérdida).
    Salida limpia ante CancelledError.
    """
    bus = get_event_bus()
    logger.info(
        "event_bus_worker iniciado — stream=%s group=%s consumer=%s",
        STREAM_NAME, CONSUMER_GROUP, CONSUMER_NAME,
    )

    # RECOVERY de arranque (siempre, haya o no Redis)
    try:
        n = await asyncio.to_thread(_run_recovery, bus)
        if n:
            logger.info("event_bus_worker: recovery de arranque recuperó %d evento(s)", n)
    except Exception as e:  # noqa: BLE001
        logger.error("event_bus_worker: recovery de arranque falló: %s", e)

    backoff = 1.0
    while True:
        try:
            r = await asyncio.to_thread(_get_redis)
            if r is not None:
                await asyncio.to_thread(_ensure_group, r)
                processed = await asyncio.wait_for(
                    asyncio.to_thread(_consume_redis_batch, bus, r),
                    timeout=BLOCK_MS / 1000.0 + 10.0,
                )
                if processed:
                    logger.debug("event_bus_worker: %d evento(s) consumidos", processed)
                backoff = 1.0
            else:
                # BD-only: replay periódico de pendientes
                n = await asyncio.to_thread(_run_recovery, bus)
                if n:
                    logger.info("event_bus_worker [BD-only]: %d evento(s) replayed", n)
                await asyncio.sleep(IDLE_POLL_SECONDS)

        except asyncio.CancelledError:
            logger.info("event_bus_worker detenido (CancelledError).")
            return
        except asyncio.TimeoutError:
            logger.warning("event_bus_worker: timeout en ciclo de consumo")
        except Exception as e:  # noqa: BLE001
            logger.error("event_bus_worker: error en ciclo (%s). Backoff %.0fs", e, backoff)
            try:
                await asyncio.sleep(backoff)
            except asyncio.CancelledError:
                return
            backoff = min(backoff * 2, 60.0)


# ── Self-test (verificación A/B/C) ────────────────────────────────────────────

def run_self_test() -> Dict[str, Any]:
    """
    Verificación end-to-end (síncrona, sin lanzar el loop):
      (A) publish_event → snapshot durable en BD (+ stream_id si Redis)
      (B) commit_offset → event_bus_consumer_offset avanza
      (C) recovery      → un evento NO confirmado se recupera vía replay

    Devuelve dict con resultados por fase + passed global.
    """
    bus = get_event_bus()
    results: Dict[str, Any] = {}

    # ── (A) Publish ──
    pub = bus.publish_event(
        "self_test_event",
        {"probe": "gap1", "ts": "now"},
        event_category="diagnostics",
        validate=False,
    )
    snap_a = db.execute_scalar(
        "SELECT snapshot_id FROM maintenance.event_bus_snapshot WHERE event_id = ?",
        (pub["event_id"],),
    )
    results["A_publish"] = {
        "event_id": pub["event_id"],
        "snapshot_id": pub["snapshot_id"],
        "stream_id": pub["stream_id"],
        "transport": pub["transport"],
        "snapshot_in_bd": snap_a is not None,
        "passed": snap_a is not None and pub["snapshot_id"] is not None,
    }

    # ── (B) Offset tracking ──
    before = db.execute_scalar(
        "SELECT last_snapshot_id FROM maintenance.event_bus_consumer_offset "
        "WHERE stream_name=? AND consumer_group=?",
        (STREAM_NAME, CONSUMER_GROUP),
    ) or 0
    committed = _commit_offset(int(pub["snapshot_id"]), pub["stream_id"])
    after = db.execute_scalar(
        "SELECT last_snapshot_id FROM maintenance.event_bus_consumer_offset "
        "WHERE stream_name=? AND consumer_group=?",
        (STREAM_NAME, CONSUMER_GROUP),
    ) or 0
    results["B_offset_tracking"] = {
        "offset_before": int(before),
        "offset_after": int(after),
        "committed_count": committed,
        "passed": int(after) >= int(pub["snapshot_id"]) and int(after) >= int(before),
    }

    # ── (C) Recovery test (simula crash: publica SIN commit, luego replay) ──
    crash_pub = bus.publish_event(
        "self_test_crash",
        {"probe": "gap1_recovery", "uncommitted": True},
        event_category="diagnostics",
        validate=False,
    )
    # Estado tras "crash": el evento queda 'pending' (no se confirmó offset).
    status_pre = db.execute_scalar(
        "SELECT status FROM maintenance.event_bus_snapshot WHERE event_id=?",
        (crash_pub["event_id"],),
    )
    # Registrar un handler que cuenta recuperaciones de este evento
    recovered_ids: List[str] = []
    bus.register_handler("self_test_crash", lambda ev: recovered_ids.append(ev["event_id"]))
    # Ejecutar recovery (replay desde offset confirmado en B)
    n_recovered = _run_recovery(bus)
    status_post = db.execute_scalar(
        "SELECT status FROM maintenance.event_bus_snapshot WHERE event_id=?",
        (crash_pub["event_id"],),
    )
    results["C_recovery"] = {
        "crash_event_id": crash_pub["event_id"],
        "status_after_crash": status_pre,
        "events_recovered": n_recovered,
        "crash_event_replayed": crash_pub["event_id"] in recovered_ids,
        "status_after_replay": status_post,
        "passed": (status_pre == "pending"
                   and crash_pub["event_id"] in recovered_ids
                   and status_post == "delivered"),
    }

    results["passed"] = all(
        results[k]["passed"] for k in ("A_publish", "B_offset_tracking", "C_recovery")
    )
    results["stats"] = bus.stats()
    return results


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    import pprint
    pprint.pprint(run_self_test())
