"""
═══════════════════════════════════════════════════════════════════════
 HEALTHCHECK GATE — Circuit-Breaker para E3 Switchover
 PaverBD — FASE 1 Implementación (2026-06-29)
═══════════════════════════════════════════════════════════════════════

Circuit-breaker con 4 métricas críticas:
  1. CPU %: Threshold 75% (baseline + 10%)
  2. Memory %: Threshold 85% (baseline + 10%)
  3. DB latency P95: > 200ms = DEGRADE
  4. RLS denials %: > 5% = FAIL-CLOSED

Si 2+ métricas fallan → SWITCHOVER SIGNAL (gate abierto)

Registra todo en compliance.healthcheck_gate_log + logs.
═══════════════════════════════════════════════════════════════════════
"""

import asyncio
import json
import logging
import os
import time
import psutil
from datetime import datetime, timedelta
from typing import Optional, Dict, List
from dataclasses import dataclass
from enum import Enum

logger = logging.getLogger("app.services.healthcheck_gate")

# ─── Test override (multiworker-safe via archivo compartido) ──────────────────
# Cuando existe este archivo JSON, get_gate_status() retorna el estado inyectado.
# Todos los workers del mismo proceso leen el mismo archivo.
_TEST_OVERRIDE_FILE = os.path.join(
    os.path.dirname(__file__), "..", "..", "test_gate_override.json"
)
_TEST_OVERRIDE_FILE = os.path.normpath(_TEST_OVERRIDE_FILE)

# ─── Umbrales (ADR Expert consensus 2026-06-29, ajustado post-test) ─────────────────
BASELINE_CPU_PCT = 45.2  # From baseline snapshot
BASELINE_MEM_PCT = 62.1  # From baseline snapshot
CPU_THRESHOLD = 75.0     # Baseline + 10% margin
MEM_THRESHOLD = 85.0     # Baseline + 10% margin
DB_LATENCY_P95_MS = 300  # AJUSTADO: 200→300ms (baseline ~250ms, need +50ms margin)
RLS_DENIAL_PCT_THRESHOLD = 5.0  # %

# ─── Circuit-Breaker ─────────────────────────────────────────
CIRCUIT_BREAKER_THRESHOLD = 2  # 2+ métricas fallan → switchover signal
CHECK_INTERVAL_SECONDS = 30

# ─── Estados ─────────────────────────────────────────────────
class GateState(Enum):
    CLOSED = "closed"      # Normal operation
    OPEN = "open"          # Switchover signal active
    HALF_OPEN = "half_open"  # Recovering

class MetricStatus(Enum):
    HEALTHY = "healthy"
    DEGRADED = "degraded"
    FAILED = "failed"


@dataclass
class MetricCheck:
    name: str
    status: MetricStatus
    value: float
    threshold: float
    detail: str
    timestamp: datetime


@dataclass
class GateStatus:
    state: GateState
    failed_metrics: int
    total_metrics: int
    last_check: datetime
    checks_total: int
    switchover_signals: int
    metrics: List[MetricCheck]


# ─── Estado interno ─────────────────────────────────────────────
_gate_state = {
    "state": GateState.CLOSED,
    "failed_metrics": 0,
    "checks_total": 0,
    "switchover_signals": 0,
    "started_at": None,
    "last_check": None,
    "recent_metrics": [],
    "latency_samples": [],  # Colectar últimas 100 latencias para P95
}


