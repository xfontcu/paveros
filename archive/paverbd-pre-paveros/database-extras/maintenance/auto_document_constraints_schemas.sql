-- Doc CHECK constraints + FKs + Schemas con MS_Description.
-- Descripciones derivadas de la propia definition / referenced object.

SET NOCOUNT ON;
USE PaverBD;
GO

PRINT '=== Doc CHECK constraints + FKs + Schemas ===';
GO

-- ── SCHEMAS ───────────────────────────────────────────────────────────────
DECLARE @schema_descs TABLE (schema_name SYSNAME, description NVARCHAR(2000));
INSERT INTO @schema_descs VALUES
    ('box00_adn',       N'ADN corporativo: empresas, departamentos, staff. Fuente de identidad multi-tenant del grupo (4 empresas).'),
    ('master',          N'Datos maestros: máquinas, materiales, suppliers, coatings, locations, units_of_measure, currencies, manufacturing_phase_types.'),
    ('engineering',     N'Ingeniería de troqueles: dies, components, BOM, CAM, instrucciones, diseños, simulaciones.'),
    ('production',      N'Operaciones de planta: OMS (Operator Machine Sessions), heartbeats, downtime_events, producción.'),
    ('maintenance',     N'Mantenimiento + Concilio: work_orders, manufacturing_orders, audit_ledger, OEE, calibraciones.'),
    ('quality',         N'Calidad IATF/VDA: SPC, NC, 8D, AQL, control plans, PPAP, lot certificates, material lots.'),
    ('materials',       N'Material lots y trazabilidad V228. Lote físico con cert 3.1 EN 10204.'),
    ('commercial',      N'Comercial: CRM, opportunities, quotations, client_orders, invoices, delivery_notes, payment_entries.'),
    ('logistics',       N'Logística: warehouse, shipments, picking, delivery, containers, returns.'),
    ('rrhh',            N'Recursos Humanos: empleados, ILUO, PGO, EPI, fatigue, GCT (¡PII!), knowledge transfer.'),
    ('compliance',      N'Compliance: GDPR, ISO, VDA, TISAX, REACH/RoHS, audit, RLS policies, masking funcs.'),
    ('dome_legal',      N'Cúpula Legal: audit_trail constitucional append-only (hash chain SHA-256 tamper-evident).'),
    ('dome_iam',        N'Cúpula IAM: users, roles, permissions, biometric, MFA, anomaly detection, RAG permissions.'),
    ('dome_sec',        N'Cúpula Security: Aegis threat intel, honeypots, DDL audit, geofencing, rate limit, vulnerability scans.'),
    ('dome_core',       N'Cúpula Cuántica núcleo: system_state, cupula_scopes, simulation, AI inbox, automation dashboards.'),
    ('dome_audit',      N'Cúpula Audit: cross-cutting auditing capabilities.'),
    ('dome_biometric',  N'Cúpula Biometric: enrolamiento + verificación + behavioral profiles.'),
    ('dome_deployment', N'Cúpula Deployment: pipeline + releases.'),
    ('dome_dr',         N'Cúpula Disaster Recovery: planes y simulacros.'),
    ('dome_monitoring', N'Cúpula Monitoring: métricas operativas, alerting.'),
    ('dome_sentry',     N'Cúpula Sentry: object_registry auto-poblado por DDL trigger.'),
    ('dome_time',       N'Cúpula Time: server time sync, timezone, NTP.'),
    ('nexus',           N'Bus de eventos + integración inter-departamental. boxes + queues + event_bus.'),
    ('rdi',             N'I+D+i: research_projects, experiments, intellectual_property, vigilancia tecnológica.'),
    ('knowledge',       N'Knowledge management: entries, meetings, decisions, agreements (ISO 30401).'),
    ('knowledge_mgmt',  N'Document lifecycle + lessons learned formal.'),
    ('digital_thread',  N'Digital Thread ISO 30186: trazabilidad cruzada entidad↔entidad, gemelo digital.'),
    ('accounting',      N'PGC 2007 contable: plan_cuentas, asientos.'),
    ('fiscal',          N'Fiscal AEAT: modelo 303 IVA + futuro 347/390.'),
    ('banking',         N'Bancos: cuenta_bancaria (IBAN encriptado).'),
    ('financial',       N'Financial analytics: invoice_lines, payments, profitability, controller views.'),
    ('financial_analytics', N'Variance + cost analysis materializado mensual.'),
    ('hr_management',   N'HR management adicional (gap16).'),
    ('costing',         N'Costing detallado: máquinas, fases, recambios.'),
    ('procurement',     N'Procurement: RFQ, POs, subcontracts, supplier evaluations.'),
    ('supply',          N'Supply: contratos, agreements.'),
    ('supply_chain',    N'Supply chain analytics (gap13).'),
    ('isa95',           N'ISA-95 estándar L0-L4 + adapter views sobre tablas existentes.'),
    ('sustainability',  N'ESG: carbon, water, waste, energy, GRI, supplier_esg_scores.'),
    ('safety',          N'PRL salud y seguridad laboral (ley 31/95).'),
    ('it',              N'IT service desk: tickets, health.'),
    ('integration',     N'Integraciones externas: M365, Email IMAP, AI, SCADA, Chronos scheduling.'),
    ('integration_api', N'API gateway externas.'),
    ('auth',            N'Auth: WebAuthn challenges, sessions auxiliares.'),
    ('audit',           N'Audit base schema.'),
    ('security',        N'Security legacy schema.'),
    ('automation',      N'Reglas automatización + log.'),
    ('baseline',        N'Baselines de referencia.'),
    ('docvault',        N'Docvault: gestión documental con S3-like.'),
    ('dms',             N'DMS legacy.'),
    ('edge_ai',         N'Edge AI: parada_events tipificadas <50ms (Sprint 2).'),
    ('telemetry',       N'Telemetría IoT: iot_filtered_events, daily_summaries, oee_shifts, metric_definitions.'),
    ('oee',             N'OEE analytics agregados (gap11).'),
    ('mdm',             N'Master Data Management: vistas canónicas + funciones lookup.'),
    ('analytics',       N'Feature usage tracking: DAU/WAU/MAU, adoption_pct (V271).'),
    ('ai',              N'IA: schema_catalog (RAG), interactions, learning_loop, HITL proposals, vision, sandbox.'),
    ('visual_management', N'LED + Andon + Pick-to-Light (V254 Sprint 2).'),
    ('migration',       N'Migration metadata: flyway_migration_mapping.'),
    ('rls',             N'RLS helper functions.');

