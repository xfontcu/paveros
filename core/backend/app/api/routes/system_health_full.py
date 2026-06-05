"""System health full audit endpoint — Director on-demand.

POST /system/health/full
  Ejecuta verify_all_invariants + audit_query_performance bajo demanda.
  Director triggear desde dashboard sin shell.

Devuelve último report JSON cacheado si existe (<5min) o ejecuta nuevo.

Acceso: require_security_level(5)+
"""
import asyncio
import json
import logging
import subprocess
import sys
from datetime import datetime
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException

from app.api.dependencies import require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

AUDITS_DIR = Path("F:/PaverOS/audits")
SCRIPT_VERIFY = Path("F:/PaverOS/backend/scripts/invariants/verify_all_invariants.py")
SCRIPT_AUDIT_PERF = Path("F:/PaverOS/backend/scripts/invariants/audit_query_performance.py")
CACHE_TTL_SECONDS = 300  # 5min


def _latest_report(prefix: str) -> dict | None:
    """Returns latest JSON report matching prefix-*-*.json if exists + fresh <5min."""
    if not AUDITS_DIR.exists():
        return None
    candidates = sorted(AUDITS_DIR.glob(f"*-{prefix}.json"), reverse=True)
    if not candidates:
        return None
    latest = candidates[0]
    age_seconds = (datetime.now().timestamp() - latest.stat().st_mtime)
    if age_seconds > CACHE_TTL_SECONDS:
        return None  # cache expired
    try:
        return json.loads(latest.read_text(encoding="utf-8"))
    except Exception:
        return None


async def _run_script_async(script_path: Path) -> dict:
    """Ejecuta script Python en subprocess + retorna dict resultado."""
    if not script_path.exists():
        return {"error": f"Script not found: {script_path}"}

    try:
        proc = await asyncio.create_subprocess_exec(
            sys.executable, str(script_path),
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
            cwd=str(script_path.parent.parent),  # backend dir
        )
        stdout, stderr = await asyncio.wait_for(proc.communicate(), timeout=120)
        return {
            "exit_code": proc.returncode,
            "stdout_tail": stdout.decode("utf-8", errors="replace")[-2000:],
            "stderr_tail": stderr.decode("utf-8", errors="replace")[-500:] if stderr else "",
        }
    except asyncio.TimeoutError:
        return {"error": "script timeout >120s"}
    except Exception as exc:
        return {"error": f"{type(exc).__name__}: {exc}"}


@router.post("/system/health/full", tags=["System Health Full"])
@catch_api_errors
async def health_full_audit(
    force_refresh: bool = False,
    current_user: dict = Depends(require_security_level(5)),
):
    """Ejecuta full audit BD perfecta. Devuelve verify + perf consolidado."""
    started = datetime.utcnow()

    # Cached unless force_refresh
    if not force_refresh:
        verify_cached = _latest_report("verify-all-invariants")
        perf_cached = _latest_report("bd-performance-audit")
        if verify_cached and perf_cached:
            return {
                "source": "cached",
                "verify": verify_cached,
                "performance": perf_cached,
                "served_at": datetime.utcnow().isoformat() + "Z",
            }

    # Run scripts in parallel
    verify_task = _run_script_async(SCRIPT_VERIFY)
    perf_task = _run_script_async(SCRIPT_AUDIT_PERF)
    verify_result, perf_result = await asyncio.gather(verify_task, perf_task)

    # Try load fresh reports just generated
    verify_report = _latest_report("verify-all-invariants") or {"raw": verify_result}
    perf_report = _latest_report("bd-performance-audit") or {"raw": perf_result}

    elapsed_seconds = (datetime.utcnow() - started).total_seconds()

    return {
        "source": "freshly_executed",
        "execution_seconds": elapsed_seconds,
        "verify": verify_report,
        "performance": perf_report,
        "verify_exit_code": verify_result.get("exit_code"),
        "perf_exit_code": perf_result.get("exit_code"),
        "for_user": current_user.get("email", "unknown"),
    }


@router.get("/system/health/full/latest", tags=["System Health Full"])
@catch_api_errors
async def health_full_latest(
    current_user: dict = Depends(require_security_level(5)),
):
    """Devuelve últimos reportes cached sin re-ejecutar."""
    verify = _latest_report("verify-all-invariants")
    perf = _latest_report("bd-performance-audit")
    return {
        "verify": verify or {"available": False},
        "performance": perf or {"available": False},
    }
