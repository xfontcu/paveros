-- =============================================================================
--  V712 - Maintenance Scheduler Baseline (task #73 — Programa Mantenimiento)
--
--  Director 2026-06-03: Programa mantenimiento PaverOS para garantizar
--  higiene + velocidad + 50 anos PGO. Spec: F:\PaverOS\Manteniment\
--  PROGRAMA_MANTENIMIENTO_PAVEROS.md (37 tareas D/W/M/Q/A).
--
--  V712 == BASELINE. Crea:
--    1) Schema ops (si no existe)
--    2) Tabla ops.maintenance_history (TEMPORAL SYSTEM_VERSIONING)
--    3) Stored Procedures STUB:
--       - dbo.sp_maint_daily
--       - dbo.sp_maint_weekly
--       - dbo.sp_maint_monthly
--       - dbo.sp_maint_quarterly
--       - dbo.sp_maint_annual
--       (Cada uno: log start + log finish. Daily implementada V716 (D1-D9);
--        weekly/monthly/quarterly/annual siguen STUB pendientes V718+.)
--    4) 5 INV nuevas:
--       - INV-MAINT-DAILY-RECENT     (last_run > 26h critical)
--       - INV-MAINT-WEEKLY-RECENT    (last_run >  8d high)
--       - INV-MAINT-MONTHLY-RECENT   (last_run > 32d critical)
--       - INV-MAINT-QUARTERLY-RECENT (last_run >100d high)
--       - INV-MAINT-ANNUAL-RECENT    (last_run >380d medium)
--
--  Roadmap posterior:
--    - V713: implementar D1-D10 (REORGANIZE INDEX, UPDATE STATISTICS, ...)
--    - V714: implementar W1-W10 (DBCC CHECKDB FULL, REBUILD, ...)
--    - V715: implementar M1-M10 (Iron Mountain, Compliance dossier, ...)
--    - V716: implementar Q1-Q7  (DR drill, pentest, RBAC review, ...)
--    - V717: implementar A1-A10 (Cert rotation, IATF audit, ...)
--
--  RLS: NO se aplica a ops.maintenance_history. Es system-wide (no dept/company).
--
--  Pitfalls T-SQL aplicados (memoria feedback_sql_server_redaccion_scripts):
--    - 1 SECURITY POLICY por tabla (aqui ninguna por system-wide)
--    - EXEC sp_executesql N'...' en UNA LINEA
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - TRY/CATCH + BEGIN TRAN/COMMIT por iteracion
--    - @apply BIT = 0 DRY-RUN default
--    - ASCII puro en comentarios
--
--  Author: Sonnet WW (T73 - Programa Mantenimiento)
--  Date: 2026-06-03
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V712 maintenance scheduler baseline ---------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '712' AND success = 1)
BEGIN
    PRINT '   [SKIP] V712 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE SCHEMA ops (si no existe)';
    PRINT '      2) CREATE TABLE ops.maintenance_history (TEMPORAL SYSTEM_VERSIONING)';
    PRINT '      3) CREATE PROC dbo.sp_maint_daily      (STUB log start/finish)';
    PRINT '      4) CREATE PROC dbo.sp_maint_weekly     (STUB log start/finish)';
    PRINT '      5) CREATE PROC dbo.sp_maint_monthly    (STUB log start/finish)';
    PRINT '      6) CREATE PROC dbo.sp_maint_quarterly  (STUB log start/finish)';
    PRINT '      7) CREATE PROC dbo.sp_maint_annual     (STUB log start/finish)';
    PRINT '      8) INV-MAINT-DAILY-RECENT     (>26h critical)';
    PRINT '      9) INV-MAINT-WEEKLY-RECENT    (> 8d high)';
    PRINT '     10) INV-MAINT-MONTHLY-RECENT   (>32d critical)';
    PRINT '     11) INV-MAINT-QUARTERLY-RECENT (>100d high)';
    PRINT '     12) INV-MAINT-ANNUAL-RECENT    (>380d medium)';
