-- ============================================================================
-- ARCHIVO: produccion.sql
-- DOMINIO: Produccion — Sesiones Operario-Maquina, OEE, Telemetria, IoT
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS: production, telemetry
-- OBJETOS NUEVOS V227-V233 EN ESTE DOMINIO:
--   V227: production.operator_machine_sessions + machine_rate_history_id
--         production.trg_oms_snapshot_rate (AFTER INSERT)
--   V228: production.production_orders + material_lot_id
--         production.trg_prod_orders_material_gate (AFTER INSERT, UPDATE)
--   V229: engineering.work_instructions/versions (ver ing_mecanizados.sql)
--         production.operator_machine_sessions + work_instruction_version_id, setup_notes
--   V230: production.operator_machine_sessions + operator_checkin_at/checkout_at,
--         machine_start_at/end_at, plc_signal_source, signal_authoritative,
--         setup_seconds, delta_seconds, production.trg_oms_sync_legacy_timestamps
--   V231: production.session_heartbeats (NUEVA TABLA)
--         production.trg_heartbeat_update_session
--         production.sp_session_heartbeat, sp_detect_and_close_zombie_sessions,
--         production.sp_purge_old_heartbeats
--   V232: production.trg_oms_iluo_check, trg_oms_iluo_check_update (NUEVOS)
--   V233: production.checkout_reason_codes (NUEVA TABLA)
--         production.operator_machine_sessions + checkout_reason_id
--         production.predictive_signals_queue (NUEVA TABLA)
--         production.trg_oms_checkout_reason_enforcement
--         production.trg_oms_block_machine_acr_pending
--         production.sp_purge_processed_predictive_signals
--         production.v_checkout_reasons_by_category/machine/top_anomalies (3 NUEVAS VISTAS)
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO DE TABLAS — schema: production (26 tablas)
-- ============================================================================

-- production.auto_header_config
--   Config automática de cabeceras en panel kiosk
--   Auditoría: tr_auto_header_config_audit, trg_audit_production_auto_header_config

-- production.checkout_reason_codes  [NUEVA V233]
--   Catálogo estructurado de motivos de cierre de sesión operario
--   Columnas: id, code(UNIQUE), label, category, is_anomaly, requires_root_cause,
--             triggers_predictive_analysis, is_active, sort_order, created_at
--   Categorías: normal, planned, machine, tooling, material, quality, safety, it, other
--   Códigos seed: END_OF_SHIFT, PLANNED_MAINTENANCE, MACHINE_BREAKDOWN, TOOLING_ISSUE,
--                 MATERIAL_ISSUE, QUALITY_STOP, SAFETY_STOP, IT_ISSUE, OPERATOR_REQUEST,
--                 TOOL_WEAR_LIMIT, TOOLING_CHANGE, UNATTENDED_COMPLETED,
--                 BIOMETRIC_AUTH_FAILED, CNC_PROGRAM_INVALID, ZOMBIE_TIMEOUT
--   Triggers: trg_oms_checkout_reason_enforcement, trg_oms_block_machine_acr_pending

-- production.demand_forecasts
--   Previsiones de demanda por producto y período
--   Auditoría: tr_demand_forecasts_audit, trg_audit_production_demand_forecasts

-- production.downtime_events
--   Eventos de parada de máquina (manual/automático)
--   Auditoría: tr_downtime_events_audit, trg_audit_production_downtime_events

-- production.incident_quick_report
--   Incidencias rápidas de planta (Three-button report)
--   Auditoría: tr_incident_quick_report_audit, trg_audit_production_incident_quick_report
--   Trigger: TR_incident_auto_escalate

-- production.material_allocation
--   Asignación de materiales a OFs
--   (no trigger auditoría separado — cubierto por production_orders)

-- production.material_scan_validations
--   Validaciones de escaneo de material (código de barras / QR)
--   Auditoría: tr_material_scan_validations_audit, trg_audit_production_material_scan_validations

-- production.micro_stops
--   Micro-paradas (<5 min) de producción para análisis OEE
--   Auditoría: tr_micro_stops_audit, trg_audit_production_micro_stops

