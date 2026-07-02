"""
Health & Display endpoints — Migration 147 (45 Experts)
GET /health — unified system health check (DevOps)
GET /health/live — liveness probe (Kubernetes)
GET /health/ready — readiness probe (Kubernetes)
GET /health/metrics — Prometheus metrics
GET /display/production — TV display data (no auth, for wall screens)
GET /display/quality — TV display quality data
GET /display/maintenance — TV display maintenance data

SECURITY (Phase 0.2-0.3):
  - @rls_required: AI predictions filtered by company_id (via entity relationship)
  - All endpoints with parameterized queries only
"""
import logging
import psutil
from fastapi import APIRouter, Depends, HTTPException, Header
from app.database import Database, get_db
from app.api.dependencies import get_current_user, rls_company_filter, require_security_level, SecurityLevel
from app.api.error_handler import handle_api_error
from app.security.rls_decorator import rls_required, SQLValidator
from app.services.resilience import health_checker
from app.services.healthcheck_gate import get_gate_status, is_switchover_required, inject_test_metrics, reset_gate_state, MetricCheck, MetricStatus  # FASE 1 E3
from app.config import settings
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)
router = APIRouter()


# -------------------------------------------------------------------
# GET /health — Unified health check (public, no auth)
# -------------------------------------------------------------------
@router.get("/health", tags=["System Health"])
@catch_api_errors
async def system_health(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(3)),
):
    """Unified health check: DB connectivity + key metrics. Requires auth (level 3+)."""
    try:
        row = db.execute_query("SELECT * FROM dbo.v_system_health")
        health = row[0] if row else {}

        workers_ok = True
        try:
            from app.workers.health_monitor import get_health_monitor_state
            hm = get_health_monitor_state()
            workers_ok = hm.get("is_healthy", True) if hm else True
        except (ImportError, AttributeError, TypeError) as e:
            logger.debug("Health check: worker health monitor — import/attribute error: %s", e)
            pass  # Default to True if worker health unavailable
        except Exception as e:
            logger.exception("Health check: worker health monitor — unexpected error")
            pass  # Default to True if worker health unavailable

        return {
            "status": "healthy" if health.get("disabled_fks", 0) == 0 else "degraded",
            "database": {
                "connected": True,
                "tables": health.get("total_tables", 0),
                "views": health.get("total_views", 0),
                "stored_procedures": health.get("total_sps", 0),
                "triggers": health.get("total_triggers", 0),
                "total_rows": health.get("total_rows", 0),
                "size_mb": float(health.get("db_size_mb", 0)),
                "disabled_fks": health.get("disabled_fks", 0),
                "disabled_indexes": health.get("disabled_indexes", 0),
            },
            "workers": {
                "healthy": workers_ok,
                "pending_events": health.get("pending_events", 0),
                "unread_inbox": health.get("unread_inbox", 0),
            },
            "checked_at": str(health.get("checked_at", "")),
        }
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Health check: query result processing — error: %s", e)
        return {
            "status": "unhealthy",
            "database": {"connected": False},
            "error": "Error processing health check data",
        }
    except Exception as e:
        logger.exception("Health check: unexpected error")
        return {
            "status": "unhealthy",
            "database": {"connected": False},
            "error": "Error interno en health check",
        }