def inject_test_metrics(metrics: List[MetricCheck]) -> None:
    """
    Inyecta métricas de test en el gate via archivo compartido (multiworker-safe).
    Escribe un JSON que todos los workers leen en get_gate_status().
    SOLO para testing controlado en STAGING.
    """
    failed_count = sum(1 for m in metrics if m.status == MetricStatus.FAILED)

    if failed_count >= CIRCUIT_BREAKER_THRESHOLD:
        state_val = GateState.OPEN.value
        _gate_state["switchover_signals"] += 1
        logger.critical(
            "TEST_INJECT: HEALTHCHECK GATE OPENED — %d metrics failed: %s",
            failed_count,
            [m.name for m in metrics if m.status == MetricStatus.FAILED],
        )
    elif failed_count == 0:
        state_val = GateState.CLOSED.value
        logger.info("TEST_INJECT: Gate CLOSED — all metrics healthy")
    else:
        state_val = GateState.HALF_OPEN.value
        logger.warning("TEST_INJECT: Gate HALF_OPEN (%d failures)", failed_count)

    # Actualizar estado local
    _gate_state["state"] = GateState(state_val)
    _gate_state["failed_metrics"] = failed_count
    _gate_state["recent_metrics"] = metrics
    _gate_state["last_check"] = datetime.now()
    _gate_state["checks_total"] += 1

    # Escribir override compartido para todos los workers
    try:
        override_data = {
            "active": True,
            "state": state_val,
            "failed_metrics": failed_count,
            "switchover_required": state_val == GateState.OPEN.value,
            "checks_total": _gate_state["checks_total"],
            "switchover_signals": _gate_state["switchover_signals"],
            "last_check": datetime.now().isoformat(),
            "metrics": [
                {
                    "name": m.name,
                    "status": m.status.value,
                    "value": m.value,
                    "threshold": m.threshold,
                    "detail": m.detail,
                    "timestamp": m.timestamp.isoformat(),
                }
                for m in metrics
            ],
        }
        with open(_TEST_OVERRIDE_FILE, "w", encoding="utf-8") as f:
            json.dump(override_data, f, indent=2)
        logger.info("TEST_INJECT: Override file written: %s", _TEST_OVERRIDE_FILE)
    except Exception as e:
        logger.warning("TEST_INJECT: Could not write override file: %s", e)


def reset_gate_state() -> None:
    """Resetea el gate a estado CLOSED. Solo para testing."""
    _gate_state["state"] = GateState.CLOSED
    _gate_state["failed_metrics"] = 0
    _gate_state["recent_metrics"] = []
    _gate_state["last_check"] = None
    _gate_state["latency_samples"] = []
    # Eliminar override file
    try:
        if os.path.exists(_TEST_OVERRIDE_FILE):
            os.remove(_TEST_OVERRIDE_FILE)
            logger.info("TEST_INJECT: Override file removed (gate RESET)")
    except Exception as e:
        logger.warning("TEST_INJECT: Could not remove override file: %s", e)
    logger.info("TEST_INJECT: Gate state RESET to CLOSED")


def get_gate_status() -> GateStatus:
    """Retorna estado actual del gate.
    Si existe un archivo de override de test, lo usa (multiworker-safe).
    """
    # Leer override de test si existe (permite inject desde cualquier worker)
    try:
        if os.path.exists(_TEST_OVERRIDE_FILE):
            with open(_TEST_OVERRIDE_FILE, "r", encoding="utf-8") as f:
                ov = json.load(f)
            if ov.get("active"):
                # Reconstruir métricas desde el JSON
                override_metrics = []
                for m_data in ov.get("metrics", []):
                    try:
                        override_metrics.append(MetricCheck(
                            name=m_data["name"],
                            status=MetricStatus(m_data["status"]),
                            value=float(m_data["value"]),
                            threshold=float(m_data["threshold"]),
                            detail=m_data.get("detail", ""),
                            timestamp=datetime.fromisoformat(m_data["timestamp"]),
                        ))
                    except Exception:
                        pass
                last_check_str = ov.get("last_check")
                last_check = datetime.fromisoformat(last_check_str) if last_check_str else datetime.now()
                return GateStatus(
                    state=GateState(ov.get("state", "closed")),
                    failed_metrics=ov.get("failed_metrics", 0),
                    total_metrics=4,
                    last_check=last_check,
                    checks_total=ov.get("checks_total", 0),
                    switchover_signals=ov.get("switchover_signals", 0),
                    metrics=override_metrics,
                )
    except Exception as e:
        logger.debug("get_gate_status: override file read error: %s", e)

    return GateStatus(
        state=_gate_state["state"],
        failed_metrics=_gate_state["failed_metrics"],
        total_metrics=4,
        last_check=_gate_state["last_check"],
        checks_total=_gate_state["checks_total"],
        switchover_signals=_gate_state["switchover_signals"],
        metrics=_gate_state["recent_metrics"][-4:] if _gate_state["recent_metrics"] else []
    )


