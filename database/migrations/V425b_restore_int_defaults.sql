-- =============================================================================
-- V425b — Restaurar 2 defaults INT perdidos en V425 + cerrar invariante + history
-- =============================================================================
-- V425 perdió 2 defaults por incompatibilidad de tipo (columnas INT, no datetime):
--   - dome_time.heartbeat.utc_offset_minutes (int NOT NULL)
--   - rdi.project_budget.fiscal_year (int NOT NULL)
-- Causa raíz: el cursor de V425 sustituyó `DEFAULT (X)` entero por SYSUTCDATETIME(),
-- no preservó la expresión que envolvía GETDATE().
--
-- Fix correcto (cero parches): defaults INT con expresión UTC equivalente.
--   - utc_offset_minutes → DATEDIFF(MINUTE, SYSUTCDATETIME(), SYSDATETIME())
--   - fiscal_year         → YEAR(SYSUTCDATETIME())
--
-- También: INV-NO-LOCAL-DEF queda registrado (ers_section ≤20c), migration_history
-- V425 actualizado a success=1, V425b registrado.
-- =============================================================================

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;

USE PaverBD;

DECLARE @start datetime2 = SYSUTCDATETIME();
DECLARE @errcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V425b START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT '════════════════════════════════════════════════════════════';

-- ─── 1. Restaurar default dome_time.heartbeat.utc_offset_minutes ──────────
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.default_constraints dc
        JOIN sys.tables t ON dc.parent_object_id = t.object_id
        WHERE SCHEMA_NAME(t.schema_id)='dome_time' AND t.name='heartbeat'
          AND dc.parent_column_id = (SELECT column_id FROM sys.columns
                                     WHERE object_id=OBJECT_ID('dome_time.heartbeat')
                                       AND name='utc_offset_minutes')
    )
    BEGIN
        ALTER TABLE dome_time.heartbeat
            ADD CONSTRAINT DF_heartbeat_utc_offset_minutes
            DEFAULT (DATEDIFF(MINUTE, SYSUTCDATETIME(), SYSDATETIME()))
            FOR utc_offset_minutes;
        PRINT '  [+] dome_time.heartbeat.utc_offset_minutes default restored';
    END
    ELSE PRINT '  [=] dome_time.heartbeat.utc_offset_minutes ya tiene default';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'utc_offset_minutes: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] utc_offset_minutes: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 2. Restaurar default rdi.project_budget.fiscal_year ──────────────────
BEGIN TRY
    IF NOT EXISTS (
        SELECT 1 FROM sys.default_constraints dc
        JOIN sys.tables t ON dc.parent_object_id = t.object_id
        WHERE SCHEMA_NAME(t.schema_id)='rdi' AND t.name='project_budget'
          AND dc.parent_column_id = (SELECT column_id FROM sys.columns
                                     WHERE object_id=OBJECT_ID('rdi.project_budget')
                                       AND name='fiscal_year')
    )
    BEGIN
        ALTER TABLE rdi.project_budget
            ADD CONSTRAINT DF_project_budget_fiscal_year
            DEFAULT (YEAR(SYSUTCDATETIME()))
            FOR fiscal_year;
        PRINT '  [+] rdi.project_budget.fiscal_year default restored';
    END
    ELSE PRINT '  [=] rdi.project_budget.fiscal_year ya tiene default';
END TRY
BEGIN CATCH
    SET @errcount += 1;
    SET @log += N'fiscal_year: ' + ERROR_MESSAGE() + NCHAR(10);
    PRINT '  [ERR] fiscal_year: ' + ERROR_MESSAGE();
END CATCH;