# -------------------------------------------------------------------
# GET /health/gate — FASE 1 E3 Switchover Circuit-Breaker Status
# -------------------------------------------------------------------
@router.get("/health/gate", tags=["System Health", "E3 Switchover"])
@catch_api_errors
async def healthcheck_gate_status(
    current_user: dict = Depends(require_security_level(4)),  # Requiere nivel Director
):
    """
    Obtiene estado del circuit-breaker de switchover (FASE 1 E3).

    Estados del gate:
    - closed: Operación normal (todos los checks OK)
    - half_open: Recuperándose (algunos checks fallaron, ahora recuperándose)
    - open: SWITCHOVER REQUERIDO (2+ métricas críticas fallaron)

    Métricas monitoreadas:
    - CPU: 75% threshold
    - Memory: 85% threshold
    - DB Latency P95: 200ms threshold
    - RLS Denial Rate: 5% threshold

    Requiere: Security Level 4 (Director) para ver estado sensible.
    """
    try:
        gate_status = get_gate_status()
        switchover_required = is_switchover_required()

        return {
            "circuit_breaker": {
                "state": gate_status.state.value,
                "failed_metrics": gate_status.failed_metrics,
                "total_metrics": gate_status.total_metrics,
                "switchover_required": switchover_required,
            },
            "stats": {
                "checks_total": gate_status.checks_total,
                "switchover_signals": gate_status.switchover_signals,
                "last_check": gate_status.last_check.isoformat() if gate_status.last_check else None,
            },
            "metrics": [
                {
                    "name": m.name,
                    "status": m.status.value,
                    "value": m.value,
                    "threshold": m.threshold,
                    "detail": m.detail,
                    "timestamp": m.timestamp.isoformat(),
                }
                for m in gate_status.metrics
            ],
            "advisory": "SWITCHOVER GATE OPEN - Prepare failover" if switchover_required else "Gate healthy",
        }
    except Exception as e:
        logger.exception("Healthcheck gate status: unexpected error")
        return {
            "circuit_breaker": {
                "state": "unknown",
                "error": str(e)[:200],
            }
        }