-- production.operator_capacity_rules
--   Reglas de capacidad por operario y máquina
--   Auditoría: tr_operator_capacity_rules_audit, trg_audit_production_operator_capacity_rules

-- production.operator_instructions
--   Instrucciones específicas de proceso por operario
--   Auditoría: tr_operator_instructions_audit, trg_audit_production_operator_instructions

-- production.operator_machine_sessions  [AMPLIADA V227+V228+V229+V230+V231+V232+V233]
--   Tabla central de producción: sesión operario ↔ máquina
--   Columnas originales: id, operator_id, machine_id, started_at, ended_at,
--     production_order_id, parts_produced, company_id, ...
--   Columnas añadidas V227: machine_rate_history_id (FK snapshot tarifa)
--   Columnas añadidas V229: work_instruction_version_id, setup_notes_v229
--   Columnas añadidas V230: operator_checkin_at, operator_checkout_at,
--     machine_start_at, machine_end_at, plc_signal_source (NVARCHAR(200)),
--     signal_authoritative (BIT DEFAULT 0), setup_seconds, delta_seconds
--   Columnas añadidas V231: last_heartbeat_at, zombie_closed_by_system (BIT)
--   Columnas añadidas V233: checkout_reason_id (FK checkout_reason_codes)
--   Triggers: tr_operator_machine_sessions_audit,
--             trg_audit_production_operator_machine_sessions,
--             trg_oms_no_overlap (bloquea solapamiento sesiones mismo operario/maquina),
--             trg_oms_snapshot_rate [V227: snapshot tarifa al checkin],
--             trg_oms_iluo_check [V232: bloqueo ILUO en INSERT],
--             trg_oms_iluo_check_update [V232: bloqueo ILUO en UPDATE],
--             trg_oms_checkout_reason_enforcement [V233: obliga motivo en checkout],
--             trg_oms_block_machine_acr_pending [V233: bloquea inicio si ACR pendiente],
--             trg_oms_machine_start_delay_alert [alerta si maquina no arranca en T min],
--             trg_oms_sync_legacy_timestamps [V230: sincroniza started_at/ended_at]

-- production.operator_movement_log
--   Log de movimientos de operario entre máquinas
--   Auditoría: tr_operator_movement_log_audit, trg_audit_production_operator_movement_log

-- production.predictive_signals_queue  [NUEVA V233]
--   Cola de señales predictivas generadas por triggers de checkout anómalo
--   Columnas: id, session_id, machine_id, signal_type, detected_at, severity,
--             payload_json, processed, processed_at, company_id
--   Trigger source: trg_oms_checkout_reason_enforcement (genera señales al checkout)

-- production.production_orders  [AMPLIADA V228]
--   Órdenes de producción (estampación)
--   Columnas clave: id, order_number, product_id, machine_id, quantity,
--                   production_status, planned_start, actual_start, actual_end,
--                   material_lot_id [V228: FK materials.material_lots], company_id
--   Triggers: tr_production_orders_audit, trg_audit_production_production_orders,
--             TR_production_order_gates (gates de calidad),
--             trg_prod_orders_material_gate [V228: gate material aprobado antes mecanizado],
--             TR_readiness_check_notify (notificación readiness)

-- production.production_runs
--   Series de producción dentro de una OF
--   Auditoría: tr_production_runs_audit, trg_audit_production_production_runs

-- production.session_heartbeats  [NUEVA V231]
--   Latidos IoT de sesiones de operario para detección de zombies
--   Columnas: id, session_id, heartbeat_at, source, payload_json, company_id
--   Trigger: trg_heartbeat_update_session (actualiza last_heartbeat_at en OMS)
--   Purga: sp_purge_old_heartbeats (retención 90 días)

-- production.session_time_segments
--   Segmentos de tiempo dentro de una sesión (producción, setup, pausa, etc.)
--   (auditado vía sessions)

-- production.shift_handover_notes
--   Notas de entrega de turno
--   Auditoría: tr_shift_handover_notes_audit, trg_audit_production_shift_handover_notes

-- production.shifts
--   Turnos de trabajo (mañana, tarde, noche)
--   Auditoría: tr_shifts_audit, trg_audit_production_shifts

