"""Rutas API para Dashboard de Mantenimiento BD — PaverBD
Visibilidad completa del estado de la base de datos: health checks,
agent jobs, crecimiento por schema, tablas grandes, backups, indices fragmentados.
Mig 167: bd_alerts (alertas automaticas), monthly_report.
"""
import logging
from typing import Optional
from fastapi import APIRouter, Depends, HTTPException, Query
from app.database import Database, get_db
from app.schemas.maintenance import ScheduleUpdate
from app.api.dependencies import get_current_user, require_permission, require_security_level
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# ══════════════════════════════════════════════════════════════
# GET /maintenance-bd/bd-status — Estado completo de la BD
# ══════════════════════════════════════════════════════════════

@router.get("/bd-status")
@catch_api_errors
def get_bd_status(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("admin.read")),
):
    """Estado completo de la BD para dashboard de mantenimiento."""

    # 1. Ultimo health check desde maintenance.maintenance_log
    last_health = []
    try:
        last_health = db.execute_query("""
            SELECT TOP 1 id, task_type AS operation_type, start_time AS started_at,
                   end_time AS completed_at, duration_sec AS duration_seconds,
                   details AS result_summary, result AS status
            FROM maintenance.maintenance_log
            WHERE task_type = 'health_check'
            ORDER BY start_time DESC
        """)
    except (KeyError, IndexError, ValueError):
        logger.debug("maintenance_log query data error")
    except Exception as e:
        logger.warning("maintenance_log query unavailable")

    # 2. Estado de los SQL Agent Jobs
    jobs = []
    try:
        jobs = db.execute_query("""
            SELECT j.name,
                   CASE WHEN ja.run_status = 1 THEN 'success'
                        WHEN ja.run_status = 0 THEN 'failed'
                        ELSE 'unknown' END as last_status,
                   msdb.dbo.agent_datetime(ja.run_date, ja.run_time) as last_run,
                   ja.run_duration
            FROM msdb.dbo.sysjobs j
            LEFT JOIN (
                SELECT job_id, run_status, run_date, run_time, run_duration,
                       ROW_NUMBER() OVER (PARTITION BY job_id ORDER BY run_date DESC, run_time DESC) as rn
                FROM msdb.dbo.sysjobhistory WHERE step_id = 0
            ) ja ON ja.job_id = j.job_id AND ja.rn = 1
            WHERE j.name LIKE 'PaverBD%'
            ORDER BY j.name
        """)
    except (KeyError, IndexError, ValueError):
        logger.debug("sysjobs query data error")
    except Exception as e:
        logger.warning("sysjobs query unavailable")

    # 3. Crecimiento por schema (top 10)
    growth = []
    try:
        growth = db.execute_query("""
            SELECT TOP 10
                s.name as schema_name,
                SUM(p.rows) as total_rows,
                CAST(SUM(a.total_pages) * 8.0 / 1024 AS DECIMAL(10,2)) as size_mb
            FROM sys.tables t
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            JOIN sys.indexes i ON t.object_id = i.object_id AND i.index_id <= 1
            JOIN sys.partitions p ON i.object_id = p.object_id AND i.index_id = p.index_id
            JOIN sys.allocation_units a ON p.partition_id = a.container_id
            GROUP BY s.name
            ORDER BY size_mb DESC
        """)
    except (KeyError, IndexError, ValueError):
        logger.debug("schema growth query data error")
    except Exception as e:
        logger.warning("schema growth query unavailable")

    # 4. Tablas mas grandes (top 10)
    big_tables = []
    try:
        big_tables = db.execute_query("""
            SELECT TOP 10
                s.name + '.' + t.name as table_name,
                p.rows,
                CAST(SUM(a.total_pages) * 8.0 / 1024 AS DECIMAL(10,2)) as size_mb
            FROM sys.tables t
            JOIN sys.schemas s ON t.schema_id = s.schema_id
            JOIN sys.indexes i ON t.object_id = i.object_id AND i.index_id <= 1
            JOIN sys.partitions p ON i.object_id = p.object_id AND i.index_id = p.index_id
            JOIN sys.allocation_units a ON p.partition_id = a.container_id
            GROUP BY s.name, t.name, p.rows
            ORDER BY size_mb DESC
        """)
    except (KeyError, IndexError, ValueError):
        logger.debug("big tables query data error")
    except Exception as e:
        logger.warning("big tables query unavailable")

    # 5. Estado backup
    backup = []
    try:
        backup = db.execute_query("""
            SELECT TOP 1
                CASE WHEN DATEDIFF(HOUR, backup_finish_date, GETDATE()) > 25 THEN 'warning' ELSE 'ok' END as status,
                backup_finish_date as last_full,
                CAST(backup_size / 1048576.0 AS DECIMAL(10,1)) as size_mb
            FROM msdb.dbo.backupset
            WHERE database_name = 'PaverBD' AND type = 'D'
            ORDER BY backup_finish_date DESC
        """)
    except (KeyError, IndexError, ValueError):
        logger.debug("backupset query data error")
    except Exception as e:
        logger.warning("backupset query unavailable")

    # 6. Resumen general
    summary = []
    try:
        summary = db.execute_query("""
            SELECT
                (SELECT COUNT(*) FROM sys.tables) as tables,
                (SELECT COUNT(*) FROM sys.views) as views,
                (SELECT COUNT(*) FROM sys.procedures) as sps,
                (SELECT COUNT(*) FROM sys.triggers WHERE parent_class=1) as triggers,
                (SELECT COUNT(*) FROM sys.indexes WHERE type > 0) as indexes,
                (SELECT COUNT(*) FROM sys.partition_functions) as partitions,
                (SELECT CAST(SUM(size) * 8.0 / 1024 AS DECIMAL(10,1)) FROM sys.database_files) as total_size_mb
        """)
    except (KeyError, IndexError, ValueError):
        logger.debug("summary query data error")
    except Exception as e:
        logger.warning("summary query unavailable")

    # 7. Indices fragmentados (>30%)
    fragmented = []
    try:
        fragmented = db.execute_query("""
            SELECT TOP 5
                OBJECT_SCHEMA_NAME(ips.object_id) + '.' + OBJECT_NAME(ips.object_id) as table_name,
                i.name as index_name,
                CAST(ips.avg_fragmentation_in_percent AS DECIMAL(5,1)) as frag_pct,
                ips.page_count
            FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
            JOIN sys.indexes i ON ips.object_id = i.object_id AND ips.index_id = i.index_id
            WHERE ips.avg_fragmentation_in_percent > 30 AND ips.page_count > 100
            ORDER BY ips.avg_fragmentation_in_percent DESC
        """)
    except (KeyError, IndexError, ValueError):
        logger.debug("fragmented indices query data error")
    except Exception as e:
        logger.warning("fragmented indices query unavailable")

    return {
        "last_health_check": last_health[0] if last_health else None,
        "agent_jobs": jobs,
        "schema_growth": growth,
        "biggest_tables": big_tables,
        "backup_status": backup[0] if backup else None,
        "summary": summary[0] if summary else None,
        "fragmented_indexes": fragmented,
    }


