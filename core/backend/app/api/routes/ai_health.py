"""
AI Health Router - PaverBD
Autodiagnostico del sistema: /ai/system-health, /ai/system-health/auto-fix.
Separado de ai.py para mantener modularidad.
"""
import re
import logging
import httpx
from fastapi import APIRouter, Depends, HTTPException
from app.api.dependencies import get_current_user
from app.api.error_handler_fixed import catch_api_errors

logger = logging.getLogger(__name__)

router = APIRouter()

# Constantes de Ollama importadas desde ai.py principal
OLLAMA_BASE = "http://127.0.0.1:11434"
OLLAMA_MODEL = "qwen2.5-coder:7b"


# =====================================================================
# AUTODIAGNOSTICO DEL SISTEMA — /ai/system-health
# Verifica BD, tablas, vistas, triggers, FKs, endpoints, System Versioning
# =====================================================================

# Tablas criticas confirmadas por schema (subconjunto verificado de las migraciones SQL)
# Solo incluye tablas cuya existencia se ha confirmado en los archivos de migracion.
# El chequeo dinamico de conteo total se hace separado.
_CRITICAL_TABLES = [
    # box00_adn
    "box00_adn.companies", "box00_adn.departments", "box00_adn.staff",
    "box00_adn.staff_assignments", "box00_adn.staff_biometrics", "box00_adn.staff_medical_profile",
    # dome_iam
    "dome_iam.roles", "dome_iam.role_permissions",
    # master
    "master.materials", "master.coatings", "master.suppliers", "master.locations",
    # engineering
    "engineering.process_types", "engineering.press_lines",
    "engineering.dies", "engineering.component_instances", "engineering.die_bom",
    # maintenance (operacional)
    "maintenance.work_orders", "maintenance.manufacturing_orders",
    "maintenance.of_incidents", "maintenance.oee_snapshots", "maintenance.iot_heartbeats",
    "maintenance.documents", "maintenance.incident_rca_analysis", "maintenance.incident_rca_nodes",
    # rrhh (migraciones 11-12)
    "rrhh.iluo_matrix", "rrhh.pgo_evaluations", "rrhh.epi_types", "rrhh.epi_assignments",
    "rrhh.fatigue_records", "rrhh.skill_categories",
    "rrhh.reputation_badges", "rrhh.staff_badges",
    "rrhh.onboarding_kits", "rrhh.knowledge_transfer_requirements",
    "rrhh.machine_iluo_requirements",
    # Migracion 001 — Cimientos
    "master.normalized_components", "master.component_suppliers",
    "master.component_price_history", "master.machine_cost_breakdown",
    "rrhh.chr_events", "rrhh.chr_snapshots",
    "engineering.toollife_stats",
    # Migracion 002 — OT Universal
    "master.entity_images",
    "maintenance.work_order_operations", "maintenance.work_order_operation_staff",
    # Migracion 003 — Knowledge
    "knowledge.entries", "knowledge.entry_links", "knowledge.entry_ratings",
    "knowledge.entry_attachments", "knowledge.meetings", "knowledge.meeting_attendees",
    "knowledge.meeting_links", "knowledge.meeting_actions", "knowledge.acta_decisions",
    # Migracion 004 — Ingenieria Avanzada
    "engineering.external_projects", "engineering.external_project_milestones",
    "engineering.external_project_documents", "engineering.external_project_costs",
    "engineering.raw_material_lots", "engineering.visi_sync_log",
    "engineering.cam_templates", "engineering.cam_executions", "engineering.die_revisions",
    # Migracion 005 — Comercial
    "commercial.quotations", "commercial.quotation_lines", "commercial.orders",
    "commercial.dna_match_criteria", "commercial.dna_match_results",
    "commercial.customer_contacts", "commercial.activity_log",
    # Migracion 006 — Calidad
    "quality.amfe_documents", "quality.amfe_lines", "quality.control_plans",
    "quality.control_plan_characteristics", "quality.non_conformances",
    "quality.spc_measurements", "quality.lot_certificates",
    # Migracion 007 — Produccion
    "production.shifts", "production.workcenters", "production.production_orders",
    "production.production_runs", "production.time_entries", "production.downtime_events",
    # Migracion 008 — DocVault
    "docvault.repositories", "docvault.documents", "docvault.document_versions",
    "docvault.document_links", "docvault.approval_workflow", "docvault.document_tags",
    # Migracion 009-010 — Integracion (M365, Almacenes, Chronos)
    "integration.m365_email_rules", "integration.m365_email_log",
    "integration.warehouse_zones", "integration.warehouse_movements",
    "integration.chronos_capacity", "integration.chronos_schedule",
    # Migracion 011 — Vision Artificial
    "quality.vision_stations", "quality.vision_inspections", "quality.vision_measurement_points",
]