END
ELSE
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION v712;

        -- 1) CREATE SCHEMA ops
        IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = 'ops')
        BEGIN
            EXEC sp_executesql N'CREATE SCHEMA ops AUTHORIZATION dbo;';
            PRINT '   [OK] CREATE SCHEMA ops';
        END
        ELSE PRINT '   [SKIP] schema ops ya existe';

        -- 2) CREATE TABLE ops.maintenance_history (TEMPORAL SYSTEM_VERSIONING)
        IF OBJECT_ID('ops.maintenance_history', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE ops.maintenance_history ( maint_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_maintenance_history PRIMARY KEY, frequency NVARCHAR(20) NOT NULL, task_code NVARCHAR(20) NULL, started_at DATETIME2(3) NOT NULL CONSTRAINT DF_maint_started_at DEFAULT SYSUTCDATETIME(), finished_at DATETIME2(3) NULL, duration_ms INT NULL, success BIT NOT NULL CONSTRAINT DF_maint_success DEFAULT 0, rows_affected BIGINT NULL, output_summary NVARCHAR(MAX) NULL, error_message NVARCHAR(MAX) NULL, executed_by NVARCHAR(200) NOT NULL CONSTRAINT DF_maint_executed_by DEFAULT SUSER_SNAME(), is_demo_data BIT NOT NULL CONSTRAINT DF_maint_is_demo DEFAULT (dbo.fn_resolve_is_demo_from_session()), created_at DATETIME2(3) NOT NULL CONSTRAINT DF_maint_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_maint_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_maint_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_maint_modified_by DEFAULT SUSER_SNAME(), sys_start_time DATETIME2(7) GENERATED ALWAYS AS ROW START HIDDEN CONSTRAINT DF_maint_sys_start DEFAULT SYSUTCDATETIME() NOT NULL, sys_end_time DATETIME2(7) GENERATED ALWAYS AS ROW END HIDDEN CONSTRAINT DF_maint_sys_end DEFAULT CONVERT(DATETIME2(7), ''9999-12-31 23:59:59.9999999'') NOT NULL, PERIOD FOR SYSTEM_TIME (sys_start_time, sys_end_time), CONSTRAINT CK_maint_frequency CHECK (frequency IN (N''daily'', N''weekly'', N''monthly'', N''quarterly'', N''annual'')), CONSTRAINT CK_maint_task_code CHECK (task_code IS NULL OR task_code LIKE N''[DWMQA][0-9]'' OR task_code LIKE N''[DWMQA][0-9][0-9]''), CONSTRAINT CK_maint_duration CHECK (duration_ms IS NULL OR duration_ms >= 0), CONSTRAINT CK_maint_finished_at CHECK (finished_at IS NULL OR finished_at >= started_at) );';
            PRINT '   [OK] CREATE TABLE ops.maintenance_history';

            EXEC sp_executesql N'ALTER TABLE ops.maintenance_history SET (SYSTEM_VERSIONING = ON (HISTORY_TABLE = ops.maintenance_history_history));';
            PRINT '   [OK] SYSTEM_VERSIONING ON (history table ops.maintenance_history_history)';
        END
        ELSE PRINT '   [SKIP] ops.maintenance_history ya existe';

        -- Indices (necesarios para INVs recent + history queries)
        IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_maint_freq_started' AND object_id = OBJECT_ID('ops.maintenance_history'))
        BEGIN
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_maint_freq_started ON ops.maintenance_history (frequency, started_at DESC) INCLUDE (success, finished_at, duration_ms);';
            PRINT '   [OK] IX_maint_freq_started';
        END

        IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_maint_started_at' AND object_id = OBJECT_ID('ops.maintenance_history'))
        BEGIN
            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_maint_started_at ON ops.maintenance_history (started_at DESC) INCLUDE (frequency, success);';
            PRINT '   [OK] IX_maint_started_at';
        END

        -- MS_Description (tabla + columnas principales)
        IF NOT EXISTS (SELECT 1 FROM sys.extended_properties WHERE major_id = OBJECT_ID('ops.maintenance_history') AND minor_id = 0 AND name = 'MS_Description')
            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'Historial de ejecuciones del programa de mantenimiento PaverOS (daily/weekly/monthly/quarterly/annual). V712.', @level0type = N'SCHEMA', @level0name = N'ops', @level1type = N'TABLE', @level1name = N'maintenance_history';

        -- 3) STUB SPs: daily ALTERed por V716 (D1-D9 reales); weekly/monthly/quarterly/annual siguen STUB V718+
        IF OBJECT_ID('dbo.sp_maint_daily', 'P') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_daily AS BEGIN SET NOCOUNT ON; DECLARE @start DATETIME2(3) = SYSUTCDATETIME(); DECLARE @maint_id BIGINT; INSERT INTO ops.maintenance_history (frequency, task_code, started_at, success, output_summary) VALUES (N''daily'', NULL, @start, 0, N''STUB V712: subroutines D1-D10 pendientes V713''); SET @maint_id = SCOPE_IDENTITY(); BEGIN TRY UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 1, output_summary = N''STUB V712 OK - subroutines D1-D10 TODO V713 (REORGANIZE INDEX, UPDATE STATISTICS, DBCC, audit cleanup, log rotation, pycache cleanup, TLog shrink, worker heartbeat, slow queries, disk audit)'' WHERE maint_id = @maint_id; END TRY BEGIN CATCH UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 0, error_message = ERROR_MESSAGE() WHERE maint_id = @maint_id; THROW; END CATCH END';
            PRINT '   [OK] CREATE PROCEDURE dbo.sp_maint_daily (STUB)';
        END
        ELSE PRINT '   [SKIP] dbo.sp_maint_daily ya existe';

        IF OBJECT_ID('dbo.sp_maint_weekly', 'P') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_weekly AS BEGIN SET NOCOUNT ON; DECLARE @start DATETIME2(3) = SYSUTCDATETIME(); DECLARE @maint_id BIGINT; INSERT INTO ops.maintenance_history (frequency, task_code, started_at, success, output_summary) VALUES (N''weekly'', NULL, @start, 0, N''STUB V712: subroutines W1-W10 pendientes V714''); SET @maint_id = SCOPE_IDENTITY(); BEGIN TRY UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 1, output_summary = N''STUB V712 OK - subroutines W1-W10 TODO V714 (DBCC CHECKDB FULL, REBUILD INDEX, UPDATE STATISTICS sampling 50%, RESTORE VERIFYONLY, INV master, SMART check, telemetry rollup, RLS audit, TLS cert, audit_ledger partitions)'' WHERE maint_id = @maint_id; END TRY BEGIN CATCH UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 0, error_message = ERROR_MESSAGE() WHERE maint_id = @maint_id; THROW; END CATCH END';
            PRINT '   [OK] CREATE PROCEDURE dbo.sp_maint_weekly (STUB)';
        END
        ELSE PRINT '   [SKIP] dbo.sp_maint_weekly ya existe';

        IF OBJECT_ID('dbo.sp_maint_monthly', 'P') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_monthly AS BEGIN SET NOCOUNT ON; DECLARE @start DATETIME2(3) = SYSUTCDATETIME(); DECLARE @maint_id BIGINT; INSERT INTO ops.maintenance_history (frequency, task_code, started_at, success, output_summary) VALUES (N''monthly'', NULL, @start, 0, N''STUB V712: subroutines M1-M10 pendientes V715''); SET @maint_id = SCOPE_IDENTITY(); BEGIN TRY UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 1, output_summary = N''STUB V712 OK - subroutines M1-M10 TODO V715 (Iron Mountain offsite, Compliance dossier, Cert expiry 90d warn, capacity planning, worker baselines, log analyzer, DB growth, embedding GC, conversations archive, master tables review)'' WHERE maint_id = @maint_id; END TRY BEGIN CATCH UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 0, error_message = ERROR_MESSAGE() WHERE maint_id = @maint_id; THROW; END CATCH END';
            PRINT '   [OK] CREATE PROCEDURE dbo.sp_maint_monthly (STUB)';
        END
        ELSE PRINT '   [SKIP] dbo.sp_maint_monthly ya existe';

        IF OBJECT_ID('dbo.sp_maint_quarterly', 'P') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_quarterly AS BEGIN SET NOCOUNT ON; DECLARE @start DATETIME2(3) = SYSUTCDATETIME(); DECLARE @maint_id BIGINT; INSERT INTO ops.maintenance_history (frequency, task_code, started_at, success, output_summary) VALUES (N''quarterly'', NULL, @start, 0, N''STUB V712: subroutines Q1-Q7 pendientes V716''); SET @maint_id = SCOPE_IDENTITY(); BEGIN TRY UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 1, output_summary = N''STUB V712 OK - subroutines Q1-Q7 TODO V716 (DR drill RTO/RPO, pentest interno, Concilio 47 audit, Iron Mountain rotacion, TDE cert rotacion avanzada, RBAC review, capacity hardware decision)'' WHERE maint_id = @maint_id; END TRY BEGIN CATCH UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 0, error_message = ERROR_MESSAGE() WHERE maint_id = @maint_id; THROW; END CATCH END';
            PRINT '   [OK] CREATE PROCEDURE dbo.sp_maint_quarterly (STUB)';
        END
        ELSE PRINT '   [SKIP] dbo.sp_maint_quarterly ya existe';

        IF OBJECT_ID('dbo.sp_maint_annual', 'P') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_maint_annual AS BEGIN SET NOCOUNT ON; DECLARE @start DATETIME2(3) = SYSUTCDATETIME(); DECLARE @maint_id BIGINT; INSERT INTO ops.maintenance_history (frequency, task_code, started_at, success, output_summary) VALUES (N''annual'', NULL, @start, 0, N''STUB V712: subroutines A1-A10 pendientes V717''); SET @maint_id = SCOPE_IDENTITY(); BEGIN TRY UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 1, output_summary = N''STUB V712 OK - subroutines A1-A10 TODO V717 (cert rotation programada, schema housekeeping, ADR review, IATF audit externo, Biblias V27/V28 review, patentes/RDI, DR plan refresh, licenses, ISO/IATF/REACH/CBAM dossier, 5S filesystem audit)'' WHERE maint_id = @maint_id; END TRY BEGIN CATCH UPDATE ops.maintenance_history SET finished_at = SYSUTCDATETIME(), duration_ms = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME()), success = 0, error_message = ERROR_MESSAGE() WHERE maint_id = @maint_id; THROW; END CATCH END';
            PRINT '   [OK] CREATE PROCEDURE dbo.sp_maint_annual (STUB)';
        END
        ELSE PRINT '   [SKIP] dbo.sp_maint_annual ya existe';

        -- 4) 5 INV nuevas

        EXEC dbo.sp_upsert_invariant
            @code = 'INV-MAINT-DAILY-RECENT',
            @name = N'Mantenimiento diario ejecutado en las ultimas 26h',
            @description = N'V712: ops.maintenance_history debe tener una ejecucion daily success=1 dentro de las ultimas 26h. Critical si supera porque indica scheduler caido. Spec PROGRAMA_MANTENIMIENTO_PAVEROS.md seccion 2 (03:00 cada dia).',
            @category = 'operations',
            @ers_section = N'IATF 16949 9.1.1 Monitoring + ISO 27001 A.12.1.2',
            @biblia_reference = N'BIBLIA_MAINTENANCE V712',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM ops.maintenance_history WHERE frequency = N''daily'' AND success = 1 AND started_at > DATEADD(HOUR, -26, SYSUTCDATETIME())) THEN 1 ELSE 0 END AS violations',
            @violation_severity = 'critical';
        PRINT '   [OK] INV-MAINT-DAILY-RECENT registrada';

        EXEC dbo.sp_upsert_invariant
            @code = 'INV-MAINT-WEEKLY-RECENT',
            @name = N'Mantenimiento semanal ejecutado en los ultimos 8 dias',
            @description = N'V712: weekly success=1 dentro de 8 dias (margen 24h sobre periodicidad domingo 02:00). High si falla. Spec PROGRAMA_MANTENIMIENTO_PAVEROS.md seccion 3.',
            @category = 'operations',
            @ers_section = N'IATF 16949 9.1.1 + ISO 27001 A.12.1.2',
            @biblia_reference = N'BIBLIA_MAINTENANCE V712',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM ops.maintenance_history WHERE frequency = N''weekly'' AND success = 1 AND started_at > DATEADD(DAY, -8, SYSUTCDATETIME())) THEN 1 ELSE 0 END AS violations',
            @violation_severity = 'high';
        PRINT '   [OK] INV-MAINT-WEEKLY-RECENT registrada';

        EXEC dbo.sp_upsert_invariant
            @code = 'INV-MAINT-MONTHLY-RECENT',
            @name = N'Mantenimiento mensual ejecutado en los ultimos 32 dias',
            @description = N'V712: monthly success=1 dentro de 32 dias. Critical (Iron Mountain offsite + compliance dossier obligatorios). Spec PROGRAMA_MANTENIMIENTO_PAVEROS.md seccion 4.',
            @category = 'operations',
            @ers_section = N'IATF 16949 9.1.1 + REACH/CBAM monthly + SOC2 CC7.5',
            @biblia_reference = N'BIBLIA_MAINTENANCE V712',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM ops.maintenance_history WHERE frequency = N''monthly'' AND success = 1 AND started_at > DATEADD(DAY, -32, SYSUTCDATETIME())) THEN 1 ELSE 0 END AS violations',
            @violation_severity = 'critical';
        PRINT '   [OK] INV-MAINT-MONTHLY-RECENT registrada';

        EXEC dbo.sp_upsert_invariant
            @code = 'INV-MAINT-QUARTERLY-RECENT',
            @name = N'Mantenimiento trimestral ejecutado en los ultimos 100 dias',
            @description = N'V712: quarterly success=1 dentro de 100 dias. High (DR drill + pentest + Concilio 47 audit + RBAC review). Spec PROGRAMA_MANTENIMIENTO_PAVEROS.md seccion 5.',
            @category = 'operations',
            @ers_section = N'IATF 9.2 Internal Audit + ISO 27001 A.18.2.3 + SOC2 CC4.1',
            @biblia_reference = N'BIBLIA_MAINTENANCE V712',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM ops.maintenance_history WHERE frequency = N''quarterly'' AND success = 1 AND started_at > DATEADD(DAY, -100, SYSUTCDATETIME())) THEN 1 ELSE 0 END AS violations',
            @violation_severity = 'high';
        PRINT '   [OK] INV-MAINT-QUARTERLY-RECENT registrada';

        EXEC dbo.sp_upsert_invariant
            @code = 'INV-MAINT-ANNUAL-RECENT',
            @name = N'Mantenimiento anual ejecutado en los ultimos 380 dias',
            @description = N'V712: annual success=1 dentro de 380 dias (margen 15d sobre periodicidad 1 enero). Medium (IATF audit externo + cert rotation programada + ADR review). Spec PROGRAMA_MANTENIMIENTO_PAVEROS.md seccion 6.',
            @category = 'operations',
            @ers_section = N'IATF 9.2 audit anual + ISO 27001 A.18.2.1 + 50 anos PGO',
            @biblia_reference = N'BIBLIA_MAINTENANCE V712',
            @enforcement_mechanism = N'check_query',
            @verification_query = N'SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM ops.maintenance_history WHERE frequency = N''annual'' AND success = 1 AND started_at > DATEADD(DAY, -380, SYSUTCDATETIME())) THEN 1 ELSE 0 END AS violations',
            @violation_severity = 'medium';
        PRINT '   [OK] INV-MAINT-ANNUAL-RECENT registrada';

        -- 5) migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('712', 'V712_maintenance_scheduler_baseline.sql', '__V712_MAINT_BASELINE__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        COMMIT TRANSACTION v712;
        PRINT '   V712 APPLY OK - schema ops + maintenance_history + 5 SPs STUB + 5 INV nuevas';
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v712;
        PRINT '   V712 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