# ══════════════════════════════════════════════════════════════
# POST /maintenance-bd/run-health-check — Ejecutar health check
# ══════════════════════════════════════════════════════════════

@router.post("/run-health-check")
@catch_api_errors
def run_health_check(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("admin.write")),
):
    """Ejecutar sp_health_check manualmente."""
    try:
        db.execute_query("EXEC maintenance.sp_health_check")
        return {"status": "completed", "message": "Health check ejecutado correctamente"}
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("sp_health_check data error")
        raise HTTPException(status_code=400, detail="Error en parametros de health check")
    except Exception as e:
        logger.exception("sp_health_check unexpected error")
        raise HTTPException(status_code=500, detail="Error inesperado en health check")


# ══════════════════════════════════════════════════════════════
# GET /maintenance-bd/bd-alerts — Alertas activas de mantenimiento BD
# ══════════════════════════════════════════════════════════════

@router.get("/bd-alerts")
@catch_api_errors
def get_bd_alerts(
    active_only: bool = Query(True, description="Solo alertas activas"),
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("admin.read")),
):
    """Devuelve alertas de mantenimiento BD (backup, fragmentacion, crecimiento)."""
    where = "WHERE is_active = 1" if active_only else ""
    return db.execute_query(
        f"""SELECT id, alert_type, severity, message, details, detected_at, acknowledged_at,
               acknowledged_by, resolved_at, is_active
        FROM maintenance.bd_alerts {where} ORDER BY detected_at DESC"""
    )


