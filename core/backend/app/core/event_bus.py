"""GAP 1 — EVENT BUS con PRIORITY QUEUE + TTL (FINAL CRÍTICO).

Depende de Gap 3 (estabilidad del pool SQL) y Gap 2 (estabilidad del cache RLS).
Último gap del plan de remediación de 10 gaps.

Problema: el event bus original (nexus.event_bus, FIFO) procesa los eventos en
orden de llegada. Bajo carga, un evento CRÍTICO (p.ej. `rls_violation`, intento
de bypass de RLS / fail-closed) puede quedar detrás de cientos de eventos LOW
(telemetría, housekeeping) → la alerta de seguridad llega tarde. Además los
eventos viejos nunca caducan: un consumidor caído acumula backlog obsoleto que,
al reanudar, se procesa como si fuese actual (acciones sobre estado ya inválido).

Solución (doctrina cero parches, fail-closed, 100% permanente):
  1. `EventPriority` IntEnum: CRITICAL=0 < HIGH=1 < NORMAL=2 < LOW=3. El valor
     entero menor = mayor prioridad → encaja directamente con `heapq` (min-heap)
     y con `queue.PriorityQueue`, que extraen siempre el menor primero.
  2. `PrioritizedEvent` dataclass(order=True): ordena por (priority, seq). `seq`
     es un contador monótono que rompe empates con FIFO estable dentro de la
     misma prioridad y EVITA que dataclass intente comparar el `payload` (dict
     no comparable → TypeError). Solo `priority` y `seq` participan en el orden.
  3. `PrioritizedEventBus`: cola de prioridad thread-safe (lock + heapq) válida
     para los 4 workers/threads. `publish()` encola; `consume()` extrae el de
     mayor prioridad SALTANDO los expirados (TTL), que se descartan y contabilizan.
  4. TTL por evento: cada evento caduca a `enqueued_at + ttl`. Default 24 h.
     Los críticos de seguridad usan 72 h (ttl_hours=72) para sobrevivir a un
     consumidor caído un fin de semana sin perder la alerta.
  5. Fail-closed: un evento expirado NUNCA se entrega; se descarta y se cuenta en
     `expired_dropped`. `consume()` devuelve None solo cuando no queda ningún
     evento vivo (no se inventan eventos ni se entregan obsoletos).

Garantías de orden:
  - Entre prioridades distintas: SIEMPRE sale antes la prioridad más alta
    (CRITICAL antes que HIGH antes que NORMAL antes que LOW), sin importar el
    orden de publicación.
  - Dentro de la misma prioridad: FIFO estable (por `seq` monótono creciente).
"""
from __future__ import annotations

import heapq
import itertools
import logging
import threading
import time
from dataclasses import dataclass, field
from enum import IntEnum
from typing import Any, Dict, List, Optional

logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# TTL por defecto (horas) — un evento sin ttl explícito caduca en 24 h.
# Los eventos críticos de seguridad deben publicarse con ttl_hours=72.
# ---------------------------------------------------------------------------
DEFAULT_TTL_HOURS = 24


# ---------------------------------------------------------------------------
# Prioridades. IntEnum → el valor entero ES la clave de orden (menor = antes).
# CRITICAL(0) > HIGH(1) > NORMAL(2) > LOW(3) en términos de PRIORIDAD, lo que
# equivale a 0 < 1 < 2 < 3 como clave de min-heap.
# ---------------------------------------------------------------------------
class EventPriority(IntEnum):
    CRITICAL = 0
    HIGH = 1
    NORMAL = 2
    LOW = 3


@dataclass(order=True)
class PrioritizedEvent:
    """Evento ordenable por (priority, seq).

    Solo `priority` y `seq` participan en la comparación (`compare=True`); el
    resto de campos quedan fuera del orden para:
      - no intentar comparar `payload` (dict → no ordenable, lanzaría TypeError),
      - desempatar por `seq` (FIFO estable dentro de la misma prioridad).
    """

    priority: int
    seq: int
    topic: str = field(compare=False, default="")
    payload: Dict[str, Any] = field(compare=False, default_factory=dict)
    enqueued_at: float = field(compare=False, default=0.0)
    expires_at: float = field(compare=False, default=float("inf"))

    def is_expired(self, now: Optional[float] = None) -> bool:
        return self.expires_at <= (now if now is not None else time.time())


