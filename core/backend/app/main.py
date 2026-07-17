"""
Punto de entrada principal de la aplicación PaverBD - GMAO API.
Configura FastAPI, middleware CORS, routers y eventos de ciclo de vida.
"""

import os
import asyncio
import logging
import logging.handlers
import psutil
from contextlib import asynccontextmanager
from datetime import datetime

from fastapi import FastAPI, Request, Header, Depends
from app.api.dependencies import require_security_level
from fastapi.exceptions import HTTPException
from fastapi.middleware.cors import CORSMiddleware

from app.config import settings
from app.logging_config import setup_logging
setup_logging(debug=settings.DEBUG, log_file=settings.LOG_FILE)

from app.database import db
# Pagination utilities available for all routers:
#   from app.api.pagination import PaginationParams, get_pagination, paginate_query, paginated_response
from app.middleware.audit import AuditMiddleware
from app.middleware.error_handler import ErrorHandlerMiddleware
from app.middleware.sanitize import SanitizeMiddleware
from app.middleware.session_context import SessionContextMiddleware
from app.middleware.csrf import CSRFMiddleware
from app.middleware.demo_mode import DemoModeMiddleware
from app.services.worker_leadership import (  # ADR-040 singleton workers BD lock
    acquire_worker_leadership,
    release_all_worker_leadership,
)
from app.workers.event_worker import event_worker_loop
from app.workers.event_bus_worker import event_bus_worker_loop  # GAP 1: bus distribuido replay/recovery
from app.workers.telemetry_aggregator import telemetry_aggregator_loop
from app.workers.visi_watcher import visi_watcher_loop
from app.workers.geometry_watcher import geometry_watcher_loop
from app.workers.reminder_worker import reminder_worker_loop
from app.workers.health_monitor import health_monitor_loop, get_health_monitor_state
from app.services.healthcheck_gate import healthcheck_gate_loop, get_gate_status, is_switchover_required  # FASE 1: E3 Switchover gate
from app.workers.pool_watchdog import pool_watchdog_loop  # ADR-011
from app.workers.ai_warmup import ai_warmup_once  # ADR-012
from app.workers.embedding_worker import embedding_worker_loop  # 2026-05-24
from app.workers.predictions_worker import predictions_worker_loop  # 2026-05-24
from app.workers.audit_anomaly_worker import audit_anomaly_worker_loop  # V443 LLM refinement 2026-05-24
from app.workers.concilio_worker import concilio_worker_loop             # V452 Concilio 9 expertos 2026-05-24
from app.workers.speech_worker import speech_worker_loop                 # V501 F3 BD habla Piper TTS 2026-05-27
from app.workers.stt_worker import stt_worker_loop                       # V710 BD escucha faster-whisper 2026-06-03
from app.workers.maintenance_scheduler import maintenance_scheduler_loop  # V712 T73 Programa Mantenimiento 2026-06-03
from app.workers.visi_trigger_worker import visi_trigger_worker_loop      # V510 VISI hotkey VBA trigger 2026-05-27
from app.workers.claude_session_capture import claude_session_capture_loop  # V512 captura conversaciones Claude 2026-05-27
from app.workers.epi_expiry_notifier import epi_expiry_notifier_loop          # V594 ISO 45001 EPI caducidad 2026-05-30
from app.workers.calibration_scheduler import calibration_scheduler_loop      # V593 ISO 17025 calibración 2026-05-30
# from app.workers.bcp_health_monitor import bcp_health_monitor_loop            # V590 ISO 22301 BCP componentes críticos 2026-05-30 — TEMP DESAC 2026-07-17
from app.workers.hash_chain_watchdog import hash_chain_watchdog_loop          # V580/V585/V586 SOC2 + ISO 27001 A.12.4 2026-05-30
from app.workers.federated_learning_aggregator import federated_learning_loop  # ADR-036 mesh federated H2 stub
from app.workers.ioc_propagator import ioc_propagator_loop                     # ADR-036 IoC mesh ciberseguridad H2 stub
from app.workers.pcf_carbon_batch import pcf_carbon_batch_loop                 # ISO 14067 §7.2.4 PCF semanal 2026-05-30
from app.workers.cosign_rotation_monitor import cosign_rotation_loop           # ADR-031 cert rotation 2026-05-30
from app.workers.drill_scheduler import drill_scheduler_loop                   # ADR-027 ISO 22301 §8.5 DR drill 2026-05-30
from app.workers.mesh_peer_discovery import mesh_peer_discovery_loop           # ADR-036 mesh topology discovery 2026-05-31
from app.workers.telemetry_inverse import telemetry_inverse_loop               # ADR-025 canal telemetría inversa H2 stub 2026-05-31
from app.workers.hub_telemetry_aggregator import hub_telemetry_aggregator_loop # ADR-025 Hub agregador cross-cajas 2026-05-31
from app.workers.iatf_compliance_audit_worker import iatf_compliance_audit_worker_loop  # Worker 28 — IATF 16949 nightly 02:00 UTC 2026-06-03
from app.utils.optimistic_locking_scanner import run_startup_sync as _ol_startup_sync  # ADR-014 V406
from app.middleware.security import SecurityHeadersMiddleware
from app.middleware.cache import CacheHeadersMiddleware
from app.middleware.rate_limit import limiter, rate_limit_exceeded_handler, PathRateLimitMiddleware
from app.middleware.auth_rate_limit import AuthRateLimitMiddleware  # A5: IP+user rate-limit + backoff
from app.middleware.user_tier_rate_limit import UserTierRateLimitMiddleware  # GAP 6: user-tier rate-limit (admin=unlimited, user=100/min, anon=30/min)
from app.middleware.feature_usage import FeatureUsageMiddleware
from slowapi.errors import RateLimitExceeded
from app.services.resilience import init_resilience
from app.services.mqtt_bridge import mqtt_bridge
from app.services.message_queue import init_message_queue, close_message_queue  # OPUS: MESSAGE QUEUE
from app.routers import engineering_components  # Engineering Components VISI loader
from app.routers import admin  # Admin Debug Endpoints (RLS context, audit trail)
from app.routers import monitoring_visi  # 2026-07-17: VISI extraction health monitoring

from app.api.routes import (
    accounting,
    auth,
    behavioral,
    system_status,
    dies,
    components,
    components_import,
    tonnage_gate,
    work_orders,
    work_order_operations,
    stock,
    masters,
    dashboard,
    dome,
    exports,
    users,
    bulk,
    crud_generic,
    db_explorer,
    i18n,
    sidebar,
    traceability,
    iot,
    work_cells,
    manufacturing_orders,
    incidents,
    oee,
    cnc_programs,
    emergency,
    inspections,
    dimensional_reports,
    phases,
    documents,
    ai,
    rrhh,
    rrhh_empleados,
    history,
    machines,
    mtm,
    quality_flags,
    telemetry,
    products,
    images,
    knowledge,
    meetings,
    external_projects,
    visi_integration,
    visi_component_loader,  # P0.1: JSON base64 loader (/visi/load-wkf-json) + multipart /visi/load-wkf
    visi_import_v479,  # V479+V510 preview-import + browse-folder + trigger-from-bd
    product_versions,
    raw_materials,
    commercial_legacy as commercial,  # DEPRECATED: usar commercial_v2 — mantener para backwards compatibility
    quality_module,
    production_module,
    docvault,
    costing_module,
    logistics_module,
    financial_module,
    strip_designs,
    gct,
    compliance,
    sustainability,
    procurement,
    security,
    engineering,
    engineering_m2110_instantiation,  # M2110 Die instantiation endpoint
    quality_advanced,
    supply_chain,
    sustainability_esg,
    digital_thread,
    lifecycle,
    financial_controller,
    ai_db_admin,
    ai_analysis,
    ai_chat,
    ai_sql_sandbox,
    ai_vision,
    ai_m365,
    ai_copilot,
    security_ai,           # Sonnet-AA2 2026-06-03 LLM local (paverbd-security:8b)
    ingenieria_chat,       # Sonnet-AA2 2026-06-03 LLM local (paverbd-experts:7b-v3.1)
    rdi,
    him,
    audit,
    audit_portal,
    preaudit,
    suggestions,
    notifications,
    sage,
    geometry,
    master_data,
    kanban,
    maintenance_kanban,
    machining_templates,
    approvals,
    document_chain,
    production_kiosk,
    quality_reactive,
    engineering_workflow,
    commercial_v2,
    ppap,
    subcontracting,
    operator_machines,
    reports,
    suppliers,
    spare_parts,
    department_relations,
    tutorials,
    data_quality,
    design_projects,
    finished_goods,
    payment_tracking,
    epi_management,
    it_tickets,
    incoming_quality,
    supplier_contracts,
    shipping,
    inter_company,
    cannibalism,
    normalized_components,
    component_creation,
    concilio_v27,
    simulations,
    claude_sync,
    health,
    cascade,
    backup,
    automation,
    calculation_engines,
    staff_management,
    convenio,
    maintenance_bd,
    maintenance_reports,
    ai_health,
    rrhh_iluo,
    rrhh_training,
    rrhh_wellbeing,
    rrhh_assignments,
    cam_integration,
    isa95_vda,
    gmao,
    wire_edm,
    admin_database,
    rbac,
    gap9_batches,
    gap6_clustering,
    gap7_compliance,
    gap1_reporting,
    gap8_rbac,
    triple_check,
    andon_iot,
    visual_management,
    plc_endpoints,
    nexus_queues,
    notary_timestamps,
    dashboards_v243,
    kpi_summary,
    webauthn_real,
    gdpr,
    user_consent,  # P1.2-G6 GDPR Art. 7 user consent management
    tipificacion_tiempo,
    ai_hitl,
    workers_health,
    companies as companies_router,
    ui_matrix,
    ui_layouts,  # V513 panels redimensionables persistentes 2026-05-27
    ai_voice,    # V501 BD habla (POST /speak + GET /audio/{id}) 2026-05-27
    ai_dashboard,
    ai_zero_typing,  # Concilio acción 4 2026-05-27 — wire ai.zero_typing_violations frontend
    analytics,       # V587/V590/V593/V594/V595/V596 analytics views 2026-05-30
    material_recommendations,  # V599+V600 Director 2026-05-30 material estampado→componentes
    qr_decode,                 # NM3-2 ISO 45001 §10.2 QR scan máquina/troquel 2026-05-30
    enjambre,                  # ADR-025 enjambre folder introspection 2026-05-30
    system_health_executive,   # Health aggregator ejecutivo Director 2026-05-30
    metrics_prometheus,        # ADR-032 Prometheus scrape endpoint 2026-05-31
    prometheus_alerts,         # AlertManager webhook receiver 2026-07-15
    constitucion,              # Constitution.md from hub/cupula-cuantica 2026-05-31
    system_health_full,        # On-demand verify+perf audit Director 2026-05-31
    master,                    # CSR requirements + interchangeability groups 2026-05-31
    spare_part_traceability,   # V681 IATF Recambios R3 lot trace FIFO cradle-to-grave 2026-06-03
    spare_part_approvals,      # V682 IATF Recambios R9 sign-off Concilio Ingeniería 2026-06-03
    ppap_retention,            # V683 IATF Recambios R13 PPAP retention 5 años override 2026-06-03
    run_at_rate_cards,         # V684 IATF Recambios R14 Run-at-Rate Cards 2026-06-03
    sgc_records,               # V756 SGC Management Records (ISO 9001 / IATF) Ola 2 B1
    legal_records,             # V757 Registros legales RGPD / ISO 27001 / TISAX Ola 2 B2
    governance_records,        # V758 Gobierno multi-sistema (4.1/4.2/5.2/7.4/8.7/A.5.24-27) Ola 3A
    stt,                       # V710 STT Zero-Typing speech.heard_audio 2026-06-03
    maintenance,               # V712 T73 Programa Mantenimiento 2026-06-03
    sync_routing,              # OPUS BLOQUE C: Routing endpoints con RLS fail-closed 2026-07-08
    recambios,                 # Recambios/Troqueles schema maintenance_recambios (13 endpoints) 2026-07-12
)
# PaverOS Fase 1 Recambios — ADR-004 (V001-V008 deployados PROD 2026-05-17)
from app.api.routes.paveros import router as paveros_router

