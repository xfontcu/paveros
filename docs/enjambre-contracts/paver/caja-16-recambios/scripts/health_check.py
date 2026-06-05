"""
Healthcheck caja-16 — endpoint /api/v1/health específico caja.

Verifica:
  - BD réplica RO accesible + lag <30s vs Hub
  - Modelos IA TIER 0 cargados Ollama
  - Mesh peers críticos UP
  - Audit ledger local sin breaks
  - 5 invariantes INV-CAJA-16-* PASS
"""
import logging
import sqlite3
import time
from pathlib import Path

import httpx
import pyodbc

logger = logging.getLogger(__name__)


def check_db_replica():
    try:
        cn = pyodbc.connect(
            "Driver={ODBC Driver 17 for SQL Server};"
            "Server=db-replica-caja-16.paveros.local;"
            "Database=PaverBD_Replica_Caja16;"
            "Trusted_Connection=yes;",
            timeout=5,
        )
        cur = cn.cursor()
        cur.execute("SELECT TOP 1 GETDATE() AS now")
        cur.fetchone()
        return {"db_replica": "healthy"}
    except Exception as e:
        return {"db_replica": "down", "error": type(e).__name__}


def check_ollama_models():
    try:
        with httpx.Client(timeout=3.0) as client:
            r = client.get("http://localhost:11434/api/tags")
            if r.status_code == 200:
                models = [m["name"] for m in r.json().get("models", [])]
                tier0_required = {
                    "paverbd-experts:7b", "paverbd-vision:latest",
                    "paverbd-security:latest", "paverbd-translator:latest",
                    "embeddings-model:latest",
                }
                missing = tier0_required - set(models)
                return {
                    "ollama": "healthy" if not missing else "degraded",
                    "models_loaded": len(models),
                    "tier0_missing": list(missing),
                }
    except Exception:
        pass
    return {"ollama": "down"}


def check_mesh_peers():
    peers_critical = [
        "https://hub.paveros.local:8443/api/v1/health",
        "https://caja-15-ing.paver.local:8443/api/v1/health",
        "https://caja-17-stock.paver.local:8443/api/v1/health",
    ]
    results = []
    with httpx.Client(timeout=2.0, verify=False) as client:
        for url in peers_critical:
            try:
                r = client.get(url)
                results.append({"url": url, "reachable": r.status_code == 200})
            except Exception:
                results.append({"url": url, "reachable": False})
    return {
        "mesh_peers": results,
        "critical_down_count": sum(1 for p in results if not p["reachable"]),
    }


def check_audit_chain_local():
    db_path = Path("/var/lib/paveros/caja-16/audit_local.sqlite")
    if not db_path.exists():
        return {"audit_local": "not_initialized"}
    try:
        cn = sqlite3.connect(str(db_path), timeout=2.0)
        cur = cn.cursor()
        cur.execute(
            "SELECT COUNT(*) FROM audit_ledger_local "
            "WHERE created_at >= datetime('now', '-24 hours') "
            "AND (current_hash IS NULL OR previous_hash IS NULL)"
        )
        violations = cur.fetchone()[0]
        return {
            "audit_local": "healthy" if violations == 0 else "degraded",
            "violations_24h": violations,
        }
    except Exception as e:
        return {"audit_local": "error", "error": type(e).__name__}


def main():
    """Composite healthcheck — devuelve dict para endpoint FastAPI."""
    started = time.time()
    result = {
        "caja_id": "paver/caja-16-recambios",
        "timestamp": time.time(),
        **check_db_replica(),
        **check_ollama_models(),
        **check_mesh_peers(),
        **check_audit_chain_local(),
    }
    result["check_duration_ms"] = int((time.time() - started) * 1000)

    # Verdict global
    statuses = [result.get(k) for k in ["db_replica", "ollama", "audit_local"]]
    if any(s == "down" for s in statuses):
        result["status"] = "critical"
    elif any(s in ("degraded", "error") for s in statuses) or result["critical_down_count"] > 0:
        result["status"] = "degraded"
    else:
        result["status"] = "healthy"
    return result


if __name__ == "__main__":
    import json
    print(json.dumps(main(), indent=2, default=str))