-- production.smed_changeovers
--   Eventos de cambio de herramienta SMED
--   Auditoría: tr_smed_changeovers_audit, trg_audit_production_smed_changeovers

-- production.smed_tasks
--   Tareas individuales de cambio SMED
--   Auditoría: tr_smed_tasks_audit, trg_audit_production_smed_tasks

-- production.smed_template_steps
--   Pasos de plantilla SMED
--   Auditoría: tr_smed_template_steps_audit, trg_audit_production_smed_template_steps

-- production.smed_templates
--   Plantillas de secuencia SMED por máquina/herramienta
--   Auditoría: tr_smed_templates_audit, trg_audit_production_smed_templates

-- production.three_button_sessions
--   Sesiones de panel Three-button (OK/NOK/PARADA)
--   Auditoría: tr_three_button_sessions_audit, trg_audit_production_three_button_sessions

-- production.time_entries
--   Entradas de tiempo genéricas de producción
--   Auditoría: tr_time_entries_audit, trg_audit_production_time_entries

-- production.workcenters
--   Centros de trabajo / células de producción
--   Auditoría: tr_workcenters_audit, trg_audit_production_workcenters

-- ============================================================================
-- SECCIÓN 2: INVENTARIO DE VISTAS — schema: production (12 vistas)
-- ============================================================================

-- production.v_active_incidents           — incidencias activas con escalado
-- production.v_active_sessions            — sesiones activas (ended_at IS NULL)
-- production.v_active_sessions_health     — salud de sesiones activas (heartbeat lag)
-- production.v_carbon_footprint_input     — datos para cálculo de huella de carbono
-- production.v_checkout_reasons_by_category  [NUEVA V233] — paradas agrupadas por categoría
-- production.v_checkout_reasons_by_machine   [NUEVA V233] — paradas por máquina (pareto)
-- production.v_checkout_reasons_top_anomalies [NUEVA V233] — anomalías más frecuentes
-- production.v_downtime_pareto            — análisis Pareto de paradas
-- production.v_metrics_clean             — métricas de producción limpias para BI
-- production.v_production_dashboard      — dashboard ejecutivo de producción
-- production.v_session_continuity        — análisis de continuidad de sesiones
-- production.v_session_time_breakdown    — desglose de tiempo por categoría en sesión
-- production.v_staff_time_today         — tiempo de trabajo de personal hoy
-- production.v_time_breakdown_by_category — breakdown de tiempo por categoría

-- ============================================================================
-- SECCIÓN 3: INVENTARIO DE SPs — schema: production (11 SPs)
-- ============================================================================

-- production.sp_detect_and_close_zombie_sessions  [V231 actualizado]
--   Detecta y cierra sesiones zombie (sin heartbeat > umbral ZOMBIE_TIMEOUT)
--   Precondición: V233 aplicada (usa checkout_reason_codes.ZOMBIE_TIMEOUT)

-- production.sp_dispute_session(@session_id, @reason, @user_id)
--   Permite a supervisor impugnar una sesión (corrección manual de timestamps)

-- production.sp_kiosk_change_time_category(@session_id, @segment_id, @new_category)
--   Kiosk: cambia categoría de segmento de tiempo en sesión activa

-- production.sp_kiosk_dispute_my_session(@session_id, @operator_id, @notes)
--   Kiosk: operario solicita revisión de su propia sesión

-- production.sp_kiosk_end_session(@session_id, @checkout_reason_id, @notes)  [V233]
--   Kiosk: cierra sesión de operario con motivo estructurado obligatorio

-- production.sp_kiosk_get_machine_status(@machine_id)
--   Kiosk: devuelve estado actual de máquina (sesión activa, ILUO, ACR pendiente)

-- production.sp_kiosk_get_my_efficiency(@operator_id, @period_days)
--   Kiosk: indicadores de eficiencia del operario para panel personal

-- production.sp_kiosk_get_my_iluo(@operator_id, @machine_id)
--   Kiosk: devuelve nivel ILUO actual del operario para esa máquina

