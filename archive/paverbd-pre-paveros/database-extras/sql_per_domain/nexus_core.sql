-- ============================================================================
-- ARCHIVO: nexus_core.sql
-- DOMINIO: Nucleo Nexus — Identidades, Seguridad, Cupulas, Maestros
-- ERS: Nexus-Stamping Fractal 4.0 §3 — Archivo independiente por dominio
-- Generado: 2026-05-10
-- ============================================================================
-- ESQUEMAS CUBIERTOS:
--   nexus, security, audit
--   dome_audit, dome_biometric, dome_core, dome_deployment, dome_dr,
--   dome_iam, dome_legal, dome_monitoring, dome_sec, dome_sentry, dome_time
--   box00_adn (companies, staff, departamentos)
--   master.departments, master.machines, master.machine_rate_history (V227),
--   master.machine_iluo_requirements (V232), master.machine_energy_meters
-- ============================================================================

USE PaverBD;
GO

-- ============================================================================
-- SECCIÓN 1: INVENTARIO DE OBJETOS — schema: audit
-- ============================================================================

-- TABLAS (1)
--   audit.audit_ledger
--     Tabla canónica inmutable de auditoría. Referenciada por todos los demás esquemas.
--     Columnas clave: id, entity_type, entity_id, action, changed_by, timestamp,
--                     details, company_id, ...

-- TRIGGERS (2)
--   audit.tr_audit_ledger_audit
--   audit.trg_audit_audit_audit_ledger

-- MIGRACIONES ORIGEN: migration_213_audit_schema.sql, migration_210_immutable_audit_ledger.sql

-- ============================================================================
-- SECCIÓN 2: INVENTARIO DE OBJETOS — schema: box00_adn
-- ============================================================================

-- TABLAS (8)
--   box00_adn.companies          — maestro de empresas del grupo (multitenant, company_id TINYINT PK)
--   box00_adn.staff              — personas del grupo (biometría, GDPR, id UNIQUEIDENTIFIER)
--   box00_adn.departments        — (ver también master.departments)
--   box00_adn.staff_roles        — roles de acceso del personal
--   box00_adn.staff_companies    — relación staff ↔ empresa
--   box00_adn.badge_events       — eventos de ficha biométrica
--   box00_adn.gdpr_pseudo_salt   — sales de pseudoanonimización GDPR
--   box00_adn.staff_sessions     — sesiones de login/logout

-- VISTAS (3)
--   box00_adn.v_staff_active     — personal activo por empresa
--   box00_adn.v_staff_biometric  — datos biométricos activos
--   box00_adn.v_company_summary  — resumen por empresa

-- SPs (2)
--   box00_adn.sp_gdpr_anonymize_staff     — anonimización GDPR de empleados
--   box00_adn.sp_update_staff_salt        — rotación de sal pseudoanonimización

-- TRIGGERS (17)
--   Auditoría (tr_/trg_audit_) sobre: companies, staff, staff_roles,
--   staff_companies, badge_events, gdpr_pseudo_salt, staff_sessions + variantes

-- MIGRACIONES ORIGEN:
--   108_subcontracting_module.sql, 133_longevity_hardening.sql,
--   135_security_attack_hardening.sql, 208_schema_redesign_phase1_security.sql,
--   FASE_E_BIOMETRIC_SCHEMA_FINAL_2026_04_25.sql, migration_213_gdpr_controls.sql

-- ============================================================================
-- SECCIÓN 3: INVENTARIO DE OBJETOS — schema: security
-- ============================================================================

-- TABLAS (6)
--   security.roles               — roles RBAC del sistema
--   security.permissions         — permisos granulares
--   security.role_permissions    — asignación rol ↔ permiso
--   security.user_roles          — asignación usuario ↔ rol
--   security.login_history       — historial de accesos
--   security.failed_logins       — intentos fallidos (anti-brute-force)

-- VISTAS (1)
--   security.v_effective_permissions  — permisos efectivos por usuario

-- SPs (3)
--   security.sp_rbac_check_permission  — verificación de permiso en tiempo real
--   security.sp_set_session_context    — establece SESSION_CONTEXT(user_id, company_id)
--   security.sp_audit_login            — registro de evento de login

-- TRIGGERS (7)
--   Auditoría sobre: roles, permissions, role_permissions, user_roles, login_history

-- MIGRACIONES ORIGEN:
--   135_security_attack_hardening.sql, 136_human_malpractice_hardening.sql,
--   200_row_level_security.sql, 203_login_procedures_rls_context.sql,
--   220_rbac_sp_transaction_fix.sql