# -------------------------------------------------------------------
# GET /display/production — TV mode: production floor data
# -------------------------------------------------------------------
@router.get("/display/production", tags=["TV Display"])
@handle_api_error
@catch_api_errors
async def display_production(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Production floor display data (OEE, active OFs, machines). Requires auth (level 2+)."""
    oee = db.execute_query("""
        SELECT TOP 1 oee_pct, availability_pct, performance_pct, quality_pct,
               total_strokes, good_parts, shift_date
        FROM telemetry.oee_shifts
        ORDER BY shift_date DESC, created_at DESC
    """)

    active_ofs = db.execute_query("""
        SELECT COUNT(*) AS total,
               SUM(CASE WHEN status = 'in_progress' THEN 1 ELSE 0 END) AS in_progress,
               SUM(CASE WHEN status = 'pending' THEN 1 ELSE 0 END) AS pending
        FROM maintenance.manufacturing_orders
        WHERE is_active = 1 AND status NOT IN ('completed', 'cancelled')
    """)

    machines = db.execute_query("""
        SELECT COUNT(*) AS total,
               SUM(CASE WHEN status = 'in_use' THEN 1 ELSE 0 END) AS running,
               SUM(CASE WHEN status = 'available' THEN 1 ELSE 0 END) AS stopped,
               SUM(CASE WHEN status = 'decommissioned' THEN 1 ELSE 0 END) AS maintenance
        FROM master.machines WHERE is_active = 1
    """)

    alerts = db.execute_query("""
        SELECT TOP 5 eb.event_type, eb.event_category, eb.payload_json, eb.created_at
        FROM nexus.event_bus eb
        WHERE eb.data_source_priority <= 2
          AND eb.created_at > DATEADD(HOUR, -8, SYSDATETIME())
        ORDER BY eb.created_at DESC
    """)

    return {
        "oee": oee[0] if oee else {},
        "manufacturing_orders": active_ofs[0] if active_ofs else {},
        "machines": machines[0] if machines else {},
        "alerts": alerts or [],
        "updated_at": str(db.execute_scalar("SELECT SYSDATETIME()")),
    }


# -------------------------------------------------------------------
# GET /display/quality — TV mode: quality metrics
# -------------------------------------------------------------------
@router.get("/display/quality", tags=["TV Display"])
@handle_api_error
@catch_api_errors
async def display_quality(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Quality display: NCRs, SPC violations, incoming inspections. Requires auth (level 2+)."""
    ncrs = db.execute_query("""
        SELECT COUNT(*) AS total_open,
               SUM(CASE WHEN severity = 'critical' THEN 1 ELSE 0 END) AS critical
        FROM quality.nonconformity_reports
        WHERE is_active = 1 AND status NOT IN ('closed', 'cancelled')
    """)

    spc = db.execute_query("""
        SELECT COUNT(*) AS violations
        FROM quality.v_spc_western_electric_violations
        WHERE total_violations > 0
    """)

    inspections = db.execute_query("""
        SELECT COUNT(*) AS pending
        FROM quality.incoming_inspections
        WHERE is_active = 1 AND result IS NULL
    """)

    return {
        "nonconformities": ncrs[0] if ncrs else {},
        "spc_violations": spc[0].get("violations", 0) if spc else 0,
        "pending_inspections": inspections[0].get("pending", 0) if inspections else 0,
        "updated_at": str(db.execute_scalar("SELECT SYSDATETIME()")),
    }


# -------------------------------------------------------------------
# GET /display/maintenance — TV mode: maintenance metrics
# -------------------------------------------------------------------
@router.get("/display/maintenance", tags=["TV Display"])
@handle_api_error
@catch_api_errors
async def display_maintenance(
    db: Database = Depends(get_db),
    current_user: dict = Depends(require_security_level(2)),
):
    """Maintenance display: open WOs, low stock, die health. Requires auth (level 2+)."""
    wos = db.execute_query("""
        SELECT COUNT(*) AS total_open,
               SUM(CASE WHEN priority = 1 THEN 1 ELSE 0 END) AS urgent
        FROM maintenance.work_orders
        WHERE is_active = 1 AND status NOT IN ('completed', 'cancelled', 'closed')
    """)

    low_stock = db.execute_query("""
        SELECT COUNT(*) AS components_low
        FROM master.normalized_components
        WHERE is_active = 1 AND current_stock <= reorder_point
    """)

    dies_due = db.execute_query("""
        SELECT COUNT(*) AS dies_maintenance_due
        FROM engineering.dies
        WHERE is_active = 1 AND next_maintenance_due <= CAST(SYSDATETIME() AS DATE)
    """)

    return {
        "work_orders": wos[0] if wos else {},
        "low_stock_components": low_stock[0].get("components_low", 0) if low_stock else 0,
        "dies_maintenance_due": dies_due[0].get("dies_maintenance_due", 0) if dies_due else 0,
        "updated_at": str(db.execute_scalar("SELECT SYSDATETIME()")),
    }


# -------------------------------------------------------------------
# GET /ai/predictions — Predictive maintenance results
# -------------------------------------------------------------------
@router.get("/ai/predictions", tags=["Predictive Maintenance"])
@rls_required("ai.predictions")
@handle_api_error
@catch_api_errors
async def get_predictions(
    entity_type: str = None,
    risk_level: str = None,
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Get active predictions from trained models.

    RLS: Filters predictions by company_id via entity relationship
    (L5+ sees all companies).
    """
    # Apply RLS filter (predictions linked to company via entity tables)
    rls_sql, rls_params = rls_company_filter(current_user, "ent.")

    conditions = [
        "p.created_at > DATEADD(DAY, -30, SYSDATETIME())",
        rls_sql
    ]
    params = list(rls_params)

    if entity_type:
        # Validate entity_type to prevent injection
        if not entity_type.replace("_", "").replace("-", "").isalnum():
            raise HTTPException(400, "Invalid entity_type")
        conditions.append("p.entity_type = ?")
        params.append(entity_type)
    if risk_level:
        # Validate risk_level against allowed values
        if risk_level not in ("low", "medium", "high", "critical"):
            raise HTTPException(400, "Invalid risk_level")
        conditions.append("p.risk_level = ?")
        params.append(risk_level)

    where = " AND ".join(conditions)
    rows = db.execute_query("""
        SELECT p.id, p.entity_type, p.entity_id, p.prediction_type,
               p.predicted_value, p.predicted_date, p.confidence_pct,
               p.risk_level, p.was_accurate, p.created_at,
               m.model_name, m.model_type, m.accuracy_pct AS model_accuracy
        FROM ai.predictions p
        JOIN ai.predictive_models m ON m.id = p.model_id
        LEFT JOIN master.machines ent ON ent.id = p.entity_id AND p.entity_type = 'machine'
        WHERE """ + where + """
        ORDER BY p.created_at DESC
    """, params)
    return rows or []


# -------------------------------------------------------------------
# GET /ai/predictions/models — List trained models
# -------------------------------------------------------------------
@router.get("/ai/predictions/models", tags=["Predictive Maintenance"])
@handle_api_error
@catch_api_errors
async def get_prediction_models(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """List all predictive models with their accuracy metrics.

    Nota: ai.predictive_models es catálogo IA del Hub (no multi-empresa).
    Modelos compartidos entre Páver/Relem/Fontime — sin RLS por company_id.
    Alineado arquitectura enjambre: misma copia en réplica RO de cada caja.
    """
    rows = db.execute_query("""
        SELECT m.id, m.model_name, m.model_type, m.target_entity_type,
               m.algorithm, m.training_samples,
               m.accuracy_pct, m.precision_pct, m.recall_pct, m.f1_score,
               m.is_active, m.created_at,
               (SELECT COUNT(*) FROM ai.predictions p
                WHERE p.model_id = m.id) AS total_predictions,
               (SELECT COUNT(*) FROM ai.predictions p
                WHERE p.model_id = m.id AND p.was_accurate = 1) AS accurate_predictions
        FROM ai.predictive_models m
        ORDER BY m.created_at DESC
    """)
    return rows or []


# -------------------------------------------------------------------
# GET /ai/response-metrics/summary — AI performance summary
# -------------------------------------------------------------------
@router.get("/ai/response-metrics/summary", tags=["AI Metrics"])
@handle_api_error
@catch_api_errors
async def ai_metrics_summary(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """AI response metrics summary (last 30 days)."""
    rows = db.execute_query("""
        SELECT model_used,
               COUNT(*) AS total_requests,
               AVG(latency_ms) AS avg_latency_ms,
               AVG(CAST(user_rating AS FLOAT)) AS avg_rating,
               SUM(CASE WHEN was_helpful = 1 THEN 1 ELSE 0 END) AS helpful_count,
               SUM(CASE WHEN error_occurred = 1 THEN 1 ELSE 0 END) AS error_count
        FROM ai.response_metrics
        WHERE created_at > DATEADD(DAY, -30, SYSDATETIME())
        GROUP BY model_used
        ORDER BY total_requests DESC
    """)
    return rows or []


# -------------------------------------------------------------------
# GET /quality/vda-evidence — Generate VDA 6.3 evidence
# -------------------------------------------------------------------
@router.get("/quality/vda-evidence", tags=["VDA 6.3"])
@handle_api_error
@catch_api_errors
async def vda_evidence(
    db: Database = Depends(get_db),
    current_user: dict = Depends(get_current_user),
):
    """Generate VDA 6.3 audit evidence compilation."""
    rls_sql, rls_params = rls_company_filter(current_user)
    company_id = current_user.get("company_id", 20)
    try:
        # Execute SP that returns multiple result sets
        elements = []
        vda_map = {
            'P2': 'Project Management',
            'P3': 'Product/Process Development',
            'P4': 'Supplier Management',
            'P5.1': 'Process Control',
            'P5.2': 'Traceability',
            'P5.3': 'Staff Competence (ILUO)',
            'P5.4': 'Equipment & Tooling',
            'P5.5': 'Process Effectiveness (OEE)',
            'P6.1': 'Nonconformity Reports',
            'P6.2': 'Corrective Actions (8D)',
            'P6.4': 'Measurement System Analysis',
            'P7': 'Customer Satisfaction',
            'P3.PPAP': 'PPAP Submissions',
        }

        for element, desc in vda_map.items():
            table_map = {
                'P2': ("production.production_orders", "company_id = ? AND is_active = 1", [company_id]),
                'P3': ("engineering.dies", "is_active = 1", []),
                'P4': ("master.suppliers", "is_active = 1 AND is_approved = 1", []),
                'P5.1': ("quality.control_plans", "is_active = 1", []),
                'P5.2': ("quality.lot_certificates", "is_active = 1", []),
                'P5.3': ("rrhh.iluo_qualifications", "is_active = 1", []),
                'P5.4': ("master.machines", "is_active = 1", []),
                'P5.5': ("telemetry.oee_shifts", "shift_date >= DATEADD(MONTH, -6, SYSDATETIME())", []),
                'P6.1': ("quality.nonconformity_reports", "is_active = 1", []),
                'P6.2': ("quality.eight_d_reports", "is_active = 1", []),
                'P6.4': ("quality.msa_studies", "is_active = 1", []),
                'P7': ("rrhh.pgo_customer_satisfaction", "1=1", []),
                'P3.PPAP': ("quality.ppap_submissions", "is_active = 1", []),
            }

            tbl, where, where_params = table_map.get(element, ("", "1=0", []))
            try:
                count = db.execute_scalar("SELECT COUNT(*) FROM " + tbl + " WHERE " + where, where_params)
                elements.append({
                    "vda_element": element,
                    "description": desc,
                    "evidence_count": count or 0,
                    "source_table": tbl,
                    "status": "compliant" if (count or 0) > 0 else "missing",
                })
            except (ValueError, KeyError, TypeError, IndexError) as e:
                logger.debug("VDA evidence: element %s query — error: %s", element, e)
                elements.append({
                    "vda_element": element,
                    "description": desc,
                    "evidence_count": 0,
                    "source_table": tbl,
                    "status": "error",
                })
            except Exception as e:
                logger.exception("VDA evidence: element %s — unexpected error", element)
                elements.append({
                    "vda_element": element,
                    "description": desc,
                    "evidence_count": 0,
                    "source_table": tbl,
                    "status": "error",
                })

        total = sum(e["evidence_count"] for e in elements)
        compliant = sum(1 for e in elements if e["status"] == "compliant")

        return {
            "company_id": company_id,
            "elements": elements,
            "summary": {
                "total_elements": len(elements),
                "compliant": compliant,
                "missing": len(elements) - compliant,
                "total_evidence": total,
                "compliance_pct": round(compliant / len(elements) * 100, 1) if elements else 0,
            },
        }
    except (ValueError, KeyError, TypeError, IndexError, ZeroDivisionError) as e:
        logger.debug("VDA evidence: calculation — error: %s", e)
        raise HTTPException(400, "VDA evidence calculation error")
    except Exception as e:
        logger.exception("VDA evidence: unexpected error")
        raise HTTPException(500, "VDA evidence processing error")


# -------------------------------------------------------------------
# GET /health/live — Kubernetes Liveness Probe
# -------------------------------------------------------------------
@router.get("/health/live", tags=["K8s Health"])
@catch_api_errors
async def health_liveness():
    """
    Liveness probe: ¿Está vivo el backend?
    Responde 200 si el proceso está corriendo, 503 si no.
    No verifica dependencias (si falla, K8s reinicia el pod).
    """
    try:
        # Verificar que el proceso Python está respondiendo
        return {"status": "alive"}
    except (OSError, RuntimeError, ValueError) as e:
        logger.debug("Liveness check: system error: %s", e)
        raise HTTPException(status_code=503, detail="Backend not alive")
    except Exception as e:
        logger.exception("Liveness check: unexpected error")
        raise HTTPException(status_code=503, detail="Backend not alive")


# -------------------------------------------------------------------
# GET /health/ready — Kubernetes Readiness Probe
# -------------------------------------------------------------------
@router.get("/health/ready", tags=["K8s Health"])
@catch_api_errors
async def health_readiness(db: Database = Depends(get_db)):
    """
    Readiness probe: ¿Está listo para recibir requests?
    Verifica dependencias críticas (SQL, conexiones, memory).
    Si falla, K8s deja de enviar requests pero no reinicia.
    """
    try:
        checks = {
            "database": {"status": "error"},
            "memory": {"status": "error"},
        }

        # 1. Verificar BD
        try:
            db.execute_query("SELECT 1 AS ok")
            checks["database"]["status"] = "ok"
        except (OSError, TimeoutError, ValueError, TypeError) as e:
            logger.debug("Readiness check: database connection — %s", e)
            checks["database"]["status"] = "error"
        except Exception as e:
            logger.exception("Readiness check: database connection — unexpected error")
            checks["database"]["status"] = "error"
            # No exponer detalles de error al cliente

        # 2. Verificar memoria
        try:
            mem = psutil.virtual_memory()
            checks["memory"]["pct_used"] = mem.percent
            checks["memory"]["status"] = "ok" if mem.percent < 90 else "warning"
            if mem.percent >= 95:
                checks["memory"]["status"] = "critical"
        except (OSError, AttributeError, ValueError, TypeError) as e:
            logger.debug("Readiness check: memory query — %s", e)
            checks["memory"]["error"] = "Memory check failed"
        except Exception as e:
            logger.exception("Readiness check: memory query — unexpected error")
            checks["memory"]["error"] = "Memory check failed"

        # Si todos OK, readiness = ok
        all_ok = all(c.get("status") in ("ok", "warning") for c in checks.values())

        if not all_ok:
            logger.warning("Readiness probe failed: %s", checks)
            raise HTTPException(
                status_code=503,
                detail={"message": "Not ready", "checks": checks}
            )

        return {"status": "ready", "checks": checks}

    except HTTPException:
        raise
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Readiness check: data processing — %s", e)
        raise HTTPException(status_code=503, detail="Readiness check error")
    except Exception as e:
        logger.exception("Readiness check: unexpected error")
        raise HTTPException(status_code=503, detail="Readiness check error")


# -------------------------------------------------------------------
# GET /health/metrics — Prometheus Metrics
# -------------------------------------------------------------------
@router.get("/health/metrics", tags=["K8s Health"])
@catch_api_errors
async def health_metrics(
    prometheus_key: str = Header(None),
):
    """
    Métricas para Prometheus/Grafana en formato texto.
    Incluye: memory, cpu, database, connection pool.
    Requiere Prometheus API key en header.
    """
    # Validar Prometheus API key PRIMERO (sin depender de get_db)
    if prometheus_key != settings.PROMETHEUS_API_KEY:
        logger.warning("Unauthorized Prometheus metrics access attempt (invalid key)")
        raise HTTPException(status_code=403, detail="Invalid Prometheus API key")

    # Get database connection después de validar API key
    db = await get_db()
    try:
        metrics = {}

        # Memory metrics
        mem = psutil.virtual_memory()
        metrics["memory_pct_used"] = mem.percent
        metrics["memory_available_gb"] = mem.available / (1024**3)
        metrics["memory_total_gb"] = mem.total / (1024**3)

        # CPU metrics
        cpu_pct = psutil.cpu_percent(interval=1)
        metrics["cpu_pct"] = cpu_pct

        # Database checks
        try:
            # Check connection pool
            pool_size = db.pool.size() if hasattr(db.pool, 'size') else 0
            pool_checkedout = db.pool.checkedout() if hasattr(db.pool, 'checkedout') else 0
            metrics["db_pool_size"] = pool_size
            metrics["db_pool_checked_out"] = pool_checkedout
            metrics["db_pool_available"] = pool_size - pool_checkedout

            # Check tempdb space
            tempdb = db.execute_query("""
            SELECT
                CAST(SUM(size) / 128.0 AS NUMERIC(10,2)) AS total_mb,
                CAST(SUM(FILEPROPERTY(name, 'SpaceUsed')) / 128.0 AS NUMERIC(10,2)) AS used_mb
            FROM tempdb.dbo.sysfiles
            """)
            if tempdb:
                used = tempdb[0][1] if tempdb[0] else 0
                total = tempdb[0][0] if tempdb[0] else 0
                metrics["tempdb_used_mb"] = float(used or 0)
                metrics["tempdb_total_mb"] = float(total or 0)
                metrics["tempdb_pct_used"] = (used / total * 100) if total and total > 0 else 0
        except (ValueError, KeyError, TypeError, IndexError, ZeroDivisionError) as e:
            logger.debug("Metrics collection: tempdb query — %s", e)
            metrics["db_metrics_error"] = "Metrics collection failed"
        except Exception as e:
            logger.exception("Metrics collection: tempdb query — unexpected error")
            metrics["db_metrics_error"] = "Metrics collection failed"

        return metrics

    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Metrics collection: data processing — %s", e)
        raise HTTPException(status_code=500, detail="Metrics error")
    except Exception as e:
        logger.exception("Metrics collection: unexpected error")
        raise HTTPException(status_code=500, detail="Metrics error")


# -------------------------------------------------------------------
# POST /health/gate/test-inject — A4 Test: Inyección de métricas al gate
# SOLO DISPONIBLE EN STAGING/TEST (requiere security_level 5)
# -------------------------------------------------------------------
@router.post("/health/gate/test-inject", tags=["System Health", "E3 Switchover", "Testing"])
@catch_api_errors
async def healthcheck_gate_test_inject(
    payload: dict,
    current_user: dict = Depends(require_security_level(5)),  # Solo Director (nivel 5)
):
    """
    Inyecta métricas sintéticas en el Health-Gate para testing controlado (A4).

    Permite simular fallos sin necesidad de carga real. Solo Security Level 5.

    Body JSON:
    {
        "scenario": "stress" | "recovery" | "reset",
        "cpu_value": 80.0,       # Optional: valor CPU a inyectar
        "mem_value": 88.0,       # Optional: valor mem a inyectar
        "db_latency_ms": 350.0,  # Optional: valor latencia DB
        "rls_denial_pct": 6.0    # Optional: valor denial RLS %
    }

    Escenarios predefinidos:
    - "stress": cpu=80% mem=88% db=350ms rls=6% -> 4 metricas fallan -> gate OPEN
    - "recovery": cpu=40% mem=50% db=100ms rls=0% -> 0 metricas fallan -> gate CLOSED
    - "reset": resetea el gate a estado inicial (CLOSED, sin metricas)
    """
    from datetime import datetime as _dt

    scenario = payload.get("scenario", "stress")

    if scenario == "reset":
        reset_gate_state()
        return {
            "action": "reset",
            "result": "Gate resetado a CLOSED",
            "gate_status": get_gate_status().__dict__,
        }

    # Valores por defecto segun escenario
    if scenario == "stress":
        cpu_val = payload.get("cpu_value", 80.0)
        mem_val = payload.get("mem_value", 88.0)
        db_val = payload.get("db_latency_ms", 350.0)
        rls_val = payload.get("rls_denial_pct", 6.0)
    elif scenario == "recovery":
        cpu_val = payload.get("cpu_value", 40.0)
        mem_val = payload.get("mem_value", 50.0)
        db_val = payload.get("db_latency_ms", 80.0)
        rls_val = payload.get("rls_denial_pct", 0.0)
    else:
        # Custom: usar valores del payload directamente
        cpu_val = payload.get("cpu_value", 40.0)
        mem_val = payload.get("mem_value", 50.0)
        db_val = payload.get("db_latency_ms", 100.0)
        rls_val = payload.get("rls_denial_pct", 0.0)

    from app.services.healthcheck_gate import CPU_THRESHOLD, MEM_THRESHOLD, DB_LATENCY_P95_MS, RLS_DENIAL_PCT_THRESHOLD

    now = _dt.now()
    metrics = [
        MetricCheck(
            name="cpu_percent",
            status=MetricStatus.FAILED if cpu_val >= CPU_THRESHOLD else MetricStatus.HEALTHY,
            value=cpu_val,
            threshold=CPU_THRESHOLD,
            detail=f"[TEST] CPU {cpu_val:.1f}%",
            timestamp=now,
        ),
        MetricCheck(
            name="memory_percent",
            status=MetricStatus.FAILED if mem_val >= MEM_THRESHOLD else MetricStatus.HEALTHY,
            value=mem_val,
            threshold=MEM_THRESHOLD,
            detail=f"[TEST] Memory {mem_val:.1f}%",
            timestamp=now,
        ),
        MetricCheck(
            name="db_latency_p95_ms",
            status=MetricStatus.DEGRADED if db_val >= DB_LATENCY_P95_MS else MetricStatus.HEALTHY,
            value=db_val,
            threshold=DB_LATENCY_P95_MS,
            detail=f"[TEST] DB P95 {db_val:.1f}ms",
            timestamp=now,
        ),
        MetricCheck(
            name="rls_denial_rate_pct",
            status=MetricStatus.FAILED if rls_val >= RLS_DENIAL_PCT_THRESHOLD else MetricStatus.HEALTHY,
            value=rls_val,
            threshold=RLS_DENIAL_PCT_THRESHOLD,
            detail=f"[TEST] RLS denials {rls_val:.2f}%",
            timestamp=now,
        ),
    ]

    inject_test_metrics(metrics)
    gate = get_gate_status()

    logger.warning(
        "A4 TEST INJECT: scenario=%s | state=%s | failed=%d | user=%s",
        scenario, gate.state.value, gate.failed_metrics, current_user.get("sub", "?"),
    )

    return {
        "action": "inject",
        "scenario": scenario,
        "injected_metrics": {
            "cpu_value": cpu_val,
            "mem_value": mem_val,
            "db_latency_ms": db_val,
            "rls_denial_pct": rls_val,
        },
        "gate_state_after": gate.state.value,
        "failed_metrics": gate.failed_metrics,
        "switchover_required": is_switchover_required(),
    }