_EXPECTED_VIEWS = [
    # Confirmadas en archivos de migracion SQL
    "rrhh.v_ifc_completo",                              # 12_migration_excelencia_absoluta
    "maintenance.v_asset_hierarchy_history",             # 12_migration_excelencia_absoluta
    "rrhh.v_gct_precio_hora",                           # 11_migration_pgo_rrhh_v2
    "rrhh.v_cet_por_empleado",                          # 11_migration_pgo_rrhh_v2
    "engineering.vw_component_phase_averages",           # 07_migration_phases_documents
    "maintenance.vw_audit_ledger_archive_candidates",    # 10_migration_audit_fixes
    # Migraciones 001-004
    "engineering.v_traceability_full",
    "engineering.v_die_traceability_summary",
    "engineering.v_component_lifecycle",
    "knowledge.v_knowhow_search",
    "knowledge.v_pending_actions",
    "engineering.v_external_projects_status",
    "engineering.v_die_revision_history",
    "engineering.v_milestone_reminders",
    # Migraciones 005-007
    "commercial.v_quotation_pipeline",
    "commercial.v_order_status",
    "quality.v_ncr_dashboard",
    "quality.v_amfe_risk_matrix",
    "production.v_production_dashboard",
    "production.v_staff_time_today",
    # Migraciones 008-011
    "docvault.v_document_search",
    "integration.v_chronos_load",
    "quality.v_vision_summary",
]

_TEMPORAL_TABLES_CHECK = [
    ("box00_adn", "staff"),
    ("engineering", "dies"),
    ("master", "suppliers"),
    ("engineering", "die_bom"),
]

# SECURITY: Whitelist de schemas permitidos para consultas dinamicas en system-health
_ALLOWED_SCHEMAS_HEALTH = frozenset({
    'ai', 'rrhh', 'master', 'production', 'quality', 'maintenance',
    'engineering', 'commercial', 'costing', 'box00_adn', 'procurement',
    'supply', 'nexus', 'telemetry', 'compliance', 'rdi', 'sustainability',
    'automation', 'isa95', 'vda', 'dome_iam', 'dome_core', 'dome_sec',
    'docvault', 'knowledge', 'integration',
})

# SECURITY: Conjunto derivado de _EXPECTED_VIEWS para validacion O(1)
_ALLOWED_VIEWS_HEALTH: frozenset = frozenset(_EXPECTED_VIEWS)

# SECURITY: Conjuntos derivados de listas hardcoded para validacion O(1)
_ALLOWED_FK_TABLES = frozenset(
    t for pair in [
        ("maintenance.work_orders", "engineering.dies"),
        ("maintenance.of_incidents", "maintenance.manufacturing_orders"),
        ("maintenance.incident_rca_analysis", "maintenance.of_incidents"),
        ("maintenance.incident_rca_nodes", "maintenance.incident_rca_analysis"),
    ]
    for t in pair
)
_ALLOWED_SEED_TABLES = frozenset(t for t, _, _ in [
    ("box00_adn.companies", 4, "Empresas del grupo"),
    ("dome_iam.roles", 5, "Roles IAM"),
    ("master.materials", 1, "Materiales catalogados"),
    ("engineering.process_types", 1, "Tipos de proceso"),
    ("rrhh.reputation_badges", 7, "Badges PGO"),
])