# ══════════════════════════════════════════════════════════════
# PUT /maintenance-bd/bd-alerts/{alert_id}/acknowledge — Reconocer alerta
# ══════════════════════════════════════════════════════════════

@router.put("/bd-alerts/{alert_id}/acknowledge")
@catch_api_errors
def acknowledge_alert(
    alert_id: int,
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("admin.write")),
):
    """Reconocer una alerta de mantenimiento BD."""
    staff_id = current_user.get("staff_id")
    db.execute_query(
        "UPDATE maintenance.bd_alerts SET acknowledged_at=GETUTCDATE(), acknowledged_by=? WHERE id=?",
        [staff_id, alert_id],
    )
    return {"status": "acknowledged", "alert_id": alert_id}


# ══════════════════════════════════════════════════════════════
# POST /maintenance-bd/generate-alerts — Ejecutar sp_generate_alerts
# ══════════════════════════════════════════════════════════════

@router.post("/generate-alerts")
@catch_api_errors
def generate_alerts(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("admin.write")),
):
    """Ejecutar sp_generate_alerts manualmente."""
    try:
        db.execute_query("EXEC maintenance.sp_generate_alerts")
        alerts = db.execute_query(
            """SELECT id, alert_type, severity, message, details, detected_at, acknowledged_at,
               acknowledged_by, resolved_at, is_active
        FROM maintenance.bd_alerts WHERE is_active = 1 ORDER BY detected_at DESC"""
        )
        return {"status": "completed", "active_alerts": len(alerts), "alerts": alerts}
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("sp_generate_alerts data error")
        raise HTTPException(status_code=400, detail="Error en parametros de alertas")
    except Exception as e:
        logger.exception("sp_generate_alerts unexpected error")
        raise HTTPException(status_code=500, detail="Error inesperado generando alertas")


# ══════════════════════════════════════════════════════════════
# GET /maintenance-bd/invariant-check — Daily invariant check
# ══════════════════════════════════════════════════════════════