-- production.sp_kiosk_get_session_context(@operator_id)
--   Kiosk: devuelve contexto de sesión activa del operario (OMS + OEE + instrucciones)

-- production.sp_kiosk_heartbeat(@session_id, @source, @payload_json)  [V231]
--   Kiosk: registra heartbeat de sesión activa en production.session_heartbeats

-- production.sp_kiosk_record_part(@session_id, @qty_ok, @qty_nok, @reason)
--   Kiosk: registra producción (piezas OK/NOK) durante sesión

-- production.sp_purge_old_heartbeats  [V231]
--   Purga heartbeats con más de 90 días (job diario SQL Agent)

-- production.sp_purge_processed_predictive_signals  [V233]
--   Purga señales predictivas procesadas con más de 30 días

-- production.sp_session_heartbeat  [V231]
--   SP interno llamado por sp_kiosk_heartbeat: actualiza last_heartbeat_at en OMS

-- production.sp_validate_production_readiness(@machine_id, @operator_id)
--   Valida que todos los requisitos de readiness están cumplidos (ILUO, materiales, instrucciones)

-- ============================================================================
-- SECCIÓN 4: INVENTARIO DE TABLAS — schema: telemetry (14 tablas)
-- ============================================================================

-- telemetry.aggregator_tokens       — tokens de acceso para IoT aggregators
-- telemetry.anomaly_rules           — reglas de detección de anomalías
-- telemetry.csv_schema_definitions  — esquemas CSV para importación masiva
-- telemetry.daily_summaries         — resúmenes diarios de telemetría
-- telemetry.data_points             — puntos de datos IoT (series temporales)
-- telemetry.device_registry         — registro de dispositivos IoT (PLC, sensores)
-- telemetry.energy_per_cycle        — consumo energético por ciclo de prensado
-- telemetry.iot_filtered_events     — eventos filtrados por reglas de anomalía
-- telemetry.metric_definitions      — definición de métricas (kWh, RPM, temperatura, etc.)
-- telemetry.oee_shifts              — OEE calculado por turno (append-only)
-- telemetry.press_configurations    — configuraciones activas de prensa (system-versioned)
-- telemetry.press_configurations_History — historial temporal de configuraciones
-- telemetry.press_curve_profiles    — perfiles de curva de presión
-- telemetry.raw_file_registry       — registro de ficheros raw cargados
-- telemetry.vibration_readings      — lecturas de vibración (predictivo)

-- VISTAS telemetry (3):
--   telemetry.v_cost_per_stroke     — coste energético por golpe de prensa
--   telemetry.v_oee_dashboard       — dashboard OEE en tiempo real
--   telemetry.v_oee_per_die         — OEE desagregado por herramienta

-- SPs telemetry (4):
--   telemetry.sp_deduplicate_readings(@device_id, @period_hours)
--   telemetry.sp_filter_iot_event(@event_json)
--   telemetry.sp_generate_daily_summary(@device_id, @date)
--   telemetry.sp_record_oee_shift(@machine_id, @shift_id, @oee_data_json)

-- TRIGGERS telemetry:
--   Auditoría: 13 pares (tr_/trg_audit_) sobre todas las tablas
--   trg_oee_shifts_append_only   — oee_shifts es append-only (no UPDATE/DELETE)
--   trg_oee_shifts_no_tamper     — valida integridad de cálculos OEE

-- ============================================================================
-- SECCIÓN 5: DDL OBJETOS NUEVOS V227-V233 EN DOMINIO PRODUCCIÓN
-- ============================================================================

-- ─────────────────────────────────────────────────────────────────────────────
-- V231: TABLA production.session_heartbeats
-- ─────────────────────────────────────────────────────────────────────────────
-- Definición completa en verified_v227_v233/V231_session_heartbeat_anti_zombie.sql

-- Columnas principales (referencia, no DDL ejecutable — usar V231 directamente):
-- id               UNIQUEIDENTIFIER NOT NULL PK DEFAULT NEWSEQUENTIALID()
-- session_id       UNIQUEIDENTIFIER NOT NULL FK → operator_machine_sessions(id)
-- heartbeat_at     DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
-- source           NVARCHAR(50) NOT NULL  -- 'kiosk','plc','api','system'
-- payload_json     NVARCHAR(MAX) NULL CHECK ISJSON
-- company_id       TINYINT NOT NULL FK → box00_adn.companies(company_id)
-- Índices: IX_sh_session_id, IX_sh_heartbeat_at (para purga y zombie detection)

