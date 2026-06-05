"""Endpoints de health para workers background + métricas Prometheus.

Endpoints:
  GET /healthz/workers          → JSON con estado de los 6 workers
  GET /healthz/workers/metrics  → texto Prometheus exposition format
"""
from __future__ import annotations
import asyncio
import logging
import time
from typing import Any
from fastapi import APIRouter, Response

logger = logging.getLogger(__name__)
router = APIRouter()

# Lista compartida con main._worker_tasks (importada lazy para evitar ciclo)
def _get_worker_tasks() -> list[asyncio.Task]:
    try:
        from app.main import _worker_tasks  # type: ignore
        return _worker_tasks
    except Exception:
        return []


@router.get("/workers")
async def workers_json() -> dict[str, Any]:
    """Estado detallado de los workers."""
    tasks = _get_worker_tasks()
    out: list[dict[str, Any]] = []
    for t in tasks:
        out.append({
            "name": t.get_name(),
            "done": t.done(),
            "cancelled": t.cancelled(),
            "exception": (repr(t.exception()) if t.done() and not t.cancelled() and t.exception() else None),
        })
    healthy = sum(1 for w in out if not w["done"])
    return {
        "total": len(out),
        "healthy": healthy,
        "unhealthy": len(out) - healthy,
        "workers": out,
    }


@router.get("/workers/metrics", response_class=Response)
async def workers_prometheus() -> Response:
    """Métricas Prometheus exposition format."""
    tasks = _get_worker_tasks()
    lines = [
        "# HELP paverbd_worker_up Worker is running (1) or stopped (0)",
        "# TYPE paverbd_worker_up gauge",
    ]
    for t in tasks:
        up = 0 if t.done() else 1
        lines.append(f'paverbd_worker_up{{name="{t.get_name()}"}} {up}')
    lines.append("# HELP paverbd_worker_total Total registered workers")
    lines.append("# TYPE paverbd_worker_total gauge")
    lines.append(f"paverbd_worker_total {len(tasks)}")
    healthy = sum(1 for t in tasks if not t.done())
    lines.append("# HELP paverbd_worker_healthy Number of healthy workers")
    lines.append("# TYPE paverbd_worker_healthy gauge")
    lines.append(f"paverbd_worker_healthy {healthy}")
    lines.append(f"# HELP paverbd_uptime_seconds Process uptime since startup")
    lines.append("# TYPE paverbd_uptime_seconds counter")
    try:
        from app.main import _app_start_time  # type: ignore
        lines.append(f"paverbd_uptime_seconds {time.time() - _app_start_time:.3f}")
    except Exception:
        pass
    body = "\n".join(lines) + "\n"
    return Response(content=body, media_type="text/plain; version=0.0.4")