DECLARE @sch SYSNAME, @desc NVARCHAR(2000);
DECLARE @added INT = 0;
DECLARE cur_sch CURSOR LOCAL FAST_FORWARD FOR SELECT schema_name, description FROM @schema_descs;
OPEN cur_sch;
FETCH NEXT FROM cur_sch INTO @sch, @desc;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF EXISTS(SELECT 1 FROM sys.schemas WHERE name=@sch)
       AND NOT EXISTS(SELECT 1 FROM sys.extended_properties ep
                      JOIN sys.schemas s ON s.schema_id = ep.major_id
                      WHERE s.name=@sch AND ep.class=3 AND ep.name='MS_Description')
    BEGIN
        BEGIN TRY
            EXEC sp_addextendedproperty
                @name=N'MS_Description', @value=@desc,
                @level0type=N'SCHEMA', @level0name=@sch;
            SET @added = @added + 1;
        END TRY BEGIN CATCH END CATCH
    END
    FETCH NEXT FROM cur_sch INTO @sch, @desc;
END
CLOSE cur_sch; DEALLOCATE cur_sch;
PRINT 'Schemas doc: ' + CAST(@added AS VARCHAR);
GO

-- ── CHECK CONSTRAINTS ─────────────────────────────────────────────────────
DECLARE @ck_added INT = 0;
DECLARE @ck_name SYSNAME, @schema_name SYSNAME, @table_name SYSNAME, @ck_def NVARCHAR(MAX);