@router.get("/invariant-check")
@catch_api_errors
def run_invariant_check(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Execute sp_daily_invariant_check and return results."""
    try:
        results = db.execute_query("EXEC dbo.sp_daily_invariant_check")
        # SP returns 2 result sets; execute_query gets the first one (details)
        passed = sum(1 for r in results if r.get("status") == "PASS")
        warnings = sum(1 for r in results if r.get("status") == "WARN")
        failures = sum(1 for r in results if r.get("status") == "FAIL")
        return {
            "total_checks": len(results),
            "passed": passed,
            "warnings": warnings,
            "failures": failures,
            "checks": results,
            "overall": "HEALTHY" if failures == 0 else "DEGRADED",
        }
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("sp_daily_invariant_check data error")
        raise HTTPException(status_code=400, detail="Error en parametros de invariant check")
    except Exception as e:
        logger.exception("sp_daily_invariant_check unexpected error")
        raise HTTPException(status_code=500, detail="Error inesperado en invariant check")


# ══════════════════════════════════════════════════════════════
# POST /maintenance-bd/monthly-report — Ejecutar informe mensual
# ══════════════════════════════════════════════════════════════

@router.post("/monthly-report")
@catch_api_errors
def run_monthly_report(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_permission("admin.write")),
):
    """Ejecutar sp_monthly_report manualmente."""
    try:
        db.execute_query("EXEC maintenance.sp_monthly_report")
        report = db.execute_query("""
            SELECT TOP 1 details AS notes FROM maintenance.maintenance_log
            WHERE task_type = 'monthly_report'
            ORDER BY start_time DESC
        """)
        return {
            "status": "completed",
            "report": report[0].get("notes", "") if report else "Sin datos",
        }
    except (ValueError, TypeError, KeyError, IndexError):
        logger.debug("sp_monthly_report data error")
        raise HTTPException(status_code=400, detail="Error en parametros del informe")
    except Exception as e:
        logger.exception("sp_monthly_report unexpected error")
        raise HTTPException(status_code=500, detail="Error inesperado generando informe")


# ══════════════════════════════════════════════════════════════
# Helper: decodificar freq_type de SQL Agent
# ══════════════════════════════════════════════════════════════

@catch_api_errors
def _decode_schedule(row: dict) -> str:
    """Decodifica freq_type de SQL Agent en texto legible."""
    ft = row.get('freq_type', 0)
    fi = row.get('freq_interval', 0)
    start = row.get('active_start_time', 0)
    h, m = start // 10000, (start % 10000) // 100
    time_str = f"{h:02d}:{m:02d}"

    if ft == 1:
        return f"Una vez a las {time_str}"
    elif ft == 4:
        return f"Cada {fi} día(s) a las {time_str}"
    elif ft == 8:
        days = []
        day_names = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom']
        for i in range(7):
            if fi & (1 << i):
                days.append(day_names[i])
        return f"Semanal ({', '.join(days)}) a las {time_str}"
    elif ft == 16:
        return f"Mensual día {fi} a las {time_str}"
    elif ft == 32:
        return f"Mensual relativo a las {time_str}"
    elif ft == 64:
        return "Al iniciar SQL Agent"
    elif ft == 128:
        return "Cuando CPU idle"
    return f"Tipo {ft}"


# ══════════════════════════════════════════════════════════════
# GET /maintenance-bd/schedules — Listar horarios de jobs
# ══════════════════════════════════════════════════════════════

@router.get("/schedules")
@catch_api_errors
def list_schedules(
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(5)),
):
    """Lista los SQL Agent Jobs de PaverBD con su schedule actual."""
    rows = db.execute_query("""
        SELECT
            j.name AS job_name,
            j.enabled AS is_enabled,
            j.description,
            s.name AS schedule_name,
            s.freq_type,
            s.freq_interval,
            s.freq_subday_type,
            s.freq_subday_interval,
            s.active_start_time,
            s.active_end_time,
            s.enabled AS schedule_enabled,
            ja.run_requested_date AS last_run,
            ja.run_requested_source,
            jh.run_status AS last_status,
            jh.run_duration AS last_duration,
            jh.message AS last_message
        FROM msdb.dbo.sysjobs j
        LEFT JOIN msdb.dbo.sysjobschedules js ON j.job_id = js.job_id
        LEFT JOIN msdb.dbo.sysschedules s ON js.schedule_id = s.schedule_id
        LEFT JOIN msdb.dbo.sysjobactivity ja ON j.job_id = ja.job_id
            AND ja.session_id = (SELECT MAX(session_id) FROM msdb.dbo.sysjobactivity)
        OUTER APPLY (
            SELECT TOP 1 run_status, run_duration, message
            FROM msdb.dbo.sysjobhistory h
            WHERE h.job_id = j.job_id AND h.step_id = 0
            ORDER BY h.run_date DESC, h.run_time DESC
        ) jh
        WHERE j.name LIKE 'PaverBD%'
        ORDER BY j.name
    """)

    # Decodificar freq_type y active_start_time para frontend
    result = []
    for row in rows:
        schedule_desc = _decode_schedule(row) if row.get('freq_type') else "Sin schedule"
        start_time = row.get('active_start_time') or 0
        hours = start_time // 10000
        minutes = (start_time % 10000) // 100
        result.append({
            **row,
            "schedule_description": schedule_desc,
            "start_time_formatted": f"{hours:02d}:{minutes:02d}",
            "last_status_text": {0: "Failed", 1: "Succeeded", 2: "Retry", 3: "Canceled", 4: "In Progress"}.get(row.get('last_status'), "Unknown"),
        })
    return result


# ══════════════════════════════════════════════════════════════
# PUT /maintenance-bd/schedules/{job_name} — Modificar horario
# ══════════════════════════════════════════════════════════════


@router.put("/schedules/{job_name}")
@catch_api_errors
def update_schedule(
    job_name: str,
    body: ScheduleUpdate,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(5)),
):
    """Modifica el horario de un SQL Agent Job de PaverBD."""
    import re
    # Validar que el job es de PaverBD
    if not job_name.startswith("PaverBD_"):
        raise HTTPException(400, "Solo se pueden modificar jobs PaverBD_*")
    # Sanitizar nombre
    if not re.match(r'^PaverBD_[A-Za-z0-9_]+$', job_name):
        raise HTTPException(400, "Nombre de job inválido")

    # Verificar que existe
    check = db.execute_query(
        "SELECT job_id FROM msdb.dbo.sysjobs WHERE name = ?", [job_name]
    )
    if not check:
        raise HTTPException(404, f"Job {job_name!r} no encontrado")

    updates = []
    if body.enabled is not None:
        db.execute_non_query(
            "EXEC msdb.dbo.sp_update_job @job_name = ?, @enabled = ?",
            [job_name, 1 if body.enabled else 0],
        )
        updates.append(f"enabled={body.enabled}")

    if body.start_hour is not None or body.start_minute is not None or body.freq_type is not None:
        # Obtener schedule actual
        sched = db.execute_query("""
            SELECT s.schedule_id, s.freq_type, s.freq_interval, s.active_start_time
            FROM msdb.dbo.sysjobs j
            JOIN msdb.dbo.sysjobschedules js ON j.job_id = js.job_id
            JOIN msdb.dbo.sysschedules s ON js.schedule_id = s.schedule_id
            WHERE j.name = ?
        """, [job_name])

        if sched:
            s = sched[0]
            new_time = s['active_start_time']
            if body.start_hour is not None or body.start_minute is not None:
                h = body.start_hour if body.start_hour is not None else new_time // 10000
                m = body.start_minute if body.start_minute is not None else (new_time % 10000) // 100
                new_time = h * 10000 + m * 100

            new_freq_type = body.freq_type if body.freq_type is not None else s['freq_type']
            new_freq_interval = body.freq_interval if body.freq_interval is not None else s['freq_interval']

            db.execute_non_query("""
                EXEC msdb.dbo.sp_update_schedule
                    @schedule_id = ?,
                    @freq_type = ?,
                    @freq_interval = ?,
                    @active_start_time = ?
            """, [s['schedule_id'], new_freq_type, new_freq_interval, new_time])
            updates.append(f"schedule updated: time={new_time}, freq_type={new_freq_type}")

    logger.info(f"Job {job_name} updated by {user.get('email')}: {', '.join(updates)}")
    return {"message": f"Job {job_name} actualizado", "changes": updates}


# ══════════════════════════════════════════════════════════════
# GET /maintenance-bd/reports — Historial de informes
# ══════════════════════════════════════════════════════════════

@router.get("/reports")
@catch_api_errors
def list_reports(
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    operation_type: Optional[str] = Query(None),
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(5)),
):
    """Historial de operaciones de mantenimiento con sus resultados."""
    params = []
    where = "WHERE 1=1"
    if operation_type:
        where += " AND task_type = ?"
        params.append(operation_type)

    count = db.execute_query(
        f"SELECT COUNT(*) AS total FROM maintenance.maintenance_log {where}", params
    )
    total = count[0]['total'] if count else 0

    offset = (page - 1) * page_size
    rows = db.execute_query(f"""
        SELECT id, task_type AS operation_type, start_time AS started_at,
               end_time AS completed_at, duration_sec AS duration_seconds,
               tables_processed AS tables_affected, errors_count AS errors_found,
               details AS notes, NULL AS executed_by
        FROM maintenance.maintenance_log
        {where}
        ORDER BY start_time DESC
        OFFSET ? ROWS FETCH NEXT ? ROWS ONLY
    """, params + [offset, page_size])

    return {
        "data": rows,
        "total": total,
        "page": page,
        "page_size": page_size,
        "pages": (total + page_size - 1) // page_size,
    }


# ══════════════════════════════════════════════════════════════
# GET /maintenance-bd/reports/{report_id} — Detalle de un informe
# ══════════════════════════════════════════════════════════════

@router.get("/reports/{report_id}")
@catch_api_errors
def get_report_detail(
    report_id: int,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(5)),
):
    """Detalle completo de un informe de mantenimiento."""
    rows = db.execute_query("""
        SELECT id, task_type AS operation_type, start_time AS started_at,
               end_time AS completed_at, duration_sec AS duration_seconds,
               tables_processed AS tables_affected, errors_count AS errors_found,
               details AS notes, NULL AS executed_by
        FROM maintenance.maintenance_log
        WHERE id = ?
    """, [report_id])
    if not rows:
        raise HTTPException(404, "Informe no encontrado")

    report = rows[0]

    # Si es health_check, buscar alertas generadas cercanas
    if report['operation_type'] in ('health_check', 'alert_check'):
        alerts = db.execute_query("""
            SELECT id, alert_type, severity, message, details, detected_at, is_active
            FROM maintenance.bd_alerts
            WHERE detected_at BETWEEN DATEADD(MINUTE, -5, ?) AND DATEADD(MINUTE, 5, ?)
            ORDER BY detected_at
        """, [report['started_at'], report.get('completed_at') or report['started_at']])
        report['related_alerts'] = alerts

    return report


# ══════════════════════════════════════════════════════════════
# PUT /maintenance-bd/run-job/{job_name} — Ejecutar job on-demand
# ══════════════════════════════════════════════════════════════

@router.put("/run-job/{job_name}")
@catch_api_errors
def run_job_now(
    job_name: str,
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(5)),
):
    """Ejecuta un SQL Agent Job de PaverBD manualmente."""
    import re
    if not job_name.startswith("PaverBD_"):
        raise HTTPException(400, "Solo se pueden ejecutar jobs PaverBD_*")
    if not re.match(r'^PaverBD_[A-Za-z0-9_]+$', job_name):
        raise HTTPException(400, "Nombre de job inválido")

    check = db.execute_query("SELECT job_id FROM msdb.dbo.sysjobs WHERE name = ?", [job_name])
    if not check:
        raise HTTPException(404, f"Job {job_name!r} no encontrado")

    try:
        db.execute_non_query("EXEC msdb.dbo.sp_start_job @job_name = ?", [job_name])
        logger.info(f"Job {job_name} started manually by {user.get('email')}")
        return {"message": f"Job {job_name} iniciado correctamente"}
    except Exception:  # SAFE: admin L4+/L5 endpoint
        logger.exception(f"Error starting job {job_name}")
        raise HTTPException(500, "Error al iniciar el job")


# ══════════════════════════════════════════════════════════════
# GET /maintenance-bd/maintenance-summary — Resumen para IA
# ══════════════════════════════════════════════════════════════

@router.get("/maintenance-summary")
@catch_api_errors
def maintenance_summary_for_ai(
    db: Database = Depends(get_db),
    user: dict = Depends(require_security_level(3)),
):
    """Resumen completo de mantenimiento para consumo de IA 32B."""
    # Últimos 30 días de operaciones
    ops = db.execute_query("""
        SELECT task_type AS operation_type, COUNT(*) as count,
               AVG(duration_sec) as avg_duration,
               MAX(errors_count) as max_errors,
               SUM(errors_count) as total_errors
        FROM maintenance.maintenance_log
        WHERE start_time >= DATEADD(DAY, -30, GETUTCDATE())
        GROUP BY task_type
    """)

    # Alertas activas
    alerts = db.execute_query("""
        SELECT alert_type, severity, COUNT(*) as count
        FROM maintenance.bd_alerts
        WHERE is_active = 1
        GROUP BY alert_type, severity
    """)

    # Último informe mensual
    last_monthly = db.execute_query("""
        SELECT TOP 1 details AS notes, start_time AS started_at, duration_sec AS duration_seconds
        FROM maintenance.maintenance_log
        WHERE task_type = 'monthly_report'
        ORDER BY start_time DESC
    """)

    # Índices fragmentados actuales
    fragmented = db.execute_query("""
        SELECT COUNT(*) as count
        FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
        WHERE ips.avg_fragmentation_in_percent > 30 AND ips.page_count > 100
    """)

    return {
        "operations_last_30d": ops,
        "active_alerts": alerts,
        "last_monthly_report": last_monthly[0] if last_monthly else None,
        "fragmented_indexes_count": fragmented[0]['count'] if fragmented else 0,
        "summary": "Datos de mantenimiento para análisis IA",
    }
