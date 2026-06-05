"""
System full-status endpoint — devuelve estado de TODOS los componentes:
SQL Server, Ollama, Backend, Frontend, Workers.

Pensado para:
- Watchdog externo que consulta una sola URL
- Frontend que muestra Status page /status (pública)
- Director: visibilidad instantánea del sistema

Endpoint público (no requiere JWT) — solo metadata, sin datos sensibles.
"""
from __future__ import annotations

import asyncio
import os
import time
from datetime import datetime, timezone

import httpx
from fastapi import APIRouter

router = APIRouter(prefix="/api/v1/system", tags=["system"])


async def _check_ollama() -> dict:
    try:
        async with httpx.AsyncClient(timeout=5.0) as c:
            r = await c.get("http://127.0.0.1:11434/api/tags")
            r.raise_for_status()
            data = r.json()
            return {
                "status": "up",
                "models_count": len(data.get("models", [])),
                "latency_ms": int(r.elapsed.total_seconds() * 1000),
            }
    except Exception as e:
        # Endpoint público — no exponer detalles internos
        return {"status": "down", "error": "Ollama unreachable"}


async def _check_frontend() -> dict:
    try:
        async with httpx.AsyncClient(timeout=3.0) as c:
            r = await c.get("http://localhost:3001/")
            return {
                "status": "up" if r.status_code == 200 else "degraded",
                "http_code": r.status_code,
                "latency_ms": int(r.elapsed.total_seconds() * 1000),
            }
    except Exception as e:
        # Endpoint público — no exponer detalles internos
        return {"status": "down", "error": "Frontend unreachable"}


async def _check_sql() -> dict:
    try:
        from app.database import db
        t0 = time.monotonic()
        rows = await asyncio.to_thread(db.execute_query, "SELECT 1 AS ok", ())
        latency_ms = int((time.monotonic() - t0) * 1000)
        return {
            "status": "up" if rows else "degraded",
            "latency_ms": latency_ms,
        }
    except Exception as e:
        # Endpoint público — no exponer detalles internos
        return {"status": "down", "error": "Database unreachable"}


@router.get("/full-status")
async def full_status():
    """Estado consolidado de todos los componentes PaverOS.

    Pensado para watchdog externo + frontend status page + Director.
    Sin auth requerida (solo metadata, no datos).
    """
    sql, ollama, frontend = await asyncio.gather(
        _check_sql(), _check_ollama(), _check_frontend()
    )

    backend = {
        "status": "up",
        "uptime_seconds": int(time.time() - _backend_start_time),
        "workers_count": _get_workers_count(),
    }

    # Verdict consolidado
    all_up = all(c["status"] == "up" for c in [sql, ollama, frontend, backend])
    verdict = "operational" if all_up else "degraded"

    return {
        "verdict": verdict,
        "checked_at": datetime.now(timezone.utc).isoformat(),
        "components": {
            "sql_server": sql,
            "ollama": ollama,
            "backend_fastapi": backend,
            "frontend_vite": frontend,
        },
    }


# Backend uptime tracker (set at import time)
_backend_start_time = time.time()


def _get_workers_count() -> int:
    try:
        import asyncio
        running = [
            t for t in asyncio.all_tasks()
            if t.get_name() and "worker" in t.get_name().lower()
        ]
        return len(running)
    except Exception:
        return -1