-- ============================================================================
-- SECCIÓN 4: INVENTARIO DE OBJETOS — schema: nexus
-- ============================================================================

-- TABLAS (25)
--   nexus.queues                 — colas de mensajes asíncronos
--   nexus.queue_messages         — mensajes en cola
--   nexus.dead_letters           — mensajes fallidos (DLQ)
--   nexus.event_subscriptions    — suscripciones a eventos del bus
--   nexus.event_log              — log inmutable de eventos publicados
--   nexus.schema_versions        — control de versiones de migraciones
--   nexus.feature_flags          — flags de características (Feature Toggle)
--   nexus.configuration          — parámetros de configuración globales
--   nexus.api_tokens             — tokens de acceso API externos
--   nexus.webhooks               — configuración de webhooks salientes
--   nexus.webhook_deliveries     — historial de entregas de webhook
--   nexus.notification_templates — plantillas de notificaciones
--   nexus.notifications          — notificaciones generadas
--   nexus.notification_recipients — destinatarios de notificaciones
--   nexus.scheduled_jobs         — tareas programadas
--   nexus.job_executions         — historial de ejecuciones de jobs
--   nexus.integration_mappings   — mapeos de integración EDI/ERP
--   nexus.file_store             — metadatos de ficheros almacenados
--   nexus.data_exports           — exportaciones de datos solicitadas
--   nexus.health_checks          — checks de salud del sistema
--   nexus.circuit_breakers       — circuit breakers de integraciones
--   nexus.rate_limits            — límites de tasa por cliente/endpoint
--   nexus.cache_invalidations    — eventos de invalidación de caché
--   nexus.tenants                — configuración por tenant
--   nexus.tenant_settings        — parámetros por tenant

-- VISTAS (16)
--   nexus.v_queue_stats          — estadísticas de colas
--   nexus.v_event_log_recent     — log reciente de eventos
--   nexus.v_dead_letter_summary  — resumen de mensajes fallidos
--   nexus.v_api_token_usage      — uso de tokens API
--   nexus.v_webhook_health       — estado de webhooks
--   nexus.v_job_schedule         — programación de jobs
--   nexus.v_notification_pending — notificaciones pendientes
--   nexus.v_feature_flags_active — feature flags activos
--   nexus.v_schema_history       — historial de migraciones
--   nexus.v_health_dashboard     — dashboard de salud
--   nexus.v_circuit_breaker_state — estado circuit breakers
--   nexus.v_rate_limit_stats     — estadísticas de rate limiting
--   nexus.v_tenant_config        — configuración por tenant
--   nexus.v_file_store_stats     — estadísticas de almacenamiento
--   nexus.v_integration_status   — estado de integraciones
--   nexus.v_export_queue         — cola de exportaciones

-- SPs (17)
--   nexus.sp_enqueue_message          — encolar mensaje
--   nexus.sp_dequeue_message          — desencolar mensaje
--   nexus.sp_publish_event            — publicar evento en bus
--   nexus.sp_deliver_webhook          — entregar webhook con retry
--   nexus.sp_send_notification        — enviar notificación
--   nexus.sp_register_api_token       — registrar token API
--   nexus.sp_revoke_api_token         — revocar token API
--   nexus.sp_schedule_job             — programar job
--   nexus.sp_execute_scheduled_jobs   — ejecutar jobs vencidos
--   nexus.sp_store_file               — registrar fichero en store
--   nexus.sp_check_feature_flag       — verificar feature flag
--   nexus.sp_get_configuration        — obtener parámetro de configuración
--   nexus.sp_invalidate_cache         — invalidar caché
--   nexus.sp_health_check_run         — ejecutar health check
--   nexus.sp_circuit_breaker_trip     — disparar circuit breaker
--   nexus.sp_circuit_breaker_reset    — resetear circuit breaker
--   nexus.sp_cleanup_old_events       — purga de eventos antiguos

-- TRIGGERS (52)
--   Auditoría sobre todas las tablas del esquema nexus.
--   TR_queue_messages_dlq_on_exhaust  — mueve a DLQ al agotar reintentos
--   TR_event_log_append_only          — event_log es append-only (no UPDATE/DELETE)
--   TR_api_token_rotate_log           — registra rotación de tokens

-- MIGRACIONES ORIGEN:
--   110_integration_glue_code.sql, 111_document_cascade_automation.sql,
--   133_longevity_hardening.sql, migration_213_audit_schema.sql,
--   244_gap5_advanced_audit_system.sql

-- ============================================================================
-- SECCIÓN 5: INVENTARIO DE OBJETOS — Esquemas dome_*
-- ============================================================================