-- ─────────────────────────────────────────────────────────────────────────────
-- V233: TABLA production.checkout_reason_codes
-- ─────────────────────────────────────────────────────────────────────────────
-- (referencia estructural — DDL ejecutable en V233 directamente)
-- id                          UNIQUEIDENTIFIER NOT NULL PK
-- code                        NVARCHAR(20) NOT NULL UNIQUE
-- label                       NVARCHAR(200) NOT NULL
-- category                    NVARCHAR(30) NOT NULL  CHECK IN (...)
-- is_anomaly                  BIT NOT NULL DEFAULT 0
-- requires_root_cause         BIT NOT NULL DEFAULT 0
-- triggers_predictive_analysis BIT NOT NULL DEFAULT 0
-- is_active                   BIT NOT NULL DEFAULT 1
-- sort_order                  INT NOT NULL DEFAULT 100
-- created_at                  DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()

-- ─────────────────────────────────────────────────────────────────────────────
-- V233: TABLA production.predictive_signals_queue
-- ─────────────────────────────────────────────────────────────────────────────
-- id              UNIQUEIDENTIFIER NOT NULL PK
-- session_id      UNIQUEIDENTIFIER NOT NULL FK → operator_machine_sessions(id)
-- machine_id      UNIQUEIDENTIFIER NOT NULL FK → master.machines(id)
-- signal_type     NVARCHAR(50) NOT NULL
-- detected_at     DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
-- severity        NVARCHAR(20) NOT NULL CHECK IN ('low','medium','high','critical')
-- payload_json    NVARCHAR(MAX) NULL CHECK ISJSON
-- processed       BIT NOT NULL DEFAULT 0
-- processed_at    DATETIME2 NULL
-- company_id      TINYINT NOT NULL FK → box00_adn.companies(company_id)

-- ============================================================================
-- SECCIÓN 6: MIGRACIONES ORIGEN
-- ============================================================================
-- V109  — 109_operator_machine_control.sql   (operator_machine_sessions base)
-- V110  — 110_integration_glue_code.sql      (integraciones IoT)
-- V115  — 115_add_created_at.sql             (timestamps estándar)
-- V116  — 116_add_missing_indexes.sql        (índices de rendimiento)
-- V119  — 119_data_quality_dashboard.sql     (dashboard métricas)
-- V133  — 133_longevity_hardening.sql        (hardening)
-- V138  — 138_cost_nonneg_checks_and_wo_op_protect.sql (checks)
-- V253  — 253_gap11_oee_analytics.sql        (OEE analytics avanzado)
-- V227  — V227_machine_rate_history.sql      [NUEVO] snapshot tarifa
-- V228  — V228_material_lots_traceability.sql [NUEVO] gate material
-- V229  — V229_work_instructions_versioned.sql [NUEVO] instrucciones versionadas
-- V230  — V230_session_dual_timestamps.sql   [NUEVO] dual timestamps
-- V231  — V231_session_heartbeat_anti_zombie.sql [NUEVO] heartbeat zombies
-- V232  — V232_iluo_blocking_trigger.sql     [NUEVO] bloqueo ILUO
-- V233  — V233_checkout_reasons_catalog.sql  [NUEVO] motivos checkout

-- ============================================================================
-- RESUMEN DEL DOMINIO produccion
-- ============================================================================
-- Tablas production:  26 (incluye 3 nuevas V231+V233)
-- Vistas production:  14 (incluye 3 nuevas V233)
-- SPs production:     15 (incluye 3 nuevos V231+V233)
-- Triggers production: ~73 (auditoría + negocio + 7 nuevos V227-V233)
-- Tablas telemetry:   14 (incluye press_configurations_History)
-- Vistas telemetry:    3
-- SPs telemetry:       4
-- Triggers telemetry: ~30 (auditoría + oee append-only)
-- ============================================================================