DECLARE cur_ck CURSOR LOCAL FAST_FORWARD FOR
    SELECT cc.name, OBJECT_SCHEMA_NAME(cc.parent_object_id), OBJECT_NAME(cc.parent_object_id), cc.definition
    FROM sys.check_constraints cc
    WHERE NOT EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=cc.object_id AND ep.name='MS_Description');

OPEN cur_ck;
FETCH NEXT FROM cur_ck INTO @ck_name, @schema_name, @table_name, @ck_def;
WHILE @@FETCH_STATUS = 0
BEGIN
    -- Descripción derivada de la definition (truncada a 1500 chars)
    DECLARE @ck_desc NVARCHAR(2000) = N'Regla de negocio: ' + LEFT(@ck_def, 1500);

    BEGIN TRY
        EXEC sp_addextendedproperty
            @name=N'MS_Description', @value=@ck_desc,
            @level0type=N'SCHEMA', @level0name=@schema_name,
            @level1type=N'TABLE',  @level1name=@table_name,
            @level2type=N'CONSTRAINT', @level2name=@ck_name;
        SET @ck_added = @ck_added + 1;
    END TRY BEGIN CATCH END CATCH

    FETCH NEXT FROM cur_ck INTO @ck_name, @schema_name, @table_name, @ck_def;
END
CLOSE cur_ck; DEALLOCATE cur_ck;
PRINT 'CHECK constraints doc: ' + CAST(@ck_added AS VARCHAR);
GO

-- ── FOREIGN KEYS ──────────────────────────────────────────────────────────
DECLARE @fk_added INT = 0;
DECLARE @fk_name SYSNAME, @fk_schema SYSNAME, @fk_table SYSNAME, @ref_full NVARCHAR(257);

DECLARE cur_fk CURSOR LOCAL FAST_FORWARD FOR
    SELECT fk.name,
           OBJECT_SCHEMA_NAME(fk.parent_object_id),
           OBJECT_NAME(fk.parent_object_id),
           OBJECT_SCHEMA_NAME(fk.referenced_object_id)+'.'+OBJECT_NAME(fk.referenced_object_id)
    FROM sys.foreign_keys fk
    WHERE NOT EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=fk.object_id AND ep.name='MS_Description');

OPEN cur_fk;
FETCH NEXT FROM cur_fk INTO @fk_name, @fk_schema, @fk_table, @ref_full;
WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE @fk_desc NVARCHAR(2000) = N'FK referencia a ' + @ref_full + N'. Integridad referencial enforced (' + @fk_name + N').';

    BEGIN TRY
        EXEC sp_addextendedproperty
            @name=N'MS_Description', @value=@fk_desc,
            @level0type=N'SCHEMA', @level0name=@fk_schema,
            @level1type=N'TABLE',  @level1name=@fk_table,
            @level2type=N'CONSTRAINT', @level2name=@fk_name;
        SET @fk_added = @fk_added + 1;
    END TRY BEGIN CATCH END CATCH

    FETCH NEXT FROM cur_fk INTO @fk_name, @fk_schema, @fk_table, @ref_full;
END
CLOSE cur_fk; DEALLOCATE cur_fk;
PRINT 'FK constraints doc: ' + CAST(@fk_added AS VARCHAR);
GO

PRINT '';
PRINT '=== Cobertura final ===';
SELECT 'Schemas business' AS tipo,
  (SELECT COUNT(*) FROM sys.schemas WHERE schema_id > 4 AND schema_id < 16384) AS total,
  (SELECT COUNT(*) FROM sys.schemas s WHERE s.schema_id > 4 AND s.schema_id < 16384 AND EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=s.schema_id AND ep.class=3 AND ep.name='MS_Description')) AS docs
UNION ALL
SELECT 'CHECK constraints',
  (SELECT COUNT(*) FROM sys.check_constraints),
  (SELECT COUNT(*) FROM sys.check_constraints cc WHERE EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=cc.object_id AND ep.name='MS_Description'))
UNION ALL
SELECT 'Foreign Keys',
  (SELECT COUNT(*) FROM sys.foreign_keys),
  (SELECT COUNT(*) FROM sys.foreign_keys fk WHERE EXISTS(SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=fk.object_id AND ep.name='MS_Description'));
GO