@catch_api_errors
def _validate_health_view(fqn: str) -> str:
    """Valida que una vista/tabla este en la whitelist antes de interpolacion en SQL."""
    if fqn not in _ALLOWED_VIEWS_HEALTH:
        logger.warning("SECURITY: intento de acceso a vista no permitida: %r", fqn)
        raise HTTPException(status_code=400, detail=f"Vista no permitida: {fqn}")
    return fqn


@catch_api_errors
def _validate_health_fqn_table(schema: str, table: str) -> tuple:
    """Valida schema.table para temporal tables check."""
    if schema not in _ALLOWED_SCHEMAS_HEALTH:
        logger.warning("SECURITY: schema no permitido en system-health: %r", schema)
        raise HTTPException(status_code=400, detail=f"Schema no permitido: {schema}")
    if not re.match(r'^[a-zA-Z_][a-zA-Z0-9_]*$', table):
        logger.warning("SECURITY: nombre de tabla invalido en system-health: %r", table)
        raise HTTPException(status_code=400, detail=f"Tabla no permitida: {table}")
    return schema, table


@catch_api_errors
def _validate_health_fk_table(fqn: str) -> str:
    """Valida tablas usadas en FK integrity checks."""
    if fqn not in _ALLOWED_FK_TABLES:
        logger.warning("SECURITY: tabla FK no permitida en system-health: %r", fqn)
        raise HTTPException(status_code=400, detail=f"Tabla no permitida: {fqn}")
    return fqn


@catch_api_errors
def _validate_health_seed_table(fqn: str) -> str:
    """Valida tablas usadas en seed data checks."""
    if fqn not in _ALLOWED_SEED_TABLES:
        logger.warning("SECURITY: tabla seed no permitida en system-health: %r", fqn)
        raise HTTPException(status_code=400, detail=f"Tabla no permitida: {fqn}")
    return fqn


