-- =============================================================================
--  V717 - sp_audit_archive (resuelve INV-NO-BROKEN-REFS HIGH abierta por V716)
--
--  V716 sp_maint_d4_archive_audit_ledger llama a dbo.sp_audit_archive que
--  nunca fue creado (deferred name resolution permitio CREATE pero D4 fallaria
--  en runtime + INV-NO-BROKEN-REFS HIGH detecto referencia rota).
--
--  Norma constitucional Pilar 12 (feedback_cero_parches Director 2026-05-19):
--  solucion de raiz YA, no parche. Crear el SP con responsabilidad declarada
--  en V716 spec ("count rows > 90d en dbo.audit_ledger - report only").
--
--  Diseno:
--    - dbo.sp_audit_archive @days_old INT = 90 (defecto)
--    - Cuenta filas en dbo.audit_ledger (canonica V430) > @days_old
--    - INSERT report en ops.audit_archive_reports (audit historico)
--    - SELECT resultado para caller (sp_maint_d4 captura para output_summary)
--    - NO mueve datos (no hay tabla archive destino aun; ampliable V718+)
--
--  Pitfalls T-SQL aplicados (memoria feedback_sql_server_redaccion_scripts):
--    - sp_executesql N'...' en UNA LINEA para CREATE PROCEDURE
--    - NO RETURN fuera SP
--    - NO GO dentro TRY/CATCH
--    - @apply BIT = 0 DRY-RUN default
--    - BEGIN TRAN/COMMIT por iteracion (no global con XACT_ABORT)
--    - ASCII puro
--    - sp_upsert_invariant no aplica (no INV nuevo)
--
--  Author: Opus 4.7 (resolver INV-NO-BROKEN-REFS HIGH abierto post-V716)
--  Date: 2026-06-04
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

USE PaverBD;
GO

PRINT '-- V717 sp_audit_archive (raiz INV-NO-BROKEN-REFS) -----------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '717' AND success = 1)
BEGIN
    PRINT '   [SKIP] V717 ya aplicada.';
END
ELSE IF @apply = 0
BEGIN
    PRINT '   [DRY-RUN] Si @apply=1:';
    PRINT '      1) CREATE TABLE ops.audit_archive_reports (si no existe)';
    PRINT '      2) CREATE PROCEDURE dbo.sp_audit_archive (report only > N dias)';
    PRINT '      3) Smoke test: EXEC dbo.sp_audit_archive @days_old=90';
    PRINT '      4) Registrar V717 en migration_history';