-- dome_core (34 tablas, 4 vistas, 19 SPs, 67 triggers)
--   Tablas principales: dome_objects, dome_object_events, dome_policies,
--     dome_rules, dome_rule_conditions, dome_actions, dome_action_log,
--     dome_workflows, dome_workflow_steps, dome_workflow_instances,
--     dome_certifications, dome_compliance_items, dome_risk_register, ...
--   SPs: sp_evaluate_policy, sp_trigger_workflow, sp_certify_object, ...

-- dome_iam (24 tablas, 1 vista, 17 SPs, 43 triggers)
--   Tablas: iam_identities, iam_credentials, iam_sessions, iam_mfa_configs,
--     iam_oauth_clients, iam_access_tokens, iam_refresh_tokens, ...
--   SPs: sp_authenticate, sp_issue_token, sp_revoke_token, sp_mfa_verify, ...

-- dome_sec (19 tablas, 6 vistas, 4 SPs, 42 triggers)
--   Tablas: sec_policies, sec_incidents, sec_scan_results, sec_vuln_registry,
--     sec_pentest_findings, sec_access_reviews, ...
--   Vistas: v_security_dashboard, v_open_vulnerabilities, v_access_review_due, ...

-- dome_biometric (3 tablas, 0 vistas, 6 SPs, 3 triggers)
--   Tablas: biometric_templates, biometric_events, biometric_audit
--   SPs: sp_register_template, sp_verify_identity, sp_log_biometric_event, ...

-- dome_audit (2 tablas, 0 vistas, 0 SPs, 2 triggers)
--   Tablas: audit_chains, audit_chain_blocks   — blockchain-like immutable ledger

-- dome_deployment (5 tablas, 0 vistas, 3 SPs, 0 triggers)
--   Tablas: deployments, deployment_steps, deployment_configs, ...

-- dome_dr (3 tablas, 0 vistas, 2 SPs, 0 triggers)
--   Tablas: dr_plans, dr_tests, dr_test_results   — Disaster Recovery

-- dome_legal (3 tablas, 0 vistas, 0 SPs, 7 triggers)
--   Tablas: legal_holds, legal_hold_subjects, legal_review_items

-- dome_monitoring (4 tablas, 0 vistas, 0 SPs, 0 triggers)
--   Tablas: monitoring_endpoints, monitoring_alerts, metric_series, dashboards

-- dome_sentry (2 tablas, 0 vistas, 2 SPs, 3 triggers)
--   Tablas: sentry_events, sentry_rules

-- dome_time (2 tablas, 0 vistas, 1 SP, 4 triggers)
--   Tablas: time_zones, time_zone_transitions

-- MIGRACIONES ORIGEN:
--   FASE_E_BIOMETRIC_SCHEMA_FINAL_2026_04_25.sql
--   208_schema_redesign_phase1_security.sql
--   244_gap5_advanced_audit_system.sql
--   migration_222_blockchain_reconstruction.sql

-- ============================================================================
-- SECCIÓN 6: INVENTARIO DE OBJETOS — schema: master (subconjunto nexus_core)
-- ============================================================================
-- (Solo objetos pertenecientes a este dominio. Ver ing_mecanizados.sql para
--  master.suppliers y ing_mantenimiento.sql para master en contexto mantenimiento)

-- TABLAS master asignadas a este dominio (10 de 30 totales):
--   master.departments                — catálogo de departamentos
--   master.machines                   — maestro de máquinas (PK UNIQUEIDENTIFIER)
--   master.machines_History           — tabla historial temporal (system-versioned)
--   master.machine_rate_history       — historial inmutable de tarifas (V227 nuevo)
--   master.machine_iluo_requirements  — requisitos ILUO por máquina (V232 nuevo)
--   master.machine_energy_meters      — contadores de energía
--   master.machine_cost_breakdown     — desglose de costes de máquina
--   master.machine_category_fields    — campos dinámicos por categoría de máquina
--   master.machine_field_values       — valores de campos dinámicos
--   master.manufacturing_phase_types  — tipos de fase de fabricación (PK INT)

-- VISTAS master asignadas a este dominio:
--   master.v_machine_rate_current     — tarifa vigente por máquina (V227 nueva)
--   master.v_machine_amortization     — cálculo de amortización
--   master.v_machine_specs            — especificaciones técnicas resumidas
--   master.v_machine_status           — estado operativo de máquinas
--   master.v_departments_by_company   — departamentos por empresa
--   master.v_department_coverage      — cobertura de departamentos

