-- =============================================================================
-- V502 — Integridad física BD: DBCC CHECKDB programado + log + 3 invariantes
-- =============================================================================
-- Director 2026-05-26: Experto #12 Guardian Longevidad HW exige "bit hoy lea
-- 2075". Pre-flight encontró job 'PaverBD_Integrity_Check' SIN schedule + 0
-- ejecuciones históricas. Estructura DDL existe (page_verify=CHECKSUM, broker
-- on, FULL recovery) pero NO hay enforcement nightly de integridad física.
--
-- Dictamen Concilio (6/6 favor con condiciones):
--   • #12 Guardian HW: imprescindible
--   • #4 DevOps: CHECKDB precede backup
--   • #19 QA Forense: detección temprana corrupción
--   • #1 Arquitecto BD: PHYSICAL_ONLY nightly + DATA_PURITY semanal
--   • #10 Backend: ventana 02:00-04:00 baja carga
--   • #43 VDA 6.3: evidencia auditoría OEM
--
-- Componentes V502:
--   F1. audit.dbcc_checkdb_log (persistente cada ejecución)
--   F2. dbo.sp_run_dbcc_checkdb_logged (wrapper SP)
--   F3. 3 invariantes integridad física en business_invariants
--   F4. (Manual sysadmin: añadir schedule al job existente — fuera scope SQL nativo)

USE PaverBD;
GO

SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET NOCOUNT ON; SET XACT_ABORT ON;
SET ANSI_PADDING ON; SET ANSI_WARNINGS ON; SET CONCAT_NULL_YIELDS_NULL ON; SET ARITHABORT ON;
GO

PRINT '════ V502 START ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121) + ' ════';
GO

-- ─── F1. audit.dbcc_checkdb_log ─────────────────────────────────────────────
IF OBJECT_ID('audit.dbcc_checkdb_log') IS NULL
BEGIN
    CREATE TABLE audit.dbcc_checkdb_log (
        id                BIGINT IDENTITY(1,1) NOT NULL,
        run_started_at    DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
        run_finished_at   DATETIME2     NULL,
        run_mode          VARCHAR(20)   NOT NULL,  -- FULL | PHYSICAL_ONLY | DATA_PURITY
        result_status     VARCHAR(20)   NOT NULL,  -- success | error | running
        errors_count      INT           NOT NULL DEFAULT 0,
        repair_required   BIT           NOT NULL DEFAULT 0,
        duration_seconds  AS DATEDIFF(SECOND, run_started_at, run_finished_at) PERSISTED,
        full_output       NVARCHAR(MAX) NULL,
        triggered_by      VARCHAR(50)   NOT NULL DEFAULT 'sql_agent',
        db_size_mb        INT           NULL,
        created_at        DATETIME2     NOT NULL DEFAULT SYSUTCDATETIME(),
        created_by        NVARCHAR(128) NOT NULL DEFAULT SUSER_SNAME(),
        CONSTRAINT pk_dbcc_checkdb_log PRIMARY KEY (id),
        CONSTRAINT chk_dbcc_mode CHECK (run_mode IN ('FULL','PHYSICAL_ONLY','DATA_PURITY','EXTENDED_LOGICAL')),
        CONSTRAINT chk_dbcc_status CHECK (result_status IN ('success','error','running','aborted')),
        CONSTRAINT chk_dbcc_errors_nonneg CHECK (errors_count >= 0)
    );
    CREATE INDEX ix_dbcc_log_recent ON audit.dbcc_checkdb_log(run_started_at DESC);
    CREATE INDEX ix_dbcc_log_status ON audit.dbcc_checkdb_log(result_status, run_started_at DESC);
    PRINT '  [V502 F1] audit.dbcc_checkdb_log creada';
END
ELSE PRINT '  [V502 F1] audit.dbcc_checkdb_log ya existe, skip';
GO