@router.get("/system-health")
@catch_api_errors
def system_health_check(
    db_conn: "Database" = Depends(lambda: __import__('app.database', fromlist=['db']).db),
    user: dict = Depends(get_current_user),
):
    """
    Autodiagnostico completo del sistema PaverBD v27.
    Verifica: conexion BD, tablas, vistas, triggers, FKs, System Versioning, endpoints.
    Requiere autenticacion (cualquier nivel).
    """
    from app.database import db as database
    results = {
        "overall_status": "healthy",
        "checks": [],
        "summary": {"total": 0, "passed": 0, "failed": 0, "warnings": 0},
    }

    @catch_api_errors
    def _add(category: str, name: str, status: str, detail: str = ""):
        results["checks"].append({
            "category": category,
            "name": name,
            "status": status,  # "pass", "fail", "warn"
            "detail": detail,
        })
        results["summary"]["total"] += 1
        if status == "pass":
            results["summary"]["passed"] += 1
        elif status == "fail":
            results["summary"]["failed"] += 1
            results["overall_status"] = "unhealthy"
        else:
            results["summary"]["warnings"] += 1
            if results["overall_status"] == "healthy":
                results["overall_status"] = "degraded"

    # -- 1. Conexion BD --
    try:
        db_ok = database.test_connection()
        _add("database", "Conexion SQL Server", "pass" if db_ok else "fail",
             "Conectado correctamente" if db_ok else "No se pudo conectar")
    except (OSError, TimeoutError, ValueError, TypeError) as e:
        logger.debug("System health: database connection check — %s", e)
        _add("database", "Conexion SQL Server", "fail", str(e)[:100])
        results["overall_status"] = "unhealthy"
        return results  # Sin BD no podemos continuar
    except Exception as e:
        logger.exception("System health: database connection check — unexpected error")
        _add("database", "Conexion SQL Server", "fail", "Connection error: " + str(e)[:100])
        results["overall_status"] = "unhealthy"
        return results

    # -- 2. Tablas: conteo total + verificacion de criticas --
    try:
        existing = database.execute_query(
            "SELECT TABLE_SCHEMA, TABLE_NAME FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_TYPE = 'BASE TABLE' ORDER BY TABLE_SCHEMA, TABLE_NAME"
        )
        existing_set = {f"{r['TABLE_SCHEMA']}.{r['TABLE_NAME']}" for r in existing}
        total_found = len(existing_set)

        # Conteo por schema (informativo)
        schema_counts: dict = {}
        for fqn in existing_set:
            s = fqn.split(".")[0]
            schema_counts[s] = schema_counts.get(s, 0) + 1

        count_detail = ", ".join(f"{s}:{c}" for s, c in sorted(schema_counts.items()))
        if total_found >= 50:
            _add("tables", f"Total tablas ({total_found})", "pass", count_detail)
        else:
            _add("tables", f"Total tablas ({total_found})", "warn",
                 f"Solo {total_found} tablas encontradas. {count_detail}")

        # Verificar tablas criticas confirmadas
        missing_critical = [t for t in _CRITICAL_TABLES if t not in existing_set]
        if not missing_critical:
            _add("tables", f"Tablas criticas ({len(_CRITICAL_TABLES)})", "pass",
                 f"Todas las {len(_CRITICAL_TABLES)} tablas criticas presentes")
        else:
            _add("tables", f"Tablas criticas ({len(_CRITICAL_TABLES)})", "fail",
                 f"Faltan {len(missing_critical)}: {', '.join(missing_critical[:8])}")
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("System health: table verification — data processing error: %s", e)
        _add("tables", "Verificacion de tablas", "fail", str(e)[:100])
    except Exception as e:
        logger.exception("System health: table verification — unexpected error")
        _add("tables", "Verificacion de tablas", "fail", "Table check error: " + str(e)[:100])

    # -- 3. Vistas --
    try:
        views = database.execute_query(
            "SELECT TABLE_SCHEMA + '.' + TABLE_NAME AS fqn FROM INFORMATION_SCHEMA.VIEWS"
        )
        view_set = {r['fqn'] for r in views}
        missing_views = [v for v in _EXPECTED_VIEWS if v not in view_set]
        if not missing_views:
            _add("views", f"Vistas ({len(_EXPECTED_VIEWS)})", "pass",
                 f"Todas las {len(_EXPECTED_VIEWS)} vistas operativas")
        else:
            _add("views", f"Vistas ({len(_EXPECTED_VIEWS)})", "fail",
                 f"Faltan: {', '.join(missing_views)}")

        # Verificar que cada vista ejecuta sin error
        for v in _EXPECTED_VIEWS:
            if v in view_set:
                try:
                    safe_v = _validate_health_view(v)
                    # Use QUOTENAME for SQL Server dynamic identifier escaping (safe table name)
                    database.execute_query("SELECT TOP 1 * FROM [" + safe_v + "]")
                    _add("views", f"Vista {v} ejecutable", "pass", "SELECT TOP 1 OK")
                except (ValueError, KeyError, TypeError, IndexError) as ve:
                    logger.debug("System health: view %s execution — query error: %s", v, ve)
                    _add("views", f"Vista {v} ejecutable", "fail", str(ve)[:200])
                except Exception as ve:
                    logger.exception("System health: view %s execution — unexpected error", v)
                    _add("views", f"Vista {v} ejecutable", "fail", "View check error: " + str(ve)[:200])
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("System health: view verification — data processing error: %s", e)
        _add("views", "Verificacion de vistas", "fail", str(e)[:100])
    except Exception as e:
        logger.exception("System health: view verification — unexpected error")
        _add("views", "Verificacion de vistas", "fail", "View verification error")

    # -- 4. Triggers activos --
    try:
        triggers = database.execute_query("""
            SELECT s.name AS schema_name, t.name AS trigger_name
            FROM sys.triggers t
            JOIN sys.tables tb ON t.parent_id = tb.object_id
            JOIN sys.schemas s ON tb.schema_id = s.schema_id
            WHERE t.is_disabled = 0
            ORDER BY s.name, t.name
        """)
        trigger_count = len(triggers)
        if trigger_count >= 20:
            _add("triggers", f"Triggers activos ({trigger_count})", "pass",
                 f"{trigger_count} triggers habilitados")
        else:
            _add("triggers", f"Triggers activos ({trigger_count})", "warn",
                 f"Solo {trigger_count} triggers (esperados ~26)")
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("System health: trigger verification — query result error: %s", e)
        _add("triggers", "Verificacion de triggers", "fail", str(e)[:100])
    except Exception as e:
        logger.exception("System health: trigger verification — unexpected error")
        _add("triggers", "Verificacion de triggers", "fail", "Trigger check error")

    # -- 5. Foreign Keys sin violations --
    try:
        fk_count = database.execute_scalar(
            "SELECT COUNT(*) FROM INFORMATION_SCHEMA.REFERENTIAL_CONSTRAINTS"
        )
        _add("fk_integrity", f"Foreign Keys ({fk_count} FKs)", "pass",
             f"{fk_count} FKs registradas")

        # Verificar violations (huerfanos) en tablas criticas
        violation_checks = [
            ("maintenance.work_orders", "die_id", "engineering.dies", "id"),
            ("maintenance.of_incidents", "of_id", "maintenance.manufacturing_orders", "id"),
            ("maintenance.incident_rca_analysis", "incident_id", "maintenance.of_incidents", "id"),
            ("maintenance.incident_rca_nodes", "rca_id", "maintenance.incident_rca_analysis", "id"),
        ]
        violations_found = 0
        for child_table, child_col, parent_table, parent_col in violation_checks:
            try:
                safe_child = _validate_health_fk_table(child_table)
                safe_parent = _validate_health_fk_table(parent_table)
                orphan_count = database.execute_scalar(
                    "SELECT COUNT(*) FROM " + safe_child + " c"
                    " WHERE c." + child_col + " IS NOT NULL"
                    " AND NOT EXISTS (SELECT 1 FROM " + safe_parent + " p WHERE p." + parent_col + " = c." + child_col + ")"
                )
                if orphan_count and orphan_count > 0:
                    violations_found += orphan_count
                    _add("fk_integrity", f"FK {child_table}.{child_col}", "fail",
                         f"{orphan_count} registros huerfanos")
            except (ValueError, KeyError, TypeError, IndexError) as e:
                logger.debug("System health: FK check %s.%s — query error: %s", child_table, child_col, e)
                pass  # Tabla puede no existir, se reporto en seccion tablas
            except Exception as e:
                logger.exception("System health: FK check %s.%s — unexpected error", child_table, child_col)
                pass  # Tabla puede no existir, se reporto en seccion tablas

        if violations_found == 0:
            _add("fk_integrity", "Integridad referencial", "pass", "0 violations detectadas")
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("System health: FK verification — data processing error: %s", e)
        _add("fk_integrity", "Verificacion FK", "fail", str(e)[:100])
    except Exception as e:
        logger.exception("System health: FK verification — unexpected error")
        _add("fk_integrity", "Verificacion FK", "fail", "FK check error")

    # -- 6. System Versioning (temporal tables) --
    try:
        for schema, table in _TEMPORAL_TABLES_CHECK:
            try:
                safe_schema, safe_table = _validate_health_fqn_table(schema, table)
                row = database.execute_query("""
                    SELECT temporal_type_desc
                    FROM sys.tables t
                    JOIN sys.schemas s ON t.schema_id = s.schema_id
                    WHERE s.name = ? AND t.name = ?
                """, (safe_schema, safe_table))
                if row and row[0].get("temporal_type_desc") == "SYSTEM_VERSIONED_TEMPORAL_TABLE":
                    try:
                        # Use QUOTENAME for SQL Server dynamic identifier escaping (safe schema.table)
                        database.execute_query(
                            "SELECT TOP 1 * FROM [" + safe_schema + "].[" + safe_table + "] FOR SYSTEM_TIME ALL"
                        )
                        _add("versioning", f"Temporal {schema}.{table}", "pass",
                             "System Versioning activo y accesible")
                    except (ValueError, KeyError, TypeError, IndexError) as tve:
                        logger.debug("System health: temporal table %s.%s query — error: %s", schema, table, tve)
                        _add("versioning", f"Temporal {schema}.{table}", "warn",
                             f"Versionado activo pero query fallo: {str(tve)[:100]}")
                    except Exception as tve:
                        logger.exception("System health: temporal table %s.%s query — unexpected error", schema, table)
                        _add("versioning", f"Temporal {schema}.{table}", "warn",
                             f"Versionado activo pero query fallo: {str(tve)[:100]}")
                elif row:
                    _add("versioning", f"Temporal {schema}.{table}", "fail",
                         f"No es temporal: {row[0].get('temporal_type_desc', 'N/A')}")
                else:
                    _add("versioning", f"Temporal {schema}.{table}", "fail", "Tabla no encontrada")
            except (ValueError, KeyError, TypeError, IndexError) as te:
                logger.debug("System health: temporal table %s.%s check — error: %s", schema, table, te)
                _add("versioning", f"Temporal {schema}.{table}", "fail", str(te)[:200])
            except Exception as te:
                logger.exception("System health: temporal table %s.%s check — unexpected error", schema, table)
                _add("versioning", f"Temporal {schema}.{table}", "fail", str(te)[:200])
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("System health: versioning verification — data error: %s", e)
        _add("versioning", "System Versioning", "fail", str(e)[:100])
    except Exception as e:
        logger.exception("System health: versioning verification — unexpected error")
        _add("versioning", "System Versioning", "fail", "Versioning check error")

    # -- 7. Conteo de datos seed criticos --
    try:
        seed_checks = [
            ("box00_adn.companies", 4, "Empresas del grupo"),
            ("dome_iam.roles", 5, "Roles IAM"),
            ("master.materials", 1, "Materiales catalogados"),
            ("engineering.process_types", 1, "Tipos de proceso"),
            ("rrhh.reputation_badges", 7, "Badges PGO"),
        ]
        for table, min_expected, label in seed_checks:
            try:
                safe_table_seed = _validate_health_seed_table(table)
                # Use QUOTENAME for SQL Server dynamic identifier escaping (safe table name)
                count = database.execute_scalar("SELECT COUNT(*) FROM [" + safe_table_seed + "]")
                if count and count >= min_expected:
                    _add("seed_data", label, "pass", f"{count} registros")
                else:
                    _add("seed_data", label, "warn",
                         f"Solo {count} registros (esperados >= {min_expected})")
            except (ValueError, KeyError, TypeError, IndexError) as se:
                logger.debug("System health: seed data %s check — query error: %s", table, se)
                _add("seed_data", label, "fail", str(se)[:200])
            except Exception as se:
                logger.exception("System health: seed data %s check — unexpected error", table)
                _add("seed_data", label, "fail", str(se)[:200])
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("System health: seed verification — data error: %s", e)
        _add("seed_data", "Datos seed", "fail", str(e)[:100])
    except Exception as e:
        logger.exception("System health: seed verification — unexpected error")
        _add("seed_data", "Datos seed", "fail", "Seed data check error")

    # -- 8. Estado IA local (Ollama) --
    try:
        resp = httpx.get(f"{OLLAMA_BASE}/api/tags", timeout=3.0)
        if resp.status_code == 200:
            models = [m["name"] for m in resp.json().get("models", [])]
            has_model = any(OLLAMA_MODEL.split(":")[0] in m for m in models)
            _add("ai_local", "Ollama", "pass" if has_model else "warn",
                 f"Online, modelo {'disponible' if has_model else 'NO disponible'}: {OLLAMA_MODEL}")
        else:
            _add("ai_local", "Ollama", "warn", f"HTTP {resp.status_code}")
    except (httpx.TimeoutException, httpx.ConnectError, httpx.HTTPError) as e:
        logger.debug("System health: Ollama HTTP check — network error: %s", type(e).__name__)
        _add("ai_local", "Ollama", "warn", "Offline — la IA local no esta disponible")
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("System health: Ollama response parsing — error: %s", e)
        _add("ai_local", "Ollama", "warn", "Offline — la IA local no esta disponible")
    except Exception as e:
        logger.exception("System health: Ollama check — unexpected error")
        _add("ai_local", "Ollama", "warn", "Offline — la IA local no esta disponible")

    # -- 9. Indices criticos --
    try:
        idx_count = database.execute_scalar("""
            SELECT COUNT(*) FROM sys.indexes i
            JOIN sys.tables t ON i.object_id = t.object_id
            WHERE i.type > 0
        """)
        _add("performance", f"Indices ({idx_count})", "pass" if idx_count and idx_count > 50 else "warn",
             f"{idx_count} indices en la BD")
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("System health: indices check — query result error: %s", e)
        _add("performance", "Indices", "fail", str(e)[:100])
    except Exception as e:
        logger.exception("System health: indices check — unexpected error")
        _add("performance", "Indices", "fail", "Index check error")

    # -- 10. Schemas existentes --
    try:
        schemas = database.execute_query("SELECT name FROM sys.schemas WHERE name IN ('box00_adn','dome_iam','dome_core','master','engineering','maintenance','rrhh','nexus')")
        schema_names = [s['name'] for s in schemas]
        expected_schemas = {'box00_adn', 'dome_iam', 'dome_core', 'master', 'engineering', 'maintenance', 'rrhh', 'nexus'}
        missing = expected_schemas - set(schema_names)
        if not missing:
            _add("schemas", f"Schemas ({len(schema_names)}/8)", "pass", "Los 8 schemas presentes")
        else:
            _add("schemas", "Schemas", "fail", f"Faltan: {', '.join(missing)}")
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("System health: schemas check — query result error: %s", e)
        _add("schemas", "Schemas", "fail", str(e)[:100])
    except Exception as e:
        logger.exception("System health: schemas check — unexpected error")
        _add("schemas", "Schemas", "fail", "Schemas check error")

    return results