# Logging is now configured via app.logging_config.setup_logging (called above)
logger = logging.getLogger(__name__)


# TEMPORARY WORKAROUND: Use event handlers instead of lifespan (fixes infinite cycle)
startup_done = False
_worker_tasks = []

async def startup_handler():
    """Startup event handler."""
    global startup_done, _worker_tasks
    logger.info("Iniciando PaverBD API...")

    # === SECURITY CHECK: Bloquear DEBUG=true en producción ===
    # OWASP A01:2021 – Broken Access Control
    # Stack traces expuestos = information disclosure (CVSS 7.8)
    logger.info(f"Environment: {settings.ENVIRONMENT}")
    logger.info(f"Debug mode: {settings.DEBUG}")

    if settings.ENVIRONMENT == "production" and settings.DEBUG:
        error_msg = (
            "SECURITY ERROR: DEBUG=true is NOT allowed in production environment. "
            "Change ENVIRONMENT=development or set DEBUG=false in .env. "
            "Stack traces must NOT be exposed in production."
        )
        logger.critical(error_msg)
        raise RuntimeError(error_msg)

    # ✅ Inicializar pool de conexiones BD EN BACKGROUND (no bloquea startup)
    # FIX OPUS 2026-07-01: Mover DB init fuera del critical path
    # db.ensure_pool_initialized() abre 20 conexiones secuencialmente con timeout 10s cada una
    # Si SQL está caído → ~230 segundos bloqueando startup → puerto 8012 nunca abre
    # Solución: fire-and-forget background task → startup_handler retorna en <2s
    async def _init_db_background():
        """Initialize DB pool in background — never blocks ASGI startup."""
        try:
            await asyncio.to_thread(db.ensure_pool_initialized)
            logger.info("Pool de conexiones BD inicializado (background task).")
            await asyncio.to_thread(db.test_connection)
            logger.info("Test de conexión a BD completado (background).")
            try:
                init_resilience(db)
                logger.info("Servicios de resilencia inicializados")
            except Exception as e:
                logger.warning("Resilencia parcialmente inicializada: %s", e)
        except Exception as e:
            # Log error but DO NOT raise — startup must NOT fail due to SQL unavailability
            logger.critical("DB init background (no bloquea arranque): %s", e)

    # Start background task (fire-and-forget)
    _worker_tasks.append(asyncio.create_task(_init_db_background(), name="db_init_background"))
    logger.info("DB pool initialization started in background — startup continues")

    # Crear directorios
    for directory in [os.path.join(settings.STORAGE_ROOT, settings.MODELS_3D_DIR),
                      os.path.join(settings.STORAGE_ROOT, settings.DOCUMENTS_DIR),
                      settings.VISI_STRIP_DESIGNS_PATH]:
        os.makedirs(directory, exist_ok=True)

    for visi_subdir in ("analyses", "images", "stl", "csv"):
        os.makedirs(os.path.join(settings.VISI_STORAGE_ROOT, visi_subdir), exist_ok=True)

    logger.info("Directorios de almacenamiento verificados")

    # ── MESSAGE QUEUE (OPUS: sincronización cajas distribuidas) ──────────────────
    try:
        await init_message_queue()
        logger.info("MESSAGE QUEUE inicializado (Redis + sync listener)")
    except Exception as e:
        logger.error("Error inicializando MESSAGE QUEUE: %s", e)

    # ── Activar Workers Background ──────────────────────────────────────────────
    if settings.WORKERS_ENABLED:
        logger.info("Activando workers background...")

        # Worker 1: Event Worker (nexus.event_bus) — ADR-040 singleton
        try:
            if await acquire_worker_leadership("event_worker"):
                t = asyncio.create_task(event_worker_loop(), name="nexus_event_worker")
                _worker_tasks.append(t)
                logger.info("Worker [event_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [event_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [event_worker] no pudo iniciarse: %s", e)

        # Worker 1b: Distributed Event Bus (GAP 1) — Redis Streams + BD replay/recovery.
        # Singleton ADR-040: un solo líder consume; replay durable garantiza no-pérdida.
        try:
            if await acquire_worker_leadership("event_bus_worker"):
                t = asyncio.create_task(event_bus_worker_loop(), name="event_bus_worker")
                _worker_tasks.append(t)
                logger.info("Worker [event_bus_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [event_bus_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [event_bus_worker] no pudo iniciarse: %s", e)

        # Worker 2: Telemetry Aggregator — ADR-040 singleton
        try:
            if await acquire_worker_leadership("telemetry_aggregator"):
                t = asyncio.create_task(telemetry_aggregator_loop(), name="telemetry_aggregator")
                _worker_tasks.append(t)
                logger.info("Worker [telemetry_aggregator] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [telemetry_aggregator] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [telemetry_aggregator] no pudo iniciarse: %s", e)

        # Worker 3: VISI File Watcher — ADR-040 singleton
        try:
            if await acquire_worker_leadership("visi_watcher"):
                t = asyncio.create_task(visi_watcher_loop(), name="visi_watcher")
                _worker_tasks.append(t)
                logger.info("Worker [visi_watcher] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [visi_watcher] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [visi_watcher] no pudo iniciarse: %s", e)

        # Worker 4: Geometry File Watcher — ADR-040 singleton
        try:
            if await acquire_worker_leadership("geometry_watcher"):
                t = asyncio.create_task(geometry_watcher_loop(), name="geometry_watcher")
                _worker_tasks.append(t)
                logger.info("Worker [geometry_watcher] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [geometry_watcher] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [geometry_watcher] no pudo iniciarse: %s", e)

        # Worker 5: Reminder Worker — ADR-040 singleton
        try:
            if await acquire_worker_leadership("reminder_worker"):
                t = asyncio.create_task(reminder_worker_loop(), name="reminder_worker")
                _worker_tasks.append(t)
                logger.info("Worker [reminder_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [reminder_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [reminder_worker] no pudo iniciarse: %s", e)

        # Worker 6: Health Monitor IT — ADR-040 singleton
        try:
            if await acquire_worker_leadership("health_monitor"):
                t = asyncio.create_task(health_monitor_loop(), name="health_monitor")
                _worker_tasks.append(t)
                logger.info("Worker [health_monitor] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [health_monitor] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [health_monitor] no pudo iniciarse: %s", e)

        # Worker 6.5: Healthcheck Gate (FASE 1 E3 Switchover) — 2026-06-29
        # Monitorea 4 métricas críticas: CPU, Memory, DB latency, RLS denials
        # Si 2+ fallan → abre circuit-breaker para switchover automático
        try:
            t = asyncio.create_task(healthcheck_gate_loop(db), name="healthcheck_gate")
            _worker_tasks.append(t)
            logger.info("Worker [healthcheck_gate] iniciado — FASE 1 E3 circuit-breaker activo")
        except Exception as e:
            logger.error("Worker [healthcheck_gate] no pudo iniciarse: %s", e)

        # Worker 7: Pool Watchdog (ADR-011, 2026-05-20) — ADR-040 singleton
        # Detecta y libera conexiones zombie del pool (threads de event_worker
        # que se cuelgan tras asyncio.wait_for timeout). Defensa estructural
        # contra exhaustion del pool por leaks.
        try:
            if await acquire_worker_leadership("pool_watchdog"):
                t = asyncio.create_task(pool_watchdog_loop(), name="pool_watchdog")
                _worker_tasks.append(t)
                logger.info("Worker [pool_watchdog] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [pool_watchdog] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [pool_watchdog] no pudo iniciarse: %s", e)

        # One-shot 8: AI Warmup (ADR-012, 2026-05-20) — ADR-040 singleton
        # Precarga modelos Ollama clave (qwen2.5-coder:7b, paverbd-experts:7b) en
        # VRAM al startup para eliminar la latencia 8-9s del primer request usuario
        # al AiPanel. Es un one-shot (no loop): se ejecuta una vez y termina.
        try:
            if await acquire_worker_leadership("ai_warmup"):
                t = asyncio.create_task(ai_warmup_once(), name="ai_warmup")
                _worker_tasks.append(t)
                logger.info("One-shot [ai_warmup] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("One-shot [ai_warmup] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("One-shot [ai_warmup] no pudo iniciarse: %s", e)

        # Worker 9: Embedding Worker (2026-05-24) — ADR-040 singleton
        # Procesa ai.embedding_queue → ai.embeddings via Ollama paverbd-embedding:latest.
        # V441 backfill poblo 268 rows pending esperando este worker.
        # Configurable via env: EMBEDDING_WORKER_ENABLED (default true).
        try:
            if await acquire_worker_leadership("embedding_worker"):
                t = asyncio.create_task(embedding_worker_loop(), name="embedding_worker")
                _worker_tasks.append(t)
                logger.info("Worker [embedding_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [embedding_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [embedding_worker] no pudo iniciarse: %s", e)

        # Worker 10: Predictions Worker (2026-05-24) — ADR-040 singleton
        # Procesa ai.prediction_queue → ai.predictions via Ollama paverbd-experts:7b.
        # V453 poblo 557 rows pending (5 modelos: die_wear, quality_defect, oee_anomaly,
        # component_failure, maintenance_time). Configurable via env:
        # PREDICTION_WORKER_ENABLED (default true), PREDICTION_BATCH_SIZE=10, PREDICTION_INTERVAL_S=60.
        try:
            if await acquire_worker_leadership("predictions_worker"):
                t = asyncio.create_task(predictions_worker_loop(), name="predictions_worker")
                _worker_tasks.append(t)
                logger.info("Worker [predictions_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [predictions_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [predictions_worker] no pudo iniciarse: %s", e)

        # Worker 11: Concilio Worker (V452, 2026-05-24) — ADR-040 singleton
        # Consume ai.concilio_review_requests: lanza 9 paverbd-experts paralelos
        # (uno por dominio) para validar migraciones SQL antes de aplicarlas.
        # sp_concilio_record_opinion calcula aggregate automaticamente al completar.
        # Configurable via env: CONCILIO_WORKER_ENABLED (default true), interval 60s.
        try:
            if await acquire_worker_leadership("concilio_worker"):
                t = asyncio.create_task(concilio_worker_loop(), name="concilio_worker")
                _worker_tasks.append(t)
                logger.info("Worker [concilio_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [concilio_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [concilio_worker] no pudo iniciarse: %s", e)

        # Worker 12: Audit Anomaly Worker (V443, 2026-05-24) — ADR-040 singleton
        # Refina ai.audit_anomalies (165 rule-based de V443) con LLM paverbd-experts:7b.
        # Discrimina false positives de amenazas reales, ajusta severity y score.
        # Configurable via env: AUDIT_ANOMALY_WORKER_ENABLED (default true), interval 5 min.
        try:
            if await acquire_worker_leadership("audit_anomaly_worker"):
                t = asyncio.create_task(audit_anomaly_worker_loop(), name="audit_anomaly_worker")
                _worker_tasks.append(t)
                logger.info("Worker [audit_anomaly_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [audit_anomaly_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [audit_anomaly_worker] no pudo iniciarse: %s", e)

        # Worker 13: Speech Worker Piper TTS (V501 F3, 2026-05-27) — ADR-040 singleton
        # Procesa ai.spoken_responses status='pending' → Piper TTS → WAV → status='ready'.
        # Sin Piper instalado: marca cada item como error con mensaje claro.
        # Configurable env: SPEECH_WORKER_ENABLED, SPEECH_PIPER_BIN, SPEECH_PIPER_MODEL.
        try:
            if await acquire_worker_leadership("speech_worker"):
                t = asyncio.create_task(speech_worker_loop(), name="speech_worker")
                _worker_tasks.append(t)
                logger.info("Worker [speech_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [speech_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [speech_worker] no pudo iniciarse: %s", e)

        # Worker 13b: STT Worker faster-whisper (V710, 2026-06-03) — ADR-040 singleton
        # Procesa speech.heard_audio processing_status='PENDING' → faster-whisper → 'DONE'.
        # Sin faster-whisper instalado: worker idle hasta resolución (no marca FAILED).
        # Configurable env: STT_WORKER_ENABLED, STT_MODEL_SIZE, STT_DEVICE, STT_LANGUAGE.
        try:
            if await acquire_worker_leadership("stt_worker"):
                t = asyncio.create_task(stt_worker_loop(), name="stt_worker")
                _worker_tasks.append(t)
                logger.info("Worker [stt_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [stt_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [stt_worker] no pudo iniciarse: %s", e)

        # Worker 13c: Maintenance Scheduler (V712, T73, 2026-06-03) — ADR-040 + ADR-046
        # Ejecuta sp_maint_{daily,weekly,monthly,quarterly,annual} segun horario.
        # Spec: F:\PaverOS\Manteniment\PROGRAMA_MANTENIMIENTO_PAVEROS.md
        # 5 INVs INV-MAINT-{DAILY|WEEKLY|MONTHLY|QUARTERLY|ANNUAL}-RECENT.
        try:
            if await acquire_worker_leadership("maintenance_scheduler"):
                t = asyncio.create_task(maintenance_scheduler_loop(), name="maintenance_scheduler")
                _worker_tasks.append(t)
                logger.info("Worker [maintenance_scheduler] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [maintenance_scheduler] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [maintenance_scheduler] no pudo iniciarse: %s", e)

        # Worker 14: VISI Trigger Worker (V510, 2026-05-27) — ADR-040 singleton
        # Polling F:/PaverOS/storage/visi/trigger/*.json (trigger files escritos
        # por macro VBA hotkey Ctrl+Shift+P dentro VISI). Llama internamente al
        # pipeline _run_extract_and_adapt sin HTTP ni auth (service account context).
        # Frontend `/ingenieria/import-visi` muestra preview → Director confirma.
        try:
            if await acquire_worker_leadership("visi_trigger_worker"):
                t = asyncio.create_task(visi_trigger_worker_loop(), name="visi_trigger_worker")
                _worker_tasks.append(t)
                logger.info("Worker [visi_trigger_worker] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [visi_trigger_worker] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [visi_trigger_worker] no pudo iniciarse: %s", e)

        # Worker 15: Claude Session Capture (V512, 2026-05-27) — ADR-040 singleton
        # Polling .jsonl files de Claude Code (C:/Users/.../.claude/projects/*.jsonl)
        # persiste cada turn en ai.messages + ai.conversations (idempotente via
        # external_message_id). Doctrina bootstrap teacher-student Director: "todas
        # conversaciones y acciones quedan registradas para training futuro".
        # DESACTIVADO: problemas al insertar conversaciones (model_id NULL)
        if settings.CLAUDE_SESSION_CAPTURE_ENABLED:
            try:
                if await acquire_worker_leadership("claude_session_capture"):
                    t = asyncio.create_task(claude_session_capture_loop(), name="claude_session_capture")
                    _worker_tasks.append(t)
                    logger.info("Worker [claude_session_capture] iniciado (lider pid=%d).", os.getpid())
                else:
                    logger.info("Worker [claude_session_capture] standby — lider en otro proceso.")
            except Exception as e:
                logger.error("Worker [claude_session_capture] no pudo iniciarse: %s", e)
        else:
            logger.info("Worker [claude_session_capture] desactivado (CLAUDE_SESSION_CAPTURE_ENABLED=false)")

        # Worker 16: EPI Expiry Notifier (V594, 2026-05-30) — ISO 45001 §8.1.2 — ADR-040 singleton
        try:
            if await acquire_worker_leadership("epi_expiry_notifier"):
                t = asyncio.create_task(epi_expiry_notifier_loop(), name="epi_expiry_notifier")
                _worker_tasks.append(t)
                logger.info("Worker [epi_expiry_notifier] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [epi_expiry_notifier] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [epi_expiry_notifier] no pudo iniciarse: %s", e)

        # Worker 17: Calibration Scheduler (V593, 2026-05-30) — ISO 17025 §6.4 — ADR-040 singleton
        try:
            if await acquire_worker_leadership("calibration_scheduler"):
                t = asyncio.create_task(calibration_scheduler_loop(), name="calibration_scheduler")
                _worker_tasks.append(t)
                logger.info("Worker [calibration_scheduler] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [calibration_scheduler] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [calibration_scheduler] no pudo iniciarse: %s", e)

        # Worker 18: BCP Health Monitor (V590, 2026-05-30) — ISO 22301 §8.4 — ADR-040 singleton
        # TODO: TEMPORAL DESACTIVADO 2026-07-17 — RLS conflicto en action_items (error 33504)
        # try:
        #     if await acquire_worker_leadership("bcp_health_monitor"):
        #         t = asyncio.create_task(bcp_health_monitor_loop(), name="bcp_health_monitor")
        #         _worker_tasks.append(t)
        #         logger.info("Worker [bcp_health_monitor] iniciado (lider pid=%d).", os.getpid())
        #     else:
        #         logger.info("Worker [bcp_health_monitor] standby — lider en otro proceso.")
        # except Exception as e:
        #     logger.error("Worker [bcp_health_monitor] no pudo iniciarse: %s", e)
        logger.warning("Worker [bcp_health_monitor] DESACTIVADO (RLS action_items conflict)")

        # Worker 19: Hash Chain Watchdog (V580/V585/V586, 2026-05-30) — SOC2 + ISO 27001 A.12.4 — ADR-040 singleton
        try:
            if await acquire_worker_leadership("hash_chain_watchdog"):
                t = asyncio.create_task(hash_chain_watchdog_loop(), name="hash_chain_watchdog")
                _worker_tasks.append(t)
                logger.info("Worker [hash_chain_watchdog] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [hash_chain_watchdog] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [hash_chain_watchdog] no pudo iniciarse: %s", e)

        # Worker 20: Federated Learning Aggregator (ADR-036, 2026-05-30) — H2 stub — ADR-040 singleton
        try:
            if await acquire_worker_leadership("federated_learning_aggregator"):
                t = asyncio.create_task(federated_learning_loop(), name="federated_learning")
                _worker_tasks.append(t)
                logger.info("Worker [federated_learning_aggregator] iniciado (lider pid=%d, H2 stub).", os.getpid())
            else:
                logger.info("Worker [federated_learning_aggregator] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [federated_learning] no pudo iniciarse: %s", e)

        # Worker 21: IoC Propagator (ADR-036, 2026-05-30) — H2 stub — ADR-040 singleton
        try:
            if await acquire_worker_leadership("ioc_propagator"):
                t = asyncio.create_task(ioc_propagator_loop(), name="ioc_propagator")
                _worker_tasks.append(t)
                logger.info("Worker [ioc_propagator] iniciado (lider pid=%d, H2 stub).", os.getpid())
            else:
                logger.info("Worker [ioc_propagator] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [ioc_propagator] no pudo iniciarse: %s", e)

        # Worker 22: PCF Carbon Batch (ISO 14067 §7.2.4, 2026-05-30) — semanal — ADR-040 singleton
        try:
            if await acquire_worker_leadership("pcf_carbon_batch"):
                t = asyncio.create_task(pcf_carbon_batch_loop(), name="pcf_carbon_batch")
                _worker_tasks.append(t)
                logger.info("Worker [pcf_carbon_batch] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [pcf_carbon_batch] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [pcf_carbon_batch] no pudo iniciarse: %s", e)

        # Worker 23: Cosign Rotation Monitor (ADR-031, 2026-05-30) — diario — ADR-040 singleton
        try:
            if await acquire_worker_leadership("cosign_rotation_monitor"):
                t = asyncio.create_task(cosign_rotation_loop(), name="cosign_rotation")
                _worker_tasks.append(t)
                logger.info("Worker [cosign_rotation_monitor] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [cosign_rotation_monitor] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [cosign_rotation] no pudo iniciarse: %s", e)

        # Worker 24: Drill Scheduler (ADR-027 ISO 22301 §8.5, 2026-05-30) — diario — ADR-040 singleton
        try:
            if await acquire_worker_leadership("drill_scheduler"):
                t = asyncio.create_task(drill_scheduler_loop(), name="drill_scheduler")
                _worker_tasks.append(t)
                logger.info("Worker [drill_scheduler] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [drill_scheduler] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [drill_scheduler] no pudo iniciarse: %s", e)

        # Worker 25: Mesh Peer Discovery (ADR-036, 2026-05-31) — 10min poll — ADR-040 singleton
        try:
            if await acquire_worker_leadership("mesh_peer_discovery"):
                t = asyncio.create_task(mesh_peer_discovery_loop(), name="mesh_peer_discovery")
                _worker_tasks.append(t)
                logger.info("Worker [mesh_peer_discovery] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [mesh_peer_discovery] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [mesh_peer_discovery] no pudo iniciarse: %s", e)

        # Worker 26: Telemetry Inverse (ADR-025, 2026-05-31) — 5min batch push — ADR-040 singleton
        try:
            if await acquire_worker_leadership("telemetry_inverse"):
                t = asyncio.create_task(telemetry_inverse_loop(), name="telemetry_inverse")
                _worker_tasks.append(t)
                logger.info("Worker [telemetry_inverse] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [telemetry_inverse] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [telemetry_inverse] no pudo iniciarse: %s", e)

        # Worker 27: Hub Telemetry Aggregator (ADR-025, 2026-05-31) — 1min poll Hub-side — ADR-040 singleton
        try:
            if await acquire_worker_leadership("hub_telemetry_aggregator"):
                t = asyncio.create_task(hub_telemetry_aggregator_loop(), name="hub_telemetry_aggregator")
                _worker_tasks.append(t)
                logger.info("Worker [hub_telemetry_aggregator] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [hub_telemetry_aggregator] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [hub_telemetry_aggregator] no pudo iniciarse: %s", e)

        # Worker 28: IATF Compliance Audit (2026-06-03) — nightly 02:00 UTC INV IATF + reporte — ADR-040 singleton
        try:
            if await acquire_worker_leadership("iatf_compliance_audit"):
                t = asyncio.create_task(iatf_compliance_audit_worker_loop(), name="iatf_compliance_audit")
                _worker_tasks.append(t)
                logger.info("Worker [iatf_compliance_audit] iniciado (lider pid=%d).", os.getpid())
            else:
                logger.info("Worker [iatf_compliance_audit] standby — lider en otro proceso.")
        except Exception as e:
            logger.error("Worker [iatf_compliance_audit] no pudo iniciarse: %s", e)

        active = sum(1 for t in _worker_tasks if not t.done())
        logger.info("Workers/one-shots activos: %d / 28", active)
    else:
        logger.warning("WORKERS_ENABLED=False — todos los workers background DESACTIVADOS.")

    # ── ADR-014 V406: auto-sync registry endpoints optimistic locking ──────────
    try:
        await asyncio.to_thread(_ol_startup_sync, app, db)
    except Exception as e:
        logger.warning("Optimistic locking startup sync failed: %s", e)

    # Iniciar MQTT Bridge (Sprint 2) — no arranca si MQTT_DISABLED=true
    try:
        mqtt_bridge.start()
    except Exception as e:
        logger.warning("MQTT Bridge no se pudo iniciar: %s", e)

    startup_done = True

async def shutdown_handler():
    """Shutdown event handler."""
    global _worker_tasks, startup_done
    logger.info("Cerrando PaverBD API...")
    for task in _worker_tasks:
        if task and not task.done():
            task.cancel()
            try:
                await task
            except asyncio.CancelledError:
                pass
    # ADR-040: liberar locks de liderazgo y cancelar heartbeats antes de cerrar BD
    try:
        await release_all_worker_leadership()
        logger.info("Worker leadership locks liberados (ADR-040).")
    except Exception as e:
        logger.warning("Error liberando worker leadership locks: %s", e)
    # Detener MQTT Bridge (Sprint 2)
    try:
        mqtt_bridge.stop()
    except Exception as e:
        logger.debug("MQTT Bridge shutdown: %s", e)

    # Cerrar MESSAGE QUEUE (OPUS)
    try:
        await close_message_queue()
        logger.info("MESSAGE QUEUE cerrado.")
    except Exception as e:
        logger.warning("Error cerrando MESSAGE QUEUE: %s", e)

    db.close()
    logger.info("Pool de conexiones cerrado.")
    # SONNET FIX: Sleep 1s para permitir que Windows libere el socket antes de rebind
    await asyncio.sleep(1)


# Crear instancia de FastAPI (sin lifespan - usando event handlers para evitar infinite cycle)
# P2.1: OpenAPI/Swagger enabled en TODOS los ambientes (excepto cuando DISABLE_OPENAPI_DOCS=true)
_fastapi_kwargs = dict(
    title=settings.APP_TITLE,
    version=settings.APP_VERSION,
    description="API GMAO para gestión de troqueles, componentes, órdenes de trabajo y stock.",
    docs_url="/docs" if not os.getenv("DISABLE_OPENAPI_DOCS") == "true" else None,
    redoc_url="/redoc" if not os.getenv("DISABLE_OPENAPI_DOCS") == "true" else None,
    openapi_url="/openapi.json" if not os.getenv("DISABLE_OPENAPI_DOCS") == "true" else None,
)

app = FastAPI(**_fastapi_kwargs)


# --- Guard SOLO LECTURA para sesiones de escaparate (demo-login readonly=True) ---
# Modo IMPLEMENTACION: entra todo el mundo pero NO puede modificar nada.
# Bloquea POST/PUT/PATCH/DELETE si el token lleva readonly=True (excepto /auth/*).
@app.middleware("http")
async def readonly_showroom_guard(request, call_next):
    if request.method in ("POST", "PUT", "PATCH", "DELETE") and not request.url.path.startswith("/api/v1/auth/"):
        _token = request.cookies.get("access_token")
        if not _token:
            _authz = request.headers.get("Authorization", "")
            if _authz.startswith("Bearer "):
                _token = _authz[7:]
        if _token:
            try:
                import jwt as _jwt
                _p = _jwt.decode(_token, settings.JWT_SECRET, algorithms=[settings.JWT_ALGORITHM])
                if _p.get("readonly"):
                    from starlette.responses import JSONResponse
                    return JSONResponse(
                        status_code=403,
                        content={"detail": "Modo IMPLEMENTACION (escaparate): solo lectura. No se puede modificar."},
                    )
            except Exception:
                pass
    return await call_next(request)

# JSON structured logging + OpenTelemetry tracing (opt-in via .env)
try:
    from app.core.logging_json import setup_json_logging
    setup_json_logging()
except Exception as _e:
    logger.warning("logging_json setup failed: %s", _e)

try:
    from app.core.tracing import setup_tracing
    setup_tracing(app)
except Exception as _e:
    logger.warning("OTEL setup failed: %s", _e)

# Register event handlers instead of lifespan (fixes infinite cycle)
app.add_event_handler("startup", startup_handler)
app.add_event_handler("shutdown", shutdown_handler)

# Timestamp de arranque para cálculo de uptime
import time as _time_mod
_app_start_time = _time_mod.time()

# --- Middleware CORS (acepta red local 192.168.x.x automáticamente) ---
import re as _re
_cors_origins = list(settings.CORS_ORIGINS)
# Añadir dinámicamente IPs de la red local del servidor
try:
    import socket
    _hostname = socket.gethostname()
    _local_ips = socket.getaddrinfo(_hostname, None, socket.AF_INET)
    _all_ports = [3000, 3001, 5173, 8002, 8005, 8006, 8007]
    for _ip_info in _local_ips:
        _ip = _ip_info[4][0]
        if _ip.startswith("192.168.") or _ip.startswith("10.") or _ip.startswith("172."):
            for _port in _all_ports:
                _origin = f"http://{_ip}:{_port}"
                if _origin not in _cors_origins:
                    _cors_origins.append(_origin)
            # nginx HTTPS (443): el navegador envía Origin sin puerto. Permanente,
            # sin hardcodear la IP (a prueba de cambios de DHCP .43->.132->.124).
            _https_ip = f"https://{_ip}"
            if _https_ip not in _cors_origins:
                _cors_origins.append(_https_ip)
    # También por hostname (http con puertos + https de nginx)
    for _port in _all_ports:
        _origin = f"http://{_hostname}:{_port}"
        if _origin not in _cors_origins:
            _cors_origins.append(_origin)
    _https_host = f"https://{_hostname}"
    if _https_host not in _cors_origins:
        _cors_origins.append(_https_host)
    logger.info("CORS origins dinámicos: %s", [o for o in _cors_origins if "192." in o or _hostname in o])
except Exception as e:
    logger.debug("CORS dynamic IPs detection: %s", e)

app.add_middleware(
    CORSMiddleware,
    allow_origins=_cors_origins,
    # Explicit allowlist only — no regex wildcard. Dynamic IPs added above from local network.
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type", "Accept", "X-CSRF-Token"],
)

# --- Rate Limiting ---
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, rate_limit_exceeded_handler)