-- MS_Descriptions (INV-DOC-100 compliance)
EXEC sys.sp_addextendedproperty @name=N'MS_Description',
    @value=N'Log persistente de cada ejecución DBCC CHECKDB. Fuente de INV-DBCC-FRESH (último éxito <7 días). Evidencia VDA 6.3 + ISO 25010 para auditorías OEM. Experto #12 Guardian Longevidad HW.',
    @level0type=N'SCHEMA', @level0name=N'audit',
    @level1type=N'TABLE',  @level1name=N'dbcc_checkdb_log';
GO

-- ─── F2. SP wrapper dbo.sp_run_dbcc_checkdb_logged ─────────────────────────
IF OBJECT_ID('dbo.sp_run_dbcc_checkdb_logged') IS NOT NULL
    DROP PROCEDURE dbo.sp_run_dbcc_checkdb_logged;
GO

CREATE PROCEDURE dbo.sp_run_dbcc_checkdb_logged
    @run_mode     VARCHAR(20) = 'PHYSICAL_ONLY',
    @triggered_by VARCHAR(50) = 'sql_agent'
AS
BEGIN
    SET NOCOUNT ON;
    -- NO usar XACT_ABORT ON aquí: DBCC CHECKDB no participa en transacciones.
    -- Manejo de errores manual con TRY/CATCH.

    IF @run_mode NOT IN ('FULL','PHYSICAL_ONLY','DATA_PURITY','EXTENDED_LOGICAL')
    BEGIN
        RAISERROR('@run_mode inválido: %s. Usar FULL|PHYSICAL_ONLY|DATA_PURITY|EXTENDED_LOGICAL', 16, 1, @run_mode);
        RETURN;
    END

    DECLARE @log_id BIGINT, @db_size_mb INT;

    SELECT @db_size_mb = SUM(size*8/1024) FROM sys.database_files;

    INSERT INTO audit.dbcc_checkdb_log (run_mode, result_status, triggered_by, db_size_mb)
    VALUES (@run_mode, 'running', @triggered_by, @db_size_mb);
    SET @log_id = SCOPE_IDENTITY();

    DECLARE @sql NVARCHAR(MAX);
    IF @run_mode = 'FULL'              SET @sql = N'DBCC CHECKDB (PaverBD) WITH NO_INFOMSGS, ALL_ERRORMSGS, DATA_PURITY';
    ELSE IF @run_mode = 'PHYSICAL_ONLY' SET @sql = N'DBCC CHECKDB (PaverBD) WITH PHYSICAL_ONLY, NO_INFOMSGS';
    ELSE IF @run_mode = 'DATA_PURITY'   SET @sql = N'DBCC CHECKDB (PaverBD) WITH DATA_PURITY, NO_INFOMSGS';
    ELSE                                SET @sql = N'DBCC CHECKDB (PaverBD) WITH EXTENDED_LOGICAL_CHECKS, NO_INFOMSGS';

    BEGIN TRY
        EXEC sp_executesql @sql;
        -- Sin error → success
        UPDATE audit.dbcc_checkdb_log
           SET result_status='success', run_finished_at=SYSUTCDATETIME(),
               errors_count=0, repair_required=0
         WHERE id=@log_id;
        PRINT 'DBCC CHECKDB ' + @run_mode + ' OK';
    END TRY
    BEGIN CATCH
        UPDATE audit.dbcc_checkdb_log
           SET result_status='error', run_finished_at=SYSUTCDATETIME(),
               errors_count=ISNULL(ERROR_NUMBER(),1), repair_required=1,
               full_output=N'Error: ' + ERROR_MESSAGE() + N' | Severity: ' + CAST(ERROR_SEVERITY() AS NVARCHAR(10))
         WHERE id=@log_id;
        -- Re-lanzar para que job marque fail
        THROW;
    END CATCH
END;
GO

PRINT '  [V502 F2] dbo.sp_run_dbcc_checkdb_logged creado';