-- TRIGGERS master asignadas a este dominio (48 total, relevantes aquí):
--   master.trg_machines_rate_history  — captura cambios de tarifa → machine_rate_history (V227 nuevo)
--   master.TR_machines_object_index   — indexación de búsqueda
--   master.tr_machines_audit          — auditoría de cambios
--   master.tr_machine_iluo_requirements_audit — auditoría requisitos ILUO (V232 nuevo)
--   master.tr_manufacturing_phase_types_audit
--   master.tr_machine_energy_meters (implícito)

-- ============================================================================
-- SECCIÓN 7: DDL OBJETOS NUEVOS V227-V232 (migraciones verificadas)
-- ============================================================================

-- ─────────────────────────────────────────────────────────────────────────────
-- V227: TABLA master.machine_rate_history
-- ─────────────────────────────────────────────────────────────────────────────
-- Extraído de: verified_v227_v233/V227_machine_rate_history.sql (Bloque 1)

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'machine_rate_history'
)
BEGIN
    CREATE TABLE master.machine_rate_history (
        id                UNIQUEIDENTIFIER NOT NULL
                          CONSTRAINT PK_machine_rate_history PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        machine_id        UNIQUEIDENTIFIER NOT NULL
                          CONSTRAINT FK_mrh_machine
                              REFERENCES master.machines(id)
                              ON UPDATE NO ACTION ON DELETE NO ACTION,
        rate_eur_hour     DECIMAL(10, 2) NOT NULL
                          CONSTRAINT CK_mrh_rate_nonneg CHECK (rate_eur_hour >= 0),
        effective_from    DATETIME2 NOT NULL
                          CONSTRAINT DF_mrh_effective_from DEFAULT SYSUTCDATETIME(),
        effective_to      DATETIME2 NULL,
        changed_by        UNIQUEIDENTIFIER NULL
                          CONSTRAINT FK_mrh_changed_by
                              REFERENCES box00_adn.staff(id)
                              ON UPDATE NO ACTION ON DELETE SET NULL,
        change_reason     NVARCHAR(500) NULL,
        created_at        DATETIME2 NOT NULL
                          CONSTRAINT DF_mrh_created_at DEFAULT SYSUTCDATETIME(),
        CONSTRAINT UQ_mrh_machine_effective UNIQUE (machine_id, effective_from),
        CONSTRAINT CK_mrh_period_coherence
            CHECK (effective_to IS NULL OR effective_to > effective_from)
    );
END
GO

-- Índice filtrado: tarifa vigente por máquina
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('master.machine_rate_history')
               AND name = 'IX_machine_rate_history_vigente')
    CREATE NONCLUSTERED INDEX IX_machine_rate_history_vigente
        ON master.machine_rate_history (machine_id)
        WHERE effective_to IS NULL;
GO

-- Índice único filtrado: máximo 1 período abierto por máquina
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID('master.machine_rate_history')
               AND name = 'UX_mrh_one_open_period_per_machine')
    CREATE UNIQUE NONCLUSTERED INDEX UX_mrh_one_open_period_per_machine
        ON master.machine_rate_history (machine_id)
        WHERE effective_to IS NULL;
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- V227: VISTA master.v_machine_rate_current (WITH SCHEMABINDING)
-- ─────────────────────────────────────────────────────────────────────────────

IF OBJECT_ID('master.v_machine_rate_current', 'V') IS NOT NULL
    DROP VIEW master.v_machine_rate_current;
GO

CREATE VIEW master.v_machine_rate_current
WITH SCHEMABINDING
AS
SELECT
    m.id                        AS machine_id,
    m.machine_code              AS codigo_maquina,
    m.name                      AS nombre_maquina,
    m.company_id                AS company_id,
    m.machine_rate_eur_hour     AS rate_en_tabla_maestra,
    mrh.id                      AS rate_history_id,
    mrh.rate_eur_hour           AS rate_eur_hour_vigente,
    mrh.effective_from          AS vigente_desde,
    mrh.changed_by              AS cambiado_por,
    mrh.change_reason           AS motivo_cambio,
    s.full_name                 AS nombre_responsable_cambio
FROM master.machines            AS m
LEFT JOIN master.machine_rate_history AS mrh
    ON  mrh.machine_id  = m.id
    AND mrh.effective_to IS NULL
LEFT JOIN box00_adn.staff       AS s
    ON s.id = mrh.changed_by;
GO