# --- Path-based Rate Limiting (AI, SQL sandbox, uploads, auth, resource creation) ---
# Nota: /auth/login se gestiona por AuthRateLimitMiddleware (IP+email) — ver abajo
app.add_middleware(PathRateLimitMiddleware)

# --- Auth Rate Limiting (A5): IP+email, 5/min, backoff exponencial ---
# Registrado DESPUES de PathRateLimitMiddleware para ser el middleware MAS EXTERNO
# (Starlette: last add_middleware = outermost = executed first)
app.add_middleware(AuthRateLimitMiddleware)

# --- User-Tier Rate Limiting (GAP 6): admin=unlimited, user=100/min, anon=30/min ---
# Cubre TODOS los POST endpoints (excepto /auth/* ya cubiertos por AuthRateLimitMiddleware).
# Redis si disponible, fallback in-memory. Auditoría en dome_sec.audit_rate_limit.
app.add_middleware(UserTierRateLimitMiddleware)

# --- Middleware de Seguridad HTTP ---
app.add_middleware(SecurityHeadersMiddleware)

# --- Middleware de Cache Headers ---
app.add_middleware(CacheHeadersMiddleware)

# --- DOME SEC-05/06: SESSION_CONTEXT para RLS en SQL Server ---
# Resuelve JWT y establece user_id/company_id/security_level en la sesión SQL.
# Las RLS policies leen estos valores con SESSION_CONTEXT(N'key').
# REGISTRADO PRIMERO: se ejecuta más INTERNAMENTE (después de validación)
app.add_middleware(SessionContextMiddleware)

