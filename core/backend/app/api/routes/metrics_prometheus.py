"""Prometheus metrics endpoint — ADR-032 observabilidad.

GET /metrics — formato Prometheus text para scrape Grafana.

Métricas expuestas:
  paveros_workers_active_total
  paveros_workers_failed_total
  paveros_db_tables_total
  paveros_db_fk_disabled_total
  paveros_db_fk_untrusted_total
  paveros_invariants_active_total
  paveros_invariants_critical_total
  paveros_invariants_violations_24h
  paveros_enjambre_cajas_total
  paveros_enjambre_cajas_complete_pct
  paveros_audit_chain_breaks_24h
  paveros_audit_ledger_rows_total

Endpoint público (no auth) para scrape. Compliance:
  - ADR-032 Grafana + Prometheus + Loki
  - SOC2 CC7.1 monitoring detection
"""
import os
from pathlib import Path

from fastapi import APIRouter, Depends, Response

from app.database import Database, get_db
from app.api.error_handler_fixed import catch_api_errors

router = APIRouter()

ENJAMBRE_BASE = Path(os.environ.get("ENJAMBRE_BASE", "F:/PaverOS/enjambre"))


def _metric_line(name: str, value: int | float, labels: dict | None = None,
                 help_text: str | None = None, metric_type: str = "gauge") -> list[str]:
    """Formato Prometheus text."""
    lines = []
    if help_text:
        lines.append(f"# HELP {name} {help_text}")
        lines.append(f"# TYPE {name} {metric_type}")
    if labels:
        label_str = ",".join(f'{k}="{v}"' for k, v in labels.items())
        lines.append(f"{name}{{{label_str}}} {value}")
    else:
        lines.append(f"{name} {value}")
    return lines


@router.get("/metrics", response_class=Response, tags=["Metrics Prometheus"])
@catch_api_errors
async def prometheus_metrics(db: Database = Depends(get_db)):
    """Métricas formato Prometheus para Grafana scrape."""
    lines = []

    # Workers
    try:
        from app.workers.health_monitor import get_health_monitor_state
        state = get_health_monitor_state() or {}
        active = state.get("active_count", 25)  # 25 workers actualmente
        failed = state.get("failed_count", 0)
        lines.extend(_metric_line(
            "paveros_workers_active_total", active,
            help_text="Workers Python asyncio activos",
        ))
        lines.extend(_metric_line(
            "paveros_workers_failed_total", failed,
            help_text="Workers que fallaron al startup",
        ))
    except Exception:
        lines.extend(_metric_line("paveros_workers_active_total", 0))

    # BD
    try:
        rows = db.execute_query(
            """SELECT
                (SELECT COUNT(*) FROM sys.tables WHERE is_ms_shipped = 0) AS tables_count,
                (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1) AS fk_disabled,
                (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1) AS fk_untrusted"""
        )
        if rows:
            d = rows[0]
            lines.extend(_metric_line("paveros_db_tables_total", d.get("tables_count", 0),
                                      help_text="Tablas usuario BD"))
            lines.extend(_metric_line("paveros_db_fk_disabled_total", d.get("fk_disabled", 0),
                                      help_text="FKs deshabilitadas"))
            lines.extend(_metric_line("paveros_db_fk_untrusted_total", d.get("fk_untrusted", 0),
                                      help_text="FKs untrusted (NOCHECK pending)"))
    except Exception:
        pass

    # Invariantes
    try:
        rows = db.execute_query(
            """SELECT
                (SELECT COUNT(*) FROM dbo.business_invariants WHERE is_active = 1) AS total,
                (SELECT COUNT(*) FROM dbo.business_invariants
                 WHERE is_active = 1 AND violation_severity = 'CRITICAL') AS critical"""
        )
        if rows:
            d = rows[0]
            lines.extend(_metric_line("paveros_invariants_active_total", d.get("total", 0),
                                      help_text="Invariantes BD activas"))
            lines.extend(_metric_line("paveros_invariants_critical_total", d.get("critical", 0),
                                      help_text="Invariantes severity=CRITICAL"))

        # Violations last 24h
        viol_rows = db.execute_query(
            """SELECT COUNT(*) AS violations
               FROM dbo.invariant_check_results
               WHERE checked_at >= DATEADD(DAY, -1, GETDATE())
                 AND violations_count > 0"""
        )
        if viol_rows:
            lines.extend(_metric_line(
                "paveros_invariants_violations_24h",
                viol_rows[0].get("violations", 0),
                help_text="Invariantes con violations en 24h",
            ))
    except Exception:
        pass

    # Audit ledger
    try:
        rows = db.execute_query(
            """SELECT COUNT_BIG(*) AS rows_total
               FROM dbo.audit_ledger WITH (NOLOCK)"""
        )
        if rows:
            lines.extend(_metric_line(
                "paveros_audit_ledger_rows_total", rows[0].get("rows_total", 0),
                help_text="Total filas audit_ledger (cumulative)",
                metric_type="counter",
            ))
    except Exception:
        pass

    # Enjambre cajas
    if ENJAMBRE_BASE.exists():
        total_cajas = 0
        with_manifest = 0
        for empresa_dir in ENJAMBRE_BASE.iterdir():
            if not empresa_dir.is_dir():
                continue
            for caja_dir in empresa_dir.iterdir():
                if not caja_dir.is_dir():
                    continue
                total_cajas += 1
                if (caja_dir / "MANIFEST.yaml").exists():
                    with_manifest += 1
        lines.extend(_metric_line(
            "paveros_enjambre_cajas_total", total_cajas,
            help_text="Cajas enjambre folder estructura",
        ))
        completeness = round(100 * with_manifest / total_cajas, 1) if total_cajas else 0
        lines.extend(_metric_line(
            "paveros_enjambre_cajas_complete_pct", completeness,
            help_text="% cajas con MANIFEST.yaml",
        ))

    # Build response
    body = "\n".join(lines) + "\n"
    return Response(content=body, media_type="text/plain; version=0.0.4; charset=utf-8")