-- ─── 3. Crear INV-NO-LOCAL-DEF con ers_section ≤20c ──────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NO-LOCAL-DEF')
BEGIN
    BEGIN TRY
        INSERT INTO dbo.business_invariants
            (code, name, description, category, ers_section, biblia_reference,
             enforcement_mechanism, verification_query, violation_severity, is_active)
        VALUES
            ('INV-NO-LOCAL-DEF',
             N'Defaults sin time local',
             N'IATF 7.5.3.2 + GDPR 32: defaults timestamp en UTC para trazabilidad cross-DST. V425 migró 668 defaults locales/deprecated → SYSUTCDATETIME. Reaparición=regresión.',
             'compliance',
             'ADR-008.2',
             N'Forense FORENSE-1 (2026-05-24) — P0-12',
             N'sp_check_all_invariants nightly',
             N'SELECT COUNT(*) AS violations FROM sys.default_constraints dc JOIN sys.tables t ON dc.parent_object_id=t.object_id WHERE t.is_ms_shipped=0 AND ((LOWER(dc.definition) LIKE ''%getdate%'' AND LOWER(dc.definition) NOT LIKE ''%utcdate%'') OR (LOWER(dc.definition) LIKE ''%sysdatetime%'' AND LOWER(dc.definition) NOT LIKE ''%utc%'') OR LOWER(dc.definition) LIKE ''%getutcdate%'')',
             'high', 1);
        PRINT '  [+] INV-NO-LOCAL-DEF creado';
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        SET @log += N'INV: ' + ERROR_MESSAGE() + NCHAR(10);
        PRINT '  [ERR] INV: ' + ERROR_MESSAGE();
    END CATCH;
END
ELSE PRINT '  [=] INV-NO-LOCAL-DEF ya existía';

-- ─── 4. Cerrar V425 en migration_history (success=1) ───────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '425')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES ('425', 'V425_defaults_to_sysutcdatetime.sql', 'sha256:pending',
            SUSER_SNAME(), SYSDATETIME(), 1,
            N'666 regenerados; 2 INT defaults restaurados en V425b');
    PRINT '  [+] migration_history V425 registrado (post-V425b)';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success = 1,
           error_message = N'666 regenerados; 2 INT defaults restaurados en V425b',
           modified_at = SYSUTCDATETIME()
     WHERE version = '425';
    PRINT '  [~] migration_history V425 actualizado a success=1';
END

-- ─── 5. Registrar V425b en migration_history ─────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '425b')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES ('425b', 'V425b_restore_int_defaults.sql', 'sha256:pending',
            SUSER_SNAME(), SYSDATETIME(),
            CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
            NULLIF(@log, ''));
    PRINT '  [+] migration_history V425b registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = NULLIF(@log, ''),
           modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
     WHERE version = '425b';
END

-- ─── 6. POST-FLIGHT MITOCONDRIAL COMPLETO ─────────────────────────────────
DECLARE @local_residual INT, @sysutc_total INT, @inv_count INT;
SELECT
    @local_residual = SUM(CASE WHEN
        (LOWER(definition) LIKE '%getdate%' AND LOWER(definition) NOT LIKE '%utcdate%')
        OR (LOWER(definition) LIKE '%sysdatetime%' AND LOWER(definition) NOT LIKE '%utc%')
        OR LOWER(definition) LIKE '%getutcdate%'
        THEN 1 ELSE 0 END),
    @sysutc_total = SUM(CASE WHEN LOWER(definition) LIKE '%sysutcdatetime%' THEN 1 ELSE 0 END)
FROM sys.default_constraints dc
JOIN sys.tables t ON dc.parent_object_id = t.object_id
WHERE t.is_ms_shipped = 0;

PRINT '────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT 'V425b END   ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
     + ' (elapsed ' + CAST(@elapsed_ms AS VARCHAR) + ' ms, errors=' + CAST(@errcount AS VARCHAR) + ')';
PRINT '════════════════════════════════════════════════════════════';

SELECT 'V425_FINAL_MITOCONDRIAL' AS k,
       @local_residual AS local_residual,
       @sysutc_total AS sysutc_defaults,
       @errcount AS v425b_errors,
       CASE WHEN @errcount = 0 AND @local_residual = 0 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