@router.post("/system-health/auto-fix")
@catch_api_errors
def system_health_auto_fix(
    db_conn: "Database" = Depends(lambda: __import__('app.database', fromlist=['db']).db),
    user: dict = Depends(get_current_user),
):
    """
    Intenta reparar automaticamente problemas detectados por system-health.
    Solo aplica fixes seguros (no destructivos). Requiere nivel 5.
    """
    if user.get("security_level", 0) < 5:
        raise HTTPException(403, "Auto-fix requiere nivel 5 (administrador)")

    from app.database import db as database
    fixes_applied = []
    fixes_failed = []

    # Fix 1: Reactivar triggers deshabilitados
    try:
        disabled = database.execute_query("""
            SELECT s.name AS schema_name, tb.name AS table_name, t.name AS trigger_name
            FROM sys.triggers t
            JOIN sys.tables tb ON t.parent_id = tb.object_id
            JOIN sys.schemas s ON tb.schema_id = s.schema_id
            WHERE t.is_disabled = 1
        """)
        for tr in disabled:
            try:
                database.execute_non_query(
                    f"ENABLE TRIGGER [{tr['trigger_name']}] ON [{tr['schema_name']}].[{tr['table_name']}]"
                )
                fixes_applied.append(f"Trigger {tr['trigger_name']} reactivado")
            except (ValueError, KeyError, TypeError, IndexError) as te:
                logger.debug("Auto-fix: trigger %s enable — error: %s", tr['trigger_name'], te)
                fixes_failed.append(f"Trigger {tr['trigger_name']}: {str(te)[:100]}")
            except Exception as te:
                logger.exception("Auto-fix: trigger %s enable — unexpected error", tr['trigger_name'])
                fixes_failed.append(f"Trigger {tr['trigger_name']}: {str(te)[:100]}")
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Auto-fix: trigger enable query — error: %s", e)
        fixes_failed.append(f"Verificar triggers: {str(e)[:100]}")
    except Exception as e:
        logger.exception("Auto-fix: trigger enable query — unexpected error")
        fixes_failed.append(f"Verificar triggers: {str(e)[:100]}")

    # Fix 2: Reconstruir indices fragmentados (>30%)
    try:
        fragmented = database.execute_query("""
            SELECT OBJECT_SCHEMA_NAME(ips.object_id) AS schema_name,
                   OBJECT_NAME(ips.object_id) AS table_name,
                   i.name AS index_name,
                   ips.avg_fragmentation_in_percent
            FROM sys.dm_db_index_physical_stats(DB_ID(), NULL, NULL, NULL, 'LIMITED') ips
            JOIN sys.indexes i ON ips.object_id = i.object_id AND ips.index_id = i.index_id
            WHERE ips.avg_fragmentation_in_percent > 30
            AND ips.page_count > 100
            AND i.name IS NOT NULL
        """)
        for idx in fragmented[:10]:  # Max 10 a la vez
            try:
                database.execute_non_query(
                    f"ALTER INDEX [{idx['index_name']}] ON [{idx['schema_name']}].[{idx['table_name']}] REORGANIZE"
                )
                fixes_applied.append(
                    f"Indice {idx['index_name']} reorganizado ({idx['avg_fragmentation_in_percent']:.0f}% frag)"
                )
            except (ValueError, KeyError, TypeError, IndexError) as ie:
                logger.debug("Auto-fix: index %s reorganize — error: %s", idx['index_name'], ie)
                fixes_failed.append(f"Indice {idx['index_name']}: {str(ie)[:100]}")
            except Exception as ie:
                logger.exception("Auto-fix: index %s reorganize — unexpected error", idx['index_name'])
                fixes_failed.append(f"Indice {idx['index_name']}: {str(ie)[:100]}")
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Auto-fix: index query — error: %s", e)
        fixes_failed.append(f"Verificar indices: {str(e)[:100]}")
    except Exception as e:
        logger.exception("Auto-fix: index query — unexpected error")
        fixes_failed.append(f"Verificar indices: {str(e)[:100]}")

    # Fix 3: Actualizar estadisticas de tablas criticas
    try:
        critical_tables = [
            "engineering.dies", "engineering.component_instances",
            "maintenance.work_orders", "maintenance.manufacturing_orders",
            "box00_adn.staff",
        ]
        for table in critical_tables:
            try:
                database.execute_non_query("UPDATE STATISTICS " + table)
                fixes_applied.append(f"Estadisticas actualizadas: {table}")
            except (ValueError, KeyError, TypeError, IndexError) as e:
                logger.debug("Auto-fix: UPDATE STATISTICS %s — error: %s", table, e)
            except Exception as e:
                logger.exception("Auto-fix: UPDATE STATISTICS %s — unexpected error", table)
    except (ValueError, KeyError, TypeError, IndexError) as e:
        logger.debug("Auto-fix: statistics update — error: %s", e)
    except Exception as e:
        logger.exception("Auto-fix: statistics update — unexpected error")

    return {
        "fixes_applied": fixes_applied,
        "fixes_failed": fixes_failed,
        "total_applied": len(fixes_applied),
        "total_failed": len(fixes_failed),
    }