END
ELSE
BEGIN
    BEGIN TRY
        -- 1) Tabla ops.audit_archive_reports (historico audit de cada ejecucion)
        IF OBJECT_ID('ops.audit_archive_reports', 'U') IS NULL
        BEGIN
            EXEC sp_executesql N'CREATE TABLE ops.audit_archive_reports ( report_id BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_aar PRIMARY KEY, checked_at DATETIME2(3) NOT NULL CONSTRAINT DF_aar_checked DEFAULT SYSUTCDATETIME(), source_table NVARCHAR(200) NOT NULL CONSTRAINT DF_aar_source DEFAULT N''dbo.audit_ledger'', days_threshold INT NOT NULL CONSTRAINT DF_aar_days DEFAULT 90, rows_older BIGINT NOT NULL CONSTRAINT DF_aar_rows_old DEFAULT 0, total_rows BIGINT NOT NULL CONSTRAINT DF_aar_total DEFAULT 0, oldest_row DATETIME2(3) NULL, action_taken NVARCHAR(50) NOT NULL CONSTRAINT DF_aar_action DEFAULT N''REPORT_ONLY'', executed_by NVARCHAR(128) NOT NULL CONSTRAINT DF_aar_exec_by DEFAULT SUSER_SNAME(), created_at DATETIME2(3) NOT NULL CONSTRAINT DF_aar_created_at DEFAULT SYSUTCDATETIME(), created_by NVARCHAR(128) NOT NULL CONSTRAINT DF_aar_created_by DEFAULT SUSER_SNAME(), modified_at DATETIME2(3) NOT NULL CONSTRAINT DF_aar_modified_at DEFAULT SYSUTCDATETIME(), modified_by NVARCHAR(128) NOT NULL CONSTRAINT DF_aar_modified_by DEFAULT SUSER_SNAME(), CONSTRAINT CK_aar_days CHECK (days_threshold >= 0), CONSTRAINT CK_aar_rows_old CHECK (rows_older >= 0), CONSTRAINT CK_aar_total CHECK (total_rows >= 0) );';
            PRINT '   [OK] CREATE TABLE ops.audit_archive_reports';

            EXEC sp_executesql N'CREATE NONCLUSTERED INDEX IX_aar_checked ON ops.audit_archive_reports (checked_at DESC) INCLUDE (rows_older, action_taken);';
            PRINT '   [OK] IX_aar_checked';

            EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'Audit historico ejecuciones dbo.sp_audit_archive. report-only mode (V717). Ampliable V718+ con action_taken=MOVED cuando exista tabla destino archive.', @level0type = N'SCHEMA', @level0name = N'ops', @level1type = N'TABLE', @level1name = N'audit_archive_reports';
        END
        ELSE PRINT '   [SKIP] ops.audit_archive_reports ya existe';

        -- 2) CREATE PROCEDURE dbo.sp_audit_archive (report only mode)
        IF OBJECT_ID('dbo.sp_audit_archive', 'P') IS NOT NULL EXEC sp_executesql N'DROP PROCEDURE dbo.sp_audit_archive';
        EXEC sp_executesql N'CREATE PROCEDURE dbo.sp_audit_archive @days_old INT = 90 AS BEGIN SET NOCOUNT ON; DECLARE @old BIGINT = 0, @total BIGINT = 0, @oldest DATETIME2(3) = NULL; SELECT @old = SUM(CASE WHEN created_at < DATEADD(DAY, -@days_old, SYSUTCDATETIME()) THEN 1 ELSE 0 END), @total = COUNT_BIG(*), @oldest = MIN(created_at) FROM dbo.audit_ledger; SET @old = ISNULL(@old, 0); INSERT INTO ops.audit_archive_reports (source_table, days_threshold, rows_older, total_rows, oldest_row, action_taken) VALUES (N''dbo.audit_ledger'', @days_old, @old, @total, @oldest, N''REPORT_ONLY''); SELECT @old AS rows_older, @total AS total_rows, @oldest AS oldest_row, N''REPORT_ONLY'' AS action_taken; END';
        PRINT '   [OK] CREATE PROCEDURE dbo.sp_audit_archive (report only)';

        EXEC sys.sp_addextendedproperty @name = N'MS_Description', @value = N'V717: Report-only audit de filas viejas en dbo.audit_ledger. Llamado por sp_maint_d4_archive_audit_ledger (V716). Inserta en ops.audit_archive_reports + devuelve resultado. NO mueve datos (sin destino archive aun).', @level0type = N'SCHEMA', @level0name = N'dbo', @level1type = N'PROCEDURE', @level1name = N'sp_audit_archive';

        -- 3) Smoke test
        PRINT '   [SMOKE] Ejecutando sp_audit_archive @days_old=90 ...';
        EXEC dbo.sp_audit_archive @days_old = 90;
        PRINT '   [OK] smoke test sp_audit_archive completado';

        -- 4) migration_history
        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('717', 'V717_sp_audit_archive_stub.sql', '__V717_SP_AUDIT_ARCHIVE__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V717 APPLY OK - dbo.sp_audit_archive + ops.audit_archive_reports';
        PRINT '   INV-NO-BROKEN-REFS HIGH debe resolverse en proxima verify (referencia V716 D4 ya no rota)';
    END TRY
    BEGIN CATCH
        PRINT '   V717 FAILED: ' + ERROR_MESSAGE();
        PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
        THROW;
    END CATCH
END
GO