class PrioritizedEventBus:
    """Bus de eventos con cola de prioridad thread-safe y TTL por evento.

    Implementado sobre `heapq` + `threading.Lock` (válido para los 4 workers).
    No usa `queue.PriorityQueue` directamente para poder inspeccionar/saltar
    eventos expirados y exponer estadísticas deterministas sin bloqueos extra.
    """

    def __init__(self, default_ttl_hours: int = DEFAULT_TTL_HOURS) -> None:
        self._heap: List[PrioritizedEvent] = []
        self._lock = threading.Lock()
        self._seq = itertools.count()  # contador monótono (FIFO tie-break)
        self._default_ttl_hours = default_ttl_hours
        self._stats = {
            "published": 0,
            "consumed": 0,
            "expired_dropped": 0,
        }

    # -- Productor --------------------------------------------------------
    def publish(
        self,
        topic: str,
        payload: Dict[str, Any],
        priority: EventPriority = EventPriority.NORMAL,
        ttl_hours: Optional[float] = None,
    ) -> PrioritizedEvent:
        """Encola un evento. Devuelve el `PrioritizedEvent` creado.

        `priority`  → EventPriority (CRITICAL/HIGH/NORMAL/LOW).
        `ttl_hours` → vida del evento en horas; si None usa el default (24 h).
                      Pasar 72 para alertas críticas de seguridad.
        """
        if ttl_hours is None:
            ttl_hours = self._default_ttl_hours
        now = time.time()
        expires_at = (
            float("inf") if ttl_hours is None else now + (ttl_hours * 3600.0)
        )
        event = PrioritizedEvent(
            priority=int(priority),
            seq=next(self._seq),
            topic=topic,
            payload=payload,
            enqueued_at=now,
            expires_at=expires_at,
        )
        with self._lock:
            heapq.heappush(self._heap, event)
            self._stats["published"] += 1
        return event

    # -- Consumidor -------------------------------------------------------
    def consume(self, now: Optional[float] = None) -> Optional[PrioritizedEvent]:
        """Extrae y devuelve el evento VIVO de mayor prioridad.

        Salta (descarta) los eventos expirados, contabilizándolos en
        `expired_dropped`. Devuelve None si no queda ningún evento vivo
        (fail-closed: nunca devuelve un evento obsoleto).
        """
        if now is None:
            now = time.time()
        with self._lock:
            while self._heap:
                event = heapq.heappop(self._heap)
                if event.is_expired(now):
                    self._stats["expired_dropped"] += 1
                    continue
                self._stats["consumed"] += 1
                return event
            return None

    # -- Mantenimiento / utilidades --------------------------------------
    def purge_expired(self, now: Optional[float] = None) -> int:
        """Elimina proactivamente todos los eventos expirados. Devuelve cuántos."""
        if now is None:
            now = time.time()
        with self._lock:
            alive = [e for e in self._heap if not e.is_expired(now)]
            dropped = len(self._heap) - len(alive)
            if dropped:
                heapq.heapify(alive)
                self._heap = alive
                self._stats["expired_dropped"] += dropped
            return dropped

    def __len__(self) -> int:
        with self._lock:
            return len(self._heap)

    def stats(self) -> Dict[str, Any]:
        with self._lock:
            return {
                "backend": "heapq-priority-inmem",
                "pending": len(self._heap),
                "priority_levels": len(EventPriority),
                "default_ttl_hours": self._default_ttl_hours,
                **dict(self._stats),
            }


# Instancia compartida por proceso (cada worker tiene la suya).
_bus = PrioritizedEventBus()


# ---------------------------------------------------------------------------
# Helpers a nivel de módulo (API funcional cómoda, espejo de rls_cache).
# ---------------------------------------------------------------------------
def publish(
    topic: str,
    payload: Dict[str, Any],
    priority: EventPriority = EventPriority.NORMAL,
    ttl_hours: Optional[float] = None,
) -> PrioritizedEvent:
    return _bus.publish(topic, payload, priority=priority, ttl_hours=ttl_hours)


def consume(now: Optional[float] = None) -> Optional[PrioritizedEvent]:
    return _bus.consume(now=now)


def purge_expired(now: Optional[float] = None) -> int:
    return _bus.purge_expired(now=now)


def stats() -> Dict[str, Any]:
    return _bus.stats()


def get_bus() -> PrioritizedEventBus:
    return _bus