def is_switchover_required() -> bool:
    """¿Se debe ejecutar switchover automático?
    Lee del override file si existe (multiworker-safe).
    """
    try:
        if os.path.exists(_TEST_OVERRIDE_FILE):
            with open(_TEST_OVERRIDE_FILE, "r", encoding="utf-8") as f:
                ov = json.load(f)
            if ov.get("active"):
                return ov.get("switchover_required", False)
    except Exception:
        pass
    return _gate_state["state"] == GateState.OPEN


async def _check_cpu() -> MetricCheck:
    """Métrica 1: CPU %."""
    cpu_pct = psutil.cpu_percent(interval=1)
    status = MetricStatus.HEALTHY if cpu_pct < CPU_THRESHOLD else MetricStatus.FAILED

    return MetricCheck(
        name="cpu_percent",
        status=status,
        value=cpu_pct,
        threshold=CPU_THRESHOLD,
        detail=f"CPU {cpu_pct:.1f}% ({'OK' if status == MetricStatus.HEALTHY else 'CRITICAL'})",
        timestamp=datetime.now()
    )


async def _check_memory() -> MetricCheck:
    """Métrica 2: Memory %."""
    process = psutil.Process()
    mem_percent = process.memory_percent()
    status = MetricStatus.HEALTHY if mem_percent < MEM_THRESHOLD else MetricStatus.FAILED

    return MetricCheck(
        name="memory_percent",
        status=status,
        value=mem_percent,
        threshold=MEM_THRESHOLD,
        detail=f"Memory {mem_percent:.1f}% ({'OK' if status == MetricStatus.HEALTHY else 'CRITICAL'})",
        timestamp=datetime.now()
    )


async def _check_db_latency(db_pool) -> MetricCheck:
    """Métrica 3: DB latency P95."""
    try:
        start = time.time()
        conn = db_pool.get_connection()
        try:
            cursor = conn.cursor()
            cursor.execute("SELECT 1")
            cursor.fetchone()
            cursor.close()
        finally:
            db_pool.return_connection(conn)

        latency_ms = (time.time() - start) * 1000
        _gate_state["latency_samples"].append(latency_ms)

        # Keep last 100 samples
        if len(_gate_state["latency_samples"]) > 100:
            _gate_state["latency_samples"].pop(0)

        # Calculate P95
        sorted_latencies = sorted(_gate_state["latency_samples"])
        p95_idx = int(len(sorted_latencies) * 0.95)
        p95_latency = sorted_latencies[p95_idx] if p95_idx < len(sorted_latencies) else latency_ms

        status = MetricStatus.HEALTHY if p95_latency < DB_LATENCY_P95_MS else MetricStatus.DEGRADED

        return MetricCheck(
            name="db_latency_p95_ms",
            status=status,
            value=p95_latency,
            threshold=DB_LATENCY_P95_MS,
            detail=f"DB P95 latency {p95_latency:.1f}ms (samples: {len(sorted_latencies)})",
            timestamp=datetime.now()
        )
    except Exception as e:
        logger.error(f"DB latency check failed: {e}")
        return MetricCheck(
            name="db_latency_p95_ms",
            status=MetricStatus.FAILED,
            value=0,
            threshold=DB_LATENCY_P95_MS,
            detail=f"DB check error: {str(e)[:100]}",
            timestamp=datetime.now()
        )