-- ─── F3. 3 invariantes integridad física ────────────────────────────────────
-- INV-DBCC-FRESH: último éxito CHECKDB <7 días
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-DBCC-FRESH')
BEGIN
    INSERT INTO dbo.business_invariants (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        N'INV-DBCC-FRESH',
        N'DBCC CHECKDB ejecutado <7 días',
        N'Último DBCC CHECKDB exitoso debe ser <7 días para garantizar integridad física. Experto #12 Guardian Longevidad HW. Job PaverBD_Integrity_Check + sp_run_dbcc_checkdb_logged.',
        N'arquitectura',
        N'invariant_query',
        N'SELECT CASE WHEN DATEDIFF(DAY, MAX(run_started_at), SYSUTCDATETIME()) >= 7 OR MAX(run_started_at) IS NULL THEN 1 ELSE 0 END AS violations FROM audit.dbcc_checkdb_log WHERE result_status=''success''',
        N'CRITICAL',
        1
    );
    PRINT '  [V502 F3.1] INV-DBCC-FRESH creado';
END
ELSE PRINT '  [V502 F3.1] INV-DBCC-FRESH ya existe, skip';

-- INV-PAGE-CHECKSUM-ON: page_verify=CHECKSUM (drift detector)
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-PAGE-CHECKSUM-ON')
BEGIN
    INSERT INTO dbo.business_invariants (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        N'INV-PAGE-CHECKSUM-ON',
        N'page_verify=CHECKSUM activo',
        N'page_verify DEBE ser CHECKSUM (detecta corrupción I/O al leer página). Cualquier valor distinto = riesgo corrupción silenciosa. Experto #12 Guardian Longevidad HW.',
        N'arquitectura',
        N'invariant_query',
        N'SELECT CASE WHEN page_verify_option_desc <> ''CHECKSUM'' THEN 1 ELSE 0 END AS violations FROM sys.databases WHERE name=''PaverBD''',
        N'CRITICAL',
        1
    );
    PRINT '  [V502 F3.2] INV-PAGE-CHECKSUM-ON creado';
END
ELSE PRINT '  [V502 F3.2] INV-PAGE-CHECKSUM-ON ya existe, skip';

-- INV-SUSPECT-PAGES-ZERO: 0 páginas sospechosas (msdb.suspect_pages)
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code='INV-SUSPECT-PAGES-ZERO')
BEGIN
    INSERT INTO dbo.business_invariants (code, name, description, category, enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES (
        N'INV-SUSPECT-PAGES-ZERO',
        N'msdb.suspect_pages = 0',
        N'msdb.dbo.suspect_pages NO debe contener entradas para PaverBD. Cualquier entrada indica error I/O detectado por SQL Server (page checksum failure, torn page, etc.). Experto #12 Guardian Longevidad HW.',
        N'arquitectura',
        N'invariant_query',
        N'SELECT COUNT(*) AS violations FROM msdb.dbo.suspect_pages WHERE database_id=DB_ID(''PaverBD'') AND event_type IN (1,2,3)',
        N'CRITICAL',
        1
    );
    PRINT '  [V502 F3.3] INV-SUSPECT-PAGES-ZERO creado';
END
ELSE PRINT '  [V502 F3.3] INV-SUSPECT-PAGES-ZERO ya existe, skip';

-- Migration history
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_at, applied_by, success)
VALUES ('502', 'V502_dbcc_checkdb_integrity_physical.sql', 'F5982C27FCB97CCEFDF96DFE545348274D9C2B81786FE7B671AE36F498B87FC0', SYSUTCDATETIME(), SUSER_SNAME(), 1);

PRINT '════ V502 COMMIT ════';
PRINT '';
PRINT 'PENDIENTE MANUAL SYSADMIN:';
PRINT '  1. Modificar job PaverBD_Integrity_Check para usar:';
PRINT '     EXEC dbo.sp_run_dbcc_checkdb_logged @run_mode=''PHYSICAL_ONLY'', @triggered_by=''sql_agent_nightly''';
PRINT '  2. Añadir schedule DOMINGO 03:00 → EXEC con @run_mode=''FULL''';
PRINT '  3. Añadir schedule LUNES-SÁBADO 03:00 → EXEC con @run_mode=''PHYSICAL_ONLY''';
GO