# --- Middleware CSRF (doble-submit token pattern) ---
# Genera token por sesión, valida en mutaciones (POST/PUT/DELETE).
# Frontend envía token en header X-CSRF-Token; backend lo valida contra cookie.
app.add_middleware(CSRFMiddleware)

# --- Middleware de Sanitización de Inputs (TRIM + control chars) ---
# REGISTRADO ULTIMO: se ejecuta más EXTERNAMENTE (primero, valida entrada antes de RLS)
app.add_middleware(SanitizeMiddleware)

# --- Middleware DEMO MODE: Usuario demo@paver.es ---
# Intercepta operaciones de usuarios demo:
# - DELETE: bloqueado (403)
# - POST/PUT/PATCH: transacción sin persistencia (preview)
# - GET: permitido normalmente
app.add_middleware(DemoModeMiddleware)

# --- Middleware de Auditoría ---
app.add_middleware(AuditMiddleware)

# --- Middleware de Feature Usage Tracking (cierre obsesiones #15 + #21) ---
# Fire-and-forget: registra cada request autenticada en analytics.feature_usage.
# NUNCA bloquea ni rompe respuestas al usuario.
app.add_middleware(FeatureUsageMiddleware)

# --- Middleware de Error Handler (OUTERMOST — último en registrarse = primero en capturar) ---
app.add_middleware(ErrorHandlerMiddleware)