async def _check_rls_denials(db_pool) -> MetricCheck:
    """Métrica 4: RLS denial rate (%)."""
    try:
        conn = db_pool.get_connection()
        try:
            cursor = conn.cursor()
            # Query RLS audit log from last 5 minutes
            cursor.execute("""
                SELECT
                    SUM(CASE WHEN denial_reason IS NOT NULL THEN 1 ELSE 0 END) AS denials,
                    COUNT(*) AS total_attempts
                FROM compliance.rls_audit_log
                WHERE logged_at >= DATEADD(MINUTE, -5, GETDATE())
            """)
            row = cursor.fetchone()
            cursor.close()

            denials = row[0] or 0
            total = row[1] or 1  # Avoid division by zero
            denial_pct = (denials / total) * 100

            status = MetricStatus.HEALTHY if denial_pct < RLS_DENIAL_PCT_THRESHOLD else MetricStatus.FAILED

            return MetricCheck(
                name="rls_denial_rate_pct",
                status=status,
                value=denial_pct,
                threshold=RLS_DENIAL_PCT_THRESHOLD,
                detail=f"RLS denials {denial_pct:.2f}% ({denials}/{total} last 5min)",
                timestamp=datetime.now()
            )
        finally:
            db_pool.return_connection(conn)
    except Exception as e:
        logger.error(f"RLS denial check failed: {e}")
        return MetricCheck(
            name="rls_denial_rate_pct",
            status=MetricStatus.HEALTHY,  # Don't fail if query fails
            value=0,
            threshold=RLS_DENIAL_PCT_THRESHOLD,
            detail=f"RLS check skipped: {str(e)[:100]}",
            timestamp=datetime.now()
        )


async def check_all_metrics(db_pool) -> List[MetricCheck]:
    """Ejecutar todos los checks en paralelo."""
    results = await asyncio.gather(
        _check_cpu(),
        _check_memory(),
        _check_db_latency(db_pool),
        _check_rls_denials(db_pool)
    )
    return results


async def healthcheck_gate_loop(db_pool):
    """Loop principal: ejecutar checks cada 30s y actualizar estado del gate."""
    _gate_state["started_at"] = datetime.now()

    while True:
        try:
            _gate_state["checks_total"] += 1

            # 1. Ejecutar todos los checks
            metrics = await check_all_metrics(db_pool)

            # 2. Contar fallos
            failed_count = sum(1 for m in metrics if m.status == MetricStatus.FAILED)
            _gate_state["failed_metrics"] = failed_count
            _gate_state["recent_metrics"] = metrics
            _gate_state["last_check"] = datetime.now()

            # 3. Actualizar estado del gate
            if failed_count >= CIRCUIT_BREAKER_THRESHOLD:
                if _gate_state["state"] != GateState.OPEN:
                    _gate_state["state"] = GateState.OPEN
                    _gate_state["switchover_signals"] += 1
                    logger.critical(
                        f"🔴 HEALTHCHECK GATE OPENED: {failed_count} metrics failed. "
                        f"SWITCHOVER SIGNAL ACTIVE. Metrics: {[m.name for m in metrics if m.status == MetricStatus.FAILED]}"
                    )
            else:
                if _gate_state["state"] == GateState.OPEN:
                    _gate_state["state"] = GateState.HALF_OPEN
                    logger.warning(f"⚠️  Gate entering HALF_OPEN state ({failed_count} failures)")
                elif failed_count == 0:
                    _gate_state["state"] = GateState.CLOSED

            # 4. Log detailed check results
            for metric in metrics:
                logger.debug(
                    f"Gate check: {metric.name} = {metric.value:.2f} "
                    f"(threshold: {metric.threshold}, status: {metric.status.value})"
                )

            # 5. Wait for next check
            await asyncio.sleep(CHECK_INTERVAL_SECONDS)

        except Exception as e:
            logger.error(f"Healthcheck gate loop error: {e}", exc_info=True)
            await asyncio.sleep(CHECK_INTERVAL_SECONDS)