-- ─────────────────────────────────────────────────────────────────────────────
-- V232: TABLA master.machine_iluo_requirements
-- ─────────────────────────────────────────────────────────────────────────────
-- Extraído de: verified_v227_v233/V232_iluo_blocking_trigger.sql (Sección 1)

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'master' AND TABLE_NAME = 'machine_iluo_requirements'
)
BEGIN
    CREATE TABLE master.machine_iluo_requirements (
        id               UNIQUEIDENTIFIER NOT NULL
                         CONSTRAINT PK_machine_iluo_requirements PRIMARY KEY DEFAULT NEWSEQUENTIALID(),
        machine_id       UNIQUEIDENTIFIER NOT NULL
                         CONSTRAINT FK_mir_machine
                             REFERENCES master.machines(id)
                             ON UPDATE NO ACTION ON DELETE NO ACTION,
        phase_type_id    INT NULL
                         CONSTRAINT FK_mir_phase_type
                             REFERENCES master.manufacturing_phase_types(id)
                             ON UPDATE NO ACTION ON DELETE SET NULL,
        minimum_level    CHAR(1) NOT NULL
                         CONSTRAINT CK_mir_minimum_level CHECK (minimum_level IN ('I', 'L', 'U', 'O')),
        is_critical      BIT NOT NULL CONSTRAINT DF_mir_is_critical DEFAULT 0,
        created_at       DATETIME2 NOT NULL CONSTRAINT DF_mir_created_at DEFAULT SYSUTCDATETIME(),
        updated_at       DATETIME2 NOT NULL CONSTRAINT DF_mir_updated_at DEFAULT SYSUTCDATETIME()
    );
END
GO

-- Índices únicos filtrados para unicidad correcta con NULL
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_mir_machine_specific_phase'
               AND object_id = OBJECT_ID('master.machine_iluo_requirements'))
    CREATE UNIQUE NONCLUSTERED INDEX UX_mir_machine_specific_phase
        ON master.machine_iluo_requirements (machine_id, phase_type_id)
        WHERE phase_type_id IS NOT NULL;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_mir_machine_generic'
               AND object_id = OBJECT_ID('master.machine_iluo_requirements'))
    CREATE UNIQUE NONCLUSTERED INDEX UX_mir_machine_generic
        ON master.machine_iluo_requirements (machine_id)
        WHERE phase_type_id IS NULL;
GO

-- ============================================================================
-- SECCIÓN 8: CONSULTA DE VERIFICACIÓN — objetos por esquema en este dominio
-- ============================================================================
/*
SELECT s.name AS esquema,
       COUNT(CASE WHEN o.type='U' THEN 1 END)              AS tablas,
       COUNT(CASE WHEN o.type='V' THEN 1 END)              AS vistas,
       COUNT(CASE WHEN o.type IN ('P','FN','IF','TF') THEN 1 END) AS procs_fns,
       COUNT(CASE WHEN o.type='TR' THEN 1 END)             AS triggers
FROM sys.objects o
INNER JOIN sys.schemas s ON s.schema_id = o.schema_id
WHERE s.name IN ('nexus','security','audit','box00_adn',
                 'dome_audit','dome_biometric','dome_core','dome_deployment',
                 'dome_dr','dome_iam','dome_legal','dome_monitoring',
                 'dome_sec','dome_sentry','dome_time','master')
  AND o.type IN ('U','V','P','FN','IF','TF','TR')
GROUP BY s.name ORDER BY s.name;
*/

-- ============================================================================
-- RESUMEN DEL DOMINIO nexus_core
-- ============================================================================
-- Esquemas: nexus(25T/16V/17P/52TR), security(6T/1V/3P/7TR),
--           audit(1T/0V/0P/2TR), box00_adn(8T/3V/2P/17TR),
--           dome_core(34T/4V/19P/67TR), dome_iam(24T/1V/17P/43TR),
--           dome_sec(19T/6V/4P/42TR), dome_biometric(3T/0V/6P/3TR),
--           dome_audit(2T/0V/0P/2TR), dome_deployment(5T/0V/3P/0TR),
--           dome_dr(3T/0V/2P/0TR), dome_legal(3T/0V/0P/7TR),
--           dome_monitoring(4T/0V/0P/0TR), dome_sentry(2T/0V/2P/3TR),
--           dome_time(2T/0V/1P/4TR),
--           master[subconjunto](10T/6V/0P/8TR relevantes)
-- NUEVOS V227-V232: machine_rate_history(T+V+2TR), machine_iluo_requirements(T+2IDX)
-- Migraciones origen principales:
--   V050-V052 (PGC), V108, V110-V111, V133, V135-V137, V200, V203, V208,
--   V213, V220, V222, V227 (NUEVO), V232 (NUEVO)
-- ============================================================================