# --- Registrar Routers ---
app.include_router(auth.router, prefix=settings.API_PREFIX, tags=["Autenticación"])
app.include_router(admin.router, prefix=settings.API_PREFIX, tags=["Admin Debug"])
app.include_router(system_status.router, tags=["System Status"])
app.include_router(behavioral.router, prefix=settings.API_PREFIX, tags=["Biometric Behavioral Learning"])
app.include_router(rbac.router, prefix=settings.API_PREFIX, tags=["RBAC"])
app.include_router(accounting.router, prefix=f"{settings.API_PREFIX}", tags=["Contabilidad y Fiscal"])
app.include_router(crud_generic.router, prefix=f"{settings.API_PREFIX}", tags=["CRUD Master Data"])
app.include_router(i18n.router, prefix=f"{settings.API_PREFIX}/i18n", tags=["i18n Overrides"])
app.include_router(sidebar.router, prefix=f"{settings.API_PREFIX}/sidebar", tags=["Sidebar Editor"])
app.include_router(dies.router, prefix=f"{settings.API_PREFIX}/dies", tags=["Troqueles"])
app.include_router(components.router, prefix=f"{settings.API_PREFIX}/components", tags=["Componentes"])
app.include_router(components_import.router, prefix=settings.API_PREFIX, tags=["Spare Parts VISI Import"])
app.include_router(monitoring_visi.router, prefix=f"{settings.API_PREFIX}", tags=["VISI Monitoring"])
app.include_router(component_creation.router, tags=["Component Creation - MDCT v6.4"])
app.include_router(tonnage_gate.router, prefix=f"{settings.API_PREFIX}/engineering", tags=["Tonnage Gate"])
app.include_router(analytics.router, prefix=f"{settings.API_PREFIX}", tags=["Analytics"])
app.include_router(material_recommendations.router, prefix=f"{settings.API_PREFIX}", tags=["Material Recommendations"])
app.include_router(qr_decode.router, prefix=f"{settings.API_PREFIX}", tags=["QR Decode"])
app.include_router(enjambre.router, prefix=f"{settings.API_PREFIX}", tags=["Enjambre Introspection"])
app.include_router(sync_routing.router, tags=["Sync Routing - Cajas Distribuidas"])  # OPUS BLOQUE C: RLS fail-closed
app.include_router(system_health_executive.router, prefix=f"{settings.API_PREFIX}", tags=["System Health Executive"])
app.include_router(metrics_prometheus.router, prefix=f"{settings.API_PREFIX}", tags=["Prometheus Metrics"])
app.include_router(prometheus_alerts.router, prefix=f"{settings.API_PREFIX}", tags=["AlertManager Webhook"])
app.include_router(constitucion.router, prefix=f"{settings.API_PREFIX}", tags=["Constitucion"])
app.include_router(system_health_full.router, prefix=f"{settings.API_PREFIX}", tags=["System Health Full"])
app.include_router(work_orders.router, prefix=f"{settings.API_PREFIX}/work-orders", tags=["Órdenes de Trabajo"])
app.include_router(work_order_operations.router, prefix=f"{settings.API_PREFIX}/work-orders", tags=["Operaciones de OT"])
app.include_router(stock.router, prefix=f"{settings.API_PREFIX}/stock", tags=["Stock"])
app.include_router(masters.router, prefix=f"{settings.API_PREFIX}/masters", tags=["Maestros"])
app.include_router(dashboard.router, prefix=f"{settings.API_PREFIX}/dashboard", tags=["Dashboard"])
app.include_router(dome.router, prefix=settings.API_PREFIX, tags=["Cúpula Cuántica"])
app.include_router(exports.router, prefix=f"{settings.API_PREFIX}/exports", tags=["Exportación"])
app.include_router(users.router, prefix=f"{settings.API_PREFIX}/users", tags=["Usuarios"])
app.include_router(bulk.router, prefix=settings.API_PREFIX, tags=["Operaciones Masivas"])
app.include_router(traceability.router, prefix=f"{settings.API_PREFIX}/traceability", tags=["Trazabilidad"])
app.include_router(iot.router, prefix=f"{settings.API_PREFIX}/iot", tags=["IoT Heartbeat"])
app.include_router(work_cells.router, prefix=f"{settings.API_PREFIX}/work-cells", tags=["Células de Trabajo"])
app.include_router(manufacturing_orders.router, prefix=f"{settings.API_PREFIX}/manufacturing-orders", tags=["Ordenes de Fabricación"])
app.include_router(incidents.router, prefix=f"{settings.API_PREFIX}/incidents", tags=["Incidencias ACR"])
app.include_router(oee.router, prefix=f"{settings.API_PREFIX}/oee", tags=["OEE"])
app.include_router(cnc_programs.router, prefix=f"{settings.API_PREFIX}/cnc-programs", tags=["Programas CNC"])
app.include_router(emergency.router, prefix=f"{settings.API_PREFIX}/emergency", tags=["Emergencia Break-the-Glass"])
app.include_router(inspections.router, prefix=f"{settings.API_PREFIX}/manufacturing-orders", tags=["Inspección Dimensional"])
app.include_router(dimensional_reports.router, prefix=f"{settings.API_PREFIX}/quality", tags=["Informes Dimensionales"])
app.include_router(phases.router, prefix=settings.API_PREFIX, tags=["Fases de Fabricación"])
app.include_router(documents.router, prefix=f"{settings.API_PREFIX}/documents", tags=["Gestión Documental"])
app.include_router(ai.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA Asistente"])
app.include_router(rrhh.router, prefix=f"{settings.API_PREFIX}/rrhh", tags=["RRHH Integral"])
app.include_router(rrhh_empleados.router, prefix=settings.API_PREFIX, tags=["RRHH - Empleados PII"])
app.include_router(rrhh_iluo.router, prefix=f"{settings.API_PREFIX}/rrhh", tags=["RRHH ILUO"])
app.include_router(rrhh_training.router, prefix=f"{settings.API_PREFIX}/rrhh", tags=["RRHH Training"])
app.include_router(rrhh_wellbeing.router, prefix=f"{settings.API_PREFIX}/rrhh", tags=["RRHH Wellbeing"])
app.include_router(rrhh_assignments.router, prefix=f"{settings.API_PREFIX}/rrhh", tags=["RRHH Assignments"])
app.include_router(history.router, prefix=f"{settings.API_PREFIX}/history", tags=["History & Time-Travel"])
app.include_router(machines.router, prefix=f"{settings.API_PREFIX}/machines", tags=["Parque de Maquinaria"])
app.include_router(mtm.router, prefix=settings.API_PREFIX, tags=["MTM Standard Times"])
app.include_router(quality_flags.router, prefix=settings.API_PREFIX, tags=["Quality Flags"])
app.include_router(telemetry.router, prefix=settings.API_PREFIX, tags=["Telemetría IoT"])
app.include_router(products.router, prefix=f"{settings.API_PREFIX}/products", tags=["Productos / Ingeniería"])
app.include_router(images.router, prefix=f"{settings.API_PREFIX}/images", tags=["Gestión de Imágenes"])
app.include_router(knowledge.router, prefix=f"{settings.API_PREFIX}/knowledge", tags=["Know-How"])
app.include_router(meetings.router, prefix=f"{settings.API_PREFIX}/meetings", tags=["Reuniones"])
app.include_router(external_projects.router, prefix=f"{settings.API_PREFIX}/external-projects", tags=["Proyectos Externos"])
app.include_router(visi_integration.router, prefix=f"{settings.API_PREFIX}/visi", tags=["VISI Integración"])
# P0.1: loader ahora NO define prefix internamente → montado con API_PREFIX/visi da /api/v1/visi/load-wkf-json
app.include_router(visi_component_loader.router, prefix=f"{settings.API_PREFIX}/visi", tags=["VISI Component Loader"])
# Engineering Components Router (VISI direct parser)
app.include_router(engineering_components.router, prefix=f"{settings.API_PREFIX}", tags=["Engineering Components - VISI Import"])
app.include_router(visi_import_v479.router, prefix=f"{settings.API_PREFIX}/visi", tags=["VISI Import V479+V510"])
app.include_router(product_versions.router, prefix=settings.API_PREFIX, tags=["Revisiones Pieza/Troquel"])
app.include_router(raw_materials.router, prefix=f"{settings.API_PREFIX}/raw-materials", tags=["Materia Prima"])
# DEPRECATED: commercial_legacy.py — endpoints migrados a commercial_v2.py bajo /v1/*
# Mantener registrado para backwards compatibility del frontend (rutas /api/commercial/*)
app.include_router(commercial.router, prefix=f"{settings.API_PREFIX}/commercial", tags=["Comercial (legacy)"])
app.include_router(commercial_v2.router, prefix=f"{settings.API_PREFIX}/commercial/v2", tags=["Comercial v2"])
app.include_router(quality_module.router, prefix=f"{settings.API_PREFIX}/quality", tags=["Módulo Calidad"])
app.include_router(production_module.router, prefix=f"{settings.API_PREFIX}/production", tags=["Módulo Producción"])
app.include_router(docvault.router, prefix=f"{settings.API_PREFIX}/docvault", tags=["DocVault"])
app.include_router(costing_module.router, prefix=settings.API_PREFIX, tags=["Motor Hermes Costing"])
app.include_router(logistics_module.router, prefix=f"{settings.API_PREFIX}/logistics", tags=["Logística"])
app.include_router(financial_module.router, prefix=f"{settings.API_PREFIX}/financial", tags=["Financiero"])
app.include_router(financial_controller.router, prefix=f"{settings.API_PREFIX}/controller", tags=["Controller Financiero"])
app.include_router(strip_designs.router, prefix=f"{settings.API_PREFIX}/strip-designs", tags=["Diseno de Banda"])
app.include_router(gct.router, prefix=f"{settings.API_PREFIX}/gct", tags=["GCT Precio Hora"])
app.include_router(compliance.router, prefix=f"{settings.API_PREFIX}/compliance", tags=["Compliance RGPD"])
app.include_router(sustainability.router, prefix=f"{settings.API_PREFIX}/sustainability", tags=["Sostenibilidad CO2"])
app.include_router(procurement.router, prefix=f"{settings.API_PREFIX}/procurement", tags=["Compras"])
app.include_router(security.router, prefix=f"{settings.API_PREFIX}/security", tags=["Seguridad AEGIS"])
app.include_router(engineering.router, prefix=f"{settings.API_PREFIX}/engineering", tags=["Ingeniería & Operaciones"])
app.include_router(engineering_m2110_instantiation.router, prefix=f"{settings.API_PREFIX}/engineering/dies", tags=["M2110 Die Instantiation"])
app.include_router(quality_advanced.router, prefix=settings.API_PREFIX, tags=["Quality SPC/FMEA/8D"])
app.include_router(supply_chain.router, prefix=settings.API_PREFIX, tags=["Supply Chain"])
app.include_router(sustainability_esg.router, prefix=settings.API_PREFIX, tags=["Sustainability ESG"])
app.include_router(digital_thread.router, prefix=settings.API_PREFIX, tags=["Digital Thread & System"])
app.include_router(lifecycle.router, prefix=f"{settings.API_PREFIX}/lifecycle", tags=["Ciclo de Vida Completo"])
app.include_router(ai_db_admin.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA Admin BD 32B"])
app.include_router(ai_analysis.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA Análisis Archivos"])
app.include_router(ai_chat.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA Chat Conversacional"])
app.include_router(ai_sql_sandbox.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA SQL Sandbox"])
app.include_router(ai_vision.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA Vision Inspeccion"])
app.include_router(ai_m365.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA Microsoft 365"])
app.include_router(ai_copilot.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA Copilot Gateway"])
# Sonnet-AA2 2026-06-03: endpoints LLM local (Ollama 11435).
# IMPORTANTE: el prefix NO lleva /ai - son rutas top-level por requisito Director.
app.include_router(security_ai.router, prefix=f"{settings.API_PREFIX}/security-ai", tags=["IA Security (Director L7+)"])
app.include_router(ingenieria_chat.router, prefix=f"{settings.API_PREFIX}/ingenieria-chat", tags=["IA Ingenieria RAG"])
app.include_router(ai_health.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA System Health"])
app.include_router(ai_dashboard.router, prefix=f"{settings.API_PREFIX}/ai", tags=["IA Dashboard Estado"])
app.include_router(rdi.router, prefix=f"{settings.API_PREFIX}/rdi", tags=["I+D+i Investigación"])
app.include_router(him.router, prefix=f"{settings.API_PREFIX}/him", tags=["HIM Intervenciones Matricería"])
app.include_router(audit.router, prefix=f"{settings.API_PREFIX}/audit", tags=["Auditoría General"])
app.include_router(audit_portal.router, prefix=f"{settings.API_PREFIX}/audit-portal", tags=["Portal de Auditorias"])
app.include_router(preaudit.router, prefix=f"{settings.API_PREFIX}/preaudit", tags=["Pre-Auditoria"])
app.include_router(suggestions.router, prefix=f"{settings.API_PREFIX}/suggestions", tags=["Buzon de Sugerencias"])
app.include_router(notifications.router, prefix=settings.API_PREFIX, tags=["Notificaciones In-App"])
app.include_router(sage.router, prefix=f"{settings.API_PREFIX}/sage", tags=["Sage ERP Integration"])
app.include_router(geometry.router, prefix=f"{settings.API_PREFIX}/geometry", tags=["Geometry Analysis"])
app.include_router(master_data.router, prefix=f"{settings.API_PREFIX}/master-data", tags=["Datos Maestros"])
app.include_router(kanban.router, prefix=f"{settings.API_PREFIX}/kanban", tags=["Kanban Board"])
app.include_router(maintenance_kanban.router, prefix=f"{settings.API_PREFIX}/maintenance-kanban", tags=["Kanban Mantenimiento"])
app.include_router(machining_templates.router, prefix=f"{settings.API_PREFIX}/machining", tags=["Plantillas Mecanizado"])
app.include_router(approvals.router, prefix=f"{settings.API_PREFIX}/approvals", tags=["Approval Engine"])
app.include_router(document_chain.router, prefix=f"{settings.API_PREFIX}", tags=["Document Cascade Chain"])
app.include_router(production_kiosk.router, prefix=f"{settings.API_PREFIX}/production-kiosk", tags=["Kiosk Production Controls"])
app.include_router(quality_reactive.router, prefix=settings.API_PREFIX, tags=["Quality Reactive SPC/NC/8D/AQL"])
app.include_router(engineering_workflow.router, prefix=f"{settings.API_PREFIX}/engineering-workflow", tags=["Engineering Workflows"])
app.include_router(ppap.router, prefix=settings.API_PREFIX, tags=["PPAP Generator"])
app.include_router(subcontracting.router, prefix=settings.API_PREFIX, tags=["Subcontracting Module"])
app.include_router(operator_machines.router, prefix=f"{settings.API_PREFIX}/operator-machines", tags=["Multi-Machine Operator Control"])
app.include_router(reports.router, prefix=f"{settings.API_PREFIX}/reports", tags=["Report Generator"])
app.include_router(suppliers.router, prefix=f"{settings.API_PREFIX}/suppliers", tags=["Gestión Proveedores"])
app.include_router(spare_parts.router, prefix=f"{settings.API_PREFIX}/spare-parts", tags=["Spare Parts Management"])
app.include_router(recambios.router, prefix=f"{settings.API_PREFIX}/recambios", tags=["Recambios Troqueles (maintenance_recambios)"])
app.include_router(department_relations.router, prefix=settings.API_PREFIX, tags=["Department Relations & CHR"])
app.include_router(tutorials.router, prefix=settings.API_PREFIX, tags=["Tutorials & Dashboard Personalization"])
app.include_router(data_quality.router, prefix=settings.API_PREFIX, tags=["Data Quality Dashboard"])
app.include_router(design_projects.router, prefix=f"{settings.API_PREFIX}/design-projects", tags=["Design Project Management"])
app.include_router(finished_goods.router, prefix=f"{settings.API_PREFIX}/finished-goods", tags=["Finished Goods Warehouse"])
app.include_router(payment_tracking.router, prefix=f"{settings.API_PREFIX}/payments", tags=["Payment Tracking"])
app.include_router(epi_management.router, prefix=f"{settings.API_PREFIX}/epis", tags=["EPI Safety Equipment"])
app.include_router(it_tickets.router, prefix=f"{settings.API_PREFIX}/it/tickets", tags=["IT Ticketing"])
app.include_router(incoming_quality.router, prefix=f"{settings.API_PREFIX}/quality/incoming", tags=["Incoming Quality Control"])
app.include_router(supplier_contracts.router, prefix=f"{settings.API_PREFIX}/procurement/contracts", tags=["Supplier Contracts"])
app.include_router(shipping.router, prefix=f"{settings.API_PREFIX}/logistics/shipping", tags=["Shipping Expeditions"])
app.include_router(inter_company.router, prefix=settings.API_PREFIX, tags=["Inter-Company & Internal Invoicing"])
app.include_router(cannibalism.router, prefix=f"{settings.API_PREFIX}/spare-parts/cannibalism", tags=["Component Cannibalism"])
app.include_router(normalized_components.router, prefix=f"{settings.API_PREFIX}/normalized-components", tags=["Normalized Components"])
app.include_router(concilio_v27.router, prefix=f"{settings.API_PREFIX}", tags=["Concilio V27 Compliance"])
app.include_router(automation.router, prefix=f"{settings.API_PREFIX}/automation", tags=["Automation 5S Engine"])
app.include_router(calculation_engines.router, prefix=f"{settings.API_PREFIX}", tags=["10 Motores de Cálculo"])
app.include_router(staff_management.router, prefix=f"{settings.API_PREFIX}", tags=["Staff Management"])
app.include_router(convenio.router, prefix=settings.API_PREFIX, tags=["Convenio Colectivo Siderometalúrgico"])
app.include_router(simulations.router, prefix=f"{settings.API_PREFIX}/simulations", tags=["Simulaciones What-If"])
app.include_router(claude_sync.router, prefix=f"{settings.API_PREFIX}/ai", tags=["Claude Session Sync"])
app.include_router(health.router, prefix=settings.API_PREFIX, tags=["System Health & Display"])
app.include_router(admin_database.router, prefix=settings.API_PREFIX, tags=["Admin Database Management"])
app.include_router(cascade.router, prefix=settings.API_PREFIX, tags=["Document Cascade 5.5 Levels"])
app.include_router(backup.router, prefix=settings.API_PREFIX, tags=["Backup & Restore"])
app.include_router(maintenance_bd.router, prefix=f"{settings.API_PREFIX}/maintenance-bd", tags=["BD Maintenance Dashboard"])
app.include_router(maintenance_reports.router, prefix=f"{settings.API_PREFIX}", tags=["Reportes de Mantenimiento"])
app.include_router(maintenance.router, prefix=f"{settings.API_PREFIX}", tags=["Programa Mantenimiento (V712 T73)"])
app.include_router(stt.router, prefix=f"{settings.API_PREFIX}", tags=["Speech-to-Text (V710)"])
app.include_router(db_explorer.router, prefix=f"{settings.API_PREFIX}/db", tags=["Explorador de Datos (read-only)"])
app.include_router(cam_integration.router, prefix=f"{settings.API_PREFIX}/cam", tags=["CAM Integration PEW/WorkNC"])
app.include_router(isa95_vda.router, prefix=settings.API_PREFIX, tags=["ISA-95 & VDA 6.3 & ISO 55001 & MFA"])
app.include_router(gmao.router, prefix=settings.API_PREFIX, tags=["GMAO / CMMS"])
app.include_router(wire_edm.router, prefix=f"{settings.API_PREFIX}/wire-edm", tags=["Wire EDM"])
# 2026-06-24: TODAS las gaps unificadas a settings.API_PREFIX (/api/v1) + authz server-side por router
# (require_security_level). Convencion unica alcanzable por el instance 'api' del frontend (baseURL /api/v1).
app.include_router(gap9_batches.router, prefix=settings.API_PREFIX, dependencies=[Depends(require_security_level(2))], tags=["GAP 9 - Material Batch Management"])  # /api/v1/gap9
app.include_router(gap6_clustering.router, prefix=settings.API_PREFIX, dependencies=[Depends(require_security_level(2))], tags=["GAP 6 - Geometric Clustering"])  # /api/v1/gap6
app.include_router(gap7_compliance.router, prefix=settings.API_PREFIX, dependencies=[Depends(require_security_level(3))], tags=["GAP 7 - Compliance/GDPR/Audit"])  # /api/v1/gap7
app.include_router(gap1_reporting.router, prefix=settings.API_PREFIX, dependencies=[Depends(require_security_level(2))], tags=["GAP 1 - Reporting/BI"])  # /api/v1/gap1
app.include_router(gap8_rbac.router, prefix=settings.API_PREFIX, dependencies=[Depends(require_security_level(4))], tags=["GAP 8 - User Management/RBAC"])  # /api/v1/gap8 (writes exigen L5 por endpoint)
app.include_router(triple_check.router, prefix=f"{settings.API_PREFIX}/triple-check", tags=["Triple Check V245/V251"])
app.include_router(andon_iot.router, prefix=f"{settings.API_PREFIX}/andon", tags=["Andon IoT V246/V241"])
app.include_router(visual_management.router, prefix=f"{settings.API_PREFIX}/visual", tags=["Visual Management LED V254"])
app.include_router(plc_endpoints.router, prefix=f"{settings.API_PREFIX}/plc", tags=["PLC & Edge AI V252"])
app.include_router(nexus_queues.router, prefix=f"{settings.API_PREFIX}/nexus", tags=["Nexus Fractal Queues Sprint3"])
app.include_router(notary_timestamps.router, prefix=f"{settings.API_PREFIX}/notary", tags=["Notary RFC3161 Sprint3"])
app.include_router(dashboards_v243.router, prefix=f"{settings.API_PREFIX}/dashboard", tags=["Dashboards V243 Fractal Sprint3"])
app.include_router(kpi_summary.router, prefix=f"{settings.API_PREFIX}/dashboards", tags=["KPI Summary P1.1"])

# ── Sprint 4: WebAuthn REAL + GDPR + V247 ──────────────────────────────────
app.include_router(webauthn_real.router, prefix=settings.API_PREFIX, tags=["WebAuthn FIDO2 Real Sprint4"])
app.include_router(gdpr.router, prefix=settings.API_PREFIX, tags=["GDPR Workflow Sprint4"])
app.include_router(user_consent.router, prefix=settings.API_PREFIX, tags=["GDPR User Consent P1.2-G6"])
app.include_router(tipificacion_tiempo.router, prefix=settings.API_PREFIX, tags=["Tipificación Tiempo V247 Sprint4"])
app.include_router(ai_hitl.router, prefix=settings.API_PREFIX, tags=["IA HITL V247 Sprint4"])

# ── Workers health (Prometheus + JSON) ──────────────────────────────────────
app.include_router(workers_health.router, prefix="/healthz", tags=["Workers Health"])

# ── Companies/Departments MDM ───────────────────────────────────────────────
app.include_router(companies_router.router, prefix=settings.API_PREFIX, tags=["Companies / Departments MDM"])

# ── PaverOS Fase 1 Recambios (ADR-004, V001-V008 PROD 2026-05-17) ────────────
# 11 sub-routers: categories, manufacturers, master_data_paveros,
# component_instances_paveros, control_fixtures, minimum_stock_levels,
# inter_company_loans, consumable_batches, tools_inventory,
# zero_typing, admin_jobs.
app.include_router(paveros_router, prefix=f"{settings.API_PREFIX}/paveros", tags=["PaverOS Fase 1 Recambios"])

# ── ADR-015 UI Matrix: sidebar extendido, validaciones, device profiles, AI widgets, badge-login
app.include_router(ui_matrix.router, prefix=settings.API_PREFIX, tags=["UI Matrix ADR-015"])
app.include_router(ui_layouts.router, prefix=f"{settings.API_PREFIX}/ui", tags=["UI Panel Layouts V513"])
app.include_router(ai_voice.router, prefix=f"{settings.API_PREFIX}/ai", tags=["AI Voice V501 BD habla"])
app.include_router(ai_zero_typing.router, prefix=f"{settings.API_PREFIX}/ai", tags=["AI Zero-Typing Violations Concilio acción 4"])
app.include_router(master.router, prefix=settings.API_PREFIX, tags=["Master Data — CSR + Interchangeability"])


# ── V681-V684 IATF Recambios endpoints (2026-06-03 cierre 5 gaps → 18/18 OK)
app.include_router(
    spare_part_traceability.router,
    prefix=f"{settings.API_PREFIX}/spare-parts",
    tags=["V681 Spare Part Lot Traceability (IATF R3)"],
)
app.include_router(
    spare_part_approvals.router,
    prefix=f"{settings.API_PREFIX}/spare-parts",
    tags=["V682 Spare Part Approvals 3-firmas (IATF R9)"],
)
app.include_router(
    ppap_retention.router,
    prefix=f"{settings.API_PREFIX}/ppap",
    tags=["V683 PPAP Retention 5y Override (IATF R13)"],
)
app.include_router(
    run_at_rate_cards.router,
    prefix=f"{settings.API_PREFIX}/run-at-rate-cards",
    tags=["V684 Run-at-Rate Cards (IATF R14)"],
)
# V756/V757 Ola 2 — routers con rutas completas (/sgc, /compliance, /security) => prefijo base
app.include_router(sgc_records.router, prefix=settings.API_PREFIX, tags=["V756 SGC (ISO 9001 / IATF)"])
app.include_router(legal_records.router, prefix=settings.API_PREFIX, tags=["V757 Legales (RGPD / ISO 27001 / TISAX)"])
app.include_router(governance_records.router, prefix=settings.API_PREFIX, tags=["V758 Gobierno multi-sistema (Ola 3A)"])

# V710 STT Zero-Typing — 2026-06-03 Sonnet-VV (router has prefix='/stt' built-in)
app.include_router(
    stt.router,
    prefix=settings.API_PREFIX,
    tags=["V710 STT Speech-to-Text (Zero-Typing)"],
)


@app.get(f"{settings.API_PREFIX}/controller/test-alive", tags=["Controller Financiero"])
async def controller_test():
    """Test del controller financiero."""
    return {"status": "controller_alive"}


@app.get("/", tags=["Root"])
async def root():
    """Endpoint raíz con información de la API."""
    return {
        "application": settings.APP_TITLE,
        "version": settings.APP_VERSION,
        "status": "running",
        "docs": "/docs",
    }


# NOTE: GET /api/v1/audit/trail is served by audit.router (app/api/routes/audit.py),
# mounted with prefix /api/v1/audit and protected by require_security_level(1).
# The previous inline fallback here used a non-existent 'is_active' column and is
# superseded by that router; kept removed to avoid a duplicate/shadowed route.


@app.get("/health", tags=["Health"])
async def health_check():
    """Verificación de estado de la API — BD, tablas críticas, workers, uptime."""
    import time as _time
    db_ok = False
    error_msg = None
    workers_count = 0

    # Comprobar conectividad BD
    try:
        result = db.execute_query("SELECT 1 AS ok")
        db_ok = bool(result)
    except Exception:
        logger.exception("health: DB SELECT 1 failed")
        error_msg = "db unreachable"

    # Comprobar tablas críticas
    if db_ok:
        try:
            check = db.execute_query("""
                SELECT COUNT(*) AS cnt FROM (
                    SELECT s.name AS sn, t.name AS tn FROM sys.tables t
                    JOIN sys.schemas s ON t.schema_id = s.schema_id
                    WHERE CONCAT(s.name, '.', t.name) IN ('master.machines', 'maintenance.quality_flags')
                    UNION
                    SELECT s.name, sy.name FROM sys.synonyms sy
                    JOIN sys.schemas s ON sy.schema_id = s.schema_id
                    WHERE CONCAT(s.name, '.', sy.name) IN ('master.machines', 'maintenance.quality_flags')
                ) x
            """)
            tables_ok = check and check[0].get("cnt", 0) == 2
            if not tables_ok:
                error_msg = "Tablas críticas no encontradas (master.machines, maintenance.quality_flags)"
                db_ok = False
        except Exception:
            logger.exception("health: critical tables check failed")
            error_msg = "critical tables check failed"
            db_ok = False

    # Contar workers activos — lista completa de 28 nombres (deben coincidir exactamente con name= en startup_handler)
    try:
        import asyncio
        known_workers = {
            "nexus_event_worker", "telemetry_aggregator", "visi_watcher",
            "geometry_watcher", "reminder_worker", "health_monitor",
            "pool_watchdog", "ai_warmup", "embedding_worker",
            "predictions_worker", "concilio_worker", "audit_anomaly_worker",
            "speech_worker", "stt_worker", "maintenance_scheduler", "visi_trigger_worker", "claude_session_capture",
            "epi_expiry_notifier", "calibration_scheduler", "bcp_health_monitor",
            "hash_chain_watchdog", "federated_learning",
            "ioc_propagator", "pcf_carbon_batch", "cosign_rotation",
            "drill_scheduler", "mesh_peer_discovery", "telemetry_inverse",
            "hub_telemetry_aggregator", "iatf_compliance_audit",
        }
        for task in asyncio.all_tasks():
            if task.get_name() in known_workers and not task.done():
                workers_count += 1
    except Exception:
        logger.debug("Worker count check failed", exc_info=True)

    # Calcular uptime
    uptime = _time.time() - _app_start_time

    # Determinar modo de workers (active vs standby)
    workers_mode = "active" if workers_count > 0 else "standby"

    if db_ok:
        return {
            "status": "healthy",
            "db": True,
            "workers_active": workers_count,
            "workers_mode": workers_mode,
            "uptime_seconds": round(uptime, 1),
        }
    else:
        from starlette.responses import JSONResponse
        return JSONResponse(
            status_code=503,
            content={
                "status": "unhealthy",
                "db": False,
                "error": error_msg or "No se pudo conectar a la base de datos",
                "workers_active": workers_count,
                "workers_mode": workers_mode,
                "uptime_seconds": round(uptime, 1),
            },
        )


@app.get("/health/pool", tags=["Health"])
async def pool_metrics():
    """Métricas del pool de conexiones a SQL Server."""
    return {
        "status": "ok",
        "pool": db.get_pool_metrics(),
    }


@app.get("/health/rls-cache", tags=["Health"])
async def rls_cache_metrics():
    """GAP 2 — Métricas del cache de permisos RLS (hit rate, backend, TTL)."""
    from app.core import rls_cache

    return {
        "status": "ok",
        "rls_cache": rls_cache.stats(),
    }


@app.get("/health/deep", tags=["Health"])
async def deep_health_check():
    """Health check profundo — verifica BD, Service Broker, Query Store, filegroups, GDPR, AI.

    Ejecuta nexus.sp_deep_health_check (Migración 37). El SP retorna dos result sets:
    1) overall_status   2) checks (check_name/category/status/details).
    db.execute_query sólo lee el primero, así que aquí usamos cursor directo
    para iterar nextset() y recoger los dos.
    """
    try:
        overall = "unknown"
        checks: List[Dict[str, Any]] = []
        with db.connection() as conn:
            conn.timeout = db._query_timeout
            cur = conn.cursor()
            try:
                cur.execute("SET NOCOUNT ON; EXEC nexus.sp_deep_health_check")
                while cur.description is None:
                    if not cur.nextset():
                        return {"status": "unknown", "checks": []}
                cols = [d[0] for d in cur.description]
                first = [dict(zip(cols, r)) for r in cur.fetchall()]
                if first and "overall_status" in first[0]:
                    overall = first[0]["overall_status"]
                    if cur.nextset() and cur.description is not None:
                        cols = [d[0] for d in cur.description]
                        checks = [dict(zip(cols, r)) for r in cur.fetchall()]
                else:
                    checks = first
            finally:
                cur.close()
        return {"status": overall, "checks": checks}
    except Exception:
        logger.exception("Deep health check failed")
        return {"status": "error", "error": "internal"}


@app.get("/health/it-monitor", tags=["Health", "IT"])
async def it_monitor_status():
    """Estado del Health Monitor IT — auto-diagnóstico y auto-reparación.

    Devuelve: checks totales, issues encontrados, auto-fixes aplicados,
    últimos problemas detectados, y estado del monitor.
    """
    state = get_health_monitor_state()
    # Obtener últimas entradas del log de BD
    try:
        recent = db.execute_query("""
            SELECT TOP 20 check_name, status, detail, auto_fix,
                   FORMAT(checked_at, 'yyyy-MM-dd HH:mm:ss') AS checked_at
            FROM compliance.it_health_log
            ORDER BY checked_at DESC
        """)
    except Exception as e:
        recent = []

    return {
        "monitor": state,
        "recent_log": recent,
    }


@app.get("/health/it-monitor/summary", tags=["Health", "IT"])
async def it_monitor_summary():
    """Resumen 24h del Health Monitor para dashboard IT."""
    try:
        summary = db.execute_query("""
            SELECT check_name, status, occurrences_24h, last_seen, last_detail, last_auto_fix
            FROM compliance.v_it_health_summary
            ORDER BY CASE status WHEN 'critical' THEN 0 WHEN 'warning' THEN 1 ELSE 2 END,
                     occurrences_24h DESC
        """)
    except Exception as e:
        summary = []

    return {"summary_24h": summary}


@app.get("/health/metrics", tags=["Health", "K8s"])
async def health_metrics_endpoint(prometheus_key: str = Header(None)):
    """Prometheus metrics endpoint — memory, CPU, database, connection pool."""
    # Validate Prometheus API key FIRST (before get_db)
    if prometheus_key != settings.PROMETHEUS_API_KEY:
        logger.warning("Unauthorized Prometheus metrics access attempt (invalid key)")
        raise HTTPException(status_code=403, detail="Invalid Prometheus API key")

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
            pool_size = db.pool.size() if hasattr(db.pool, 'size') else 0
            pool_checkedout = db.pool.checkedout() if hasattr(db.pool, 'checkedout') else 0
            metrics["db_pool_size"] = pool_size
            metrics["db_pool_checked_out"] = pool_checkedout
            metrics["db_pool_available"] = pool_size - pool_checkedout
        except Exception as e:
            logger.warning("DB metrics failed: %s", e)
            metrics["db_metrics_error"] = str(e)[:100]

        return metrics
    except HTTPException:
        raise
    except Exception as e:
        logger.error("Metrics endpoint error: %s", e)
        raise HTTPException(status_code=500, detail="Internal server error")


# ─── GAP 4: Alert Manager endpoints ───────────────────────────────────────

@app.get("/health/alerts/status", tags=["Health", "AlertManager"])
async def alert_manager_status(
    current_user: dict = Depends(require_security_level(3)),
):
    """Estado actual de todas las reglas del AlertManager (GAP 4)."""
    try:
        from app.services.alert_manager import get_alert_manager
        am = get_alert_manager()
        return {
            "alert_manager": "active",
            "rules": am.get_status(),
            "checked_at": datetime.utcnow().isoformat(),
        }
    except Exception as e:
        logger.error("AlertManager status error: %s", e)
        raise HTTPException(status_code=500, detail="AlertManager no disponible")


@app.post("/health/alerts/test/{rule_name}", tags=["Health", "AlertManager"])
async def alert_manager_test_fire(
    rule_name: str,
    current_user: dict = Depends(require_security_level(4)),
):
    """
    Dispara una alerta de test para verificar pipeline completo
    (BD → email → log). Solo accesible para nivel Director (4+).
    GAP 4 verificación: email enviado a alertas-paveros@.
    """
    try:
        from app.services.alert_manager import get_alert_manager
        am = get_alert_manager()
        result = await am.test_fire(rule_name, pool=db.pool if hasattr(db, 'pool') else None)
        return result
    except Exception as e:
        logger.error("AlertManager test_fire error: %s", e)
        raise HTTPException(status_code=500, detail=str(e)[:200])


@app.get("/health/alerts/log", tags=["Health", "AlertManager"])
async def alert_log_recent(
    limit: int = 20,
    current_user: dict = Depends(require_security_level(3)),
):
    """Últimas N alertas registradas en maintenance.alert_log (GAP 4)."""
    try:
        rows = db.execute_query(
            """
            SELECT TOP (?) rule_name, severity, metric_name,
                   metric_value, threshold_value, alert_message,
                   email_sent, email_recipients, fired_at, is_active
            FROM maintenance.alert_log
            ORDER BY fired_at DESC
            """,
            min(max(1, limit), 100),
        )
        return {
            "alert_log": [
                {
                    "rule_name": r[0],
                    "severity": r[1],
                    "metric_name": r[2],
                    "metric_value": r[3],
                    "threshold_value": r[4],
                    "alert_message": r[5],
                    "email_sent": bool(r[6]),
                    "email_recipients": r[7],
                    "fired_at": r[8].isoformat() if r[8] else None,
                    "is_active": bool(r[9]),
                }
                for r in rows
            ],
            "count": len(rows),
        }
    except Exception as e:
        logger.error("Alert log query error: %s", e)
        raise HTTPException(status_code=500, detail="Error consultando alert_log")
