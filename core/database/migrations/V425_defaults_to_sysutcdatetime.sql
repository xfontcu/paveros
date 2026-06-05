-- =============================================================================
-- V425 — Defaults GETDATE/SYSDATETIME/GETUTCDATE → SYSUTCDATETIME masivo
-- =============================================================================
-- Forense P0-12. Pre-flight mitocondrial:
--   - 79 defaults GETDATE() (local, deprecated)
--   - 501 defaults SYSDATETIME() (local moderno)
--   - 88 defaults GETUTCDATE() (UTC deprecated)
--   - Total a migrar: 668 defaults
--   - 906 ya en SYSUTCDATETIME() — target (no se tocan)
--   - 3 computed cols + 36 views + 38 procs + 7 triggers con GETDATE → V425b separada
--
-- IATF 7.5.3.2 + GDPR 32: timestamps en UTC para trazabilidad cross-DST.
-- Cero parches: migración real, no comentario "TODO".
--
-- IDEMPOTENTE: detecta y regenera solo defaults locales/deprecated.
-- Cero datos afectados (default solo aplica a INSERTs futuros).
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
DECLARE @addcount INT = 0;
DECLARE @skipcount INT = 0;
DECLARE @log NVARCHAR(MAX) = N'';

PRINT '════════════════════════════════════════════════════════════';
PRINT 'V425 START ' + CONVERT(VARCHAR(30), @start, 121);
PRINT 'Target: defaults GETDATE/SYSDATETIME/GETUTCDATE → SYSUTCDATETIME';
PRINT '════════════════════════════════════════════════════════════';

-- ─── PRE-FLIGHT INVENTARIO ──────────────────────────────────────────────────
DECLARE @pre_gd INT, @pre_sysdt INT, @pre_getutc INT, @pre_sysutc INT;
SELECT
    @pre_gd = SUM(CASE WHEN LOWER(definition) LIKE '%getdate%' AND LOWER(definition) NOT LIKE '%utcdate%' THEN 1 ELSE 0 END),
    @pre_sysdt = SUM(CASE WHEN LOWER(definition) LIKE '%sysdatetime%' AND LOWER(definition) NOT LIKE '%utc%' THEN 1 ELSE 0 END),
    @pre_getutc = SUM(CASE WHEN LOWER(definition) LIKE '%getutcdate%' THEN 1 ELSE 0 END),
    @pre_sysutc = SUM(CASE WHEN LOWER(definition) LIKE '%sysutcdatetime%' THEN 1 ELSE 0 END)
FROM sys.default_constraints;

PRINT 'PRE  → GETDATE=' + CAST(@pre_gd AS VARCHAR) + ' | SYSDATETIME=' + CAST(@pre_sysdt AS VARCHAR)
     + ' | GETUTCDATE=' + CAST(@pre_getutc AS VARCHAR) + ' | SYSUTCDATETIME=' + CAST(@pre_sysutc AS VARCHAR);

-- ─── PROCESS: por cada constraint local/deprecated, DROP + CREATE con SYSUTC ─

DECLARE @dc_name SYSNAME, @schema SYSNAME, @table SYSNAME, @column SYSNAME, @def NVARCHAR(MAX);
DECLARE @sql NVARCHAR(MAX);

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT dc.name AS dc_name,
           SCHEMA_NAME(t.schema_id) AS schema_name,
           t.name AS table_name,
           c.name AS column_name,
           dc.definition AS def
    FROM sys.default_constraints dc
    JOIN sys.tables t ON dc.parent_object_id = t.object_id
    JOIN sys.columns c ON c.object_id = dc.parent_object_id AND c.column_id = dc.parent_column_id
    WHERE t.is_ms_shipped = 0
      AND (
          (LOWER(dc.definition) LIKE '%getdate%' AND LOWER(dc.definition) NOT LIKE '%utcdate%')
          OR (LOWER(dc.definition) LIKE '%sysdatetime%' AND LOWER(dc.definition) NOT LIKE '%utc%')
          OR LOWER(dc.definition) LIKE '%getutcdate%'
      );

OPEN c;
FETCH NEXT FROM c INTO @dc_name, @schema, @table, @column, @def;

WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        -- DROP constraint actual
        SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table)
                 + N' DROP CONSTRAINT ' + QUOTENAME(@dc_name) + N';';
        EXEC sp_executesql @sql;

        -- CREATE constraint nuevo con SYSUTCDATETIME()
        SET @sql = N'ALTER TABLE ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table)
                 + N' ADD CONSTRAINT ' + QUOTENAME(@dc_name)
                 + N' DEFAULT (SYSUTCDATETIME()) FOR ' + QUOTENAME(@column) + N';';
        EXEC sp_executesql @sql;

        SET @addcount += 1;
    END TRY
    BEGIN CATCH
        SET @errcount += 1;
        IF LEN(@log) < 1500
            SET @log += N'[' + @schema + '.' + @table + '.' + @column + ']: ' + ERROR_MESSAGE() + NCHAR(10);
    END CATCH;

    FETCH NEXT FROM c INTO @dc_name, @schema, @table, @column, @def;
END
CLOSE c; DEALLOCATE c;

PRINT '  [~] ' + CAST(@addcount AS VARCHAR) + ' defaults regenerados → SYSUTCDATETIME()';
IF @errcount > 0
    PRINT '  [ERR] ' + CAST(@errcount AS VARCHAR) + ' errores: ' + LEFT(@log, 500);

-- ─── POST-FLIGHT INVENTARIO ─────────────────────────────────────────────────
DECLARE @post_gd INT, @post_sysdt INT, @post_getutc INT, @post_sysutc INT;
SELECT
    @post_gd = SUM(CASE WHEN LOWER(definition) LIKE '%getdate%' AND LOWER(definition) NOT LIKE '%utcdate%' THEN 1 ELSE 0 END),
    @post_sysdt = SUM(CASE WHEN LOWER(definition) LIKE '%sysdatetime%' AND LOWER(definition) NOT LIKE '%utc%' THEN 1 ELSE 0 END),
    @post_getutc = SUM(CASE WHEN LOWER(definition) LIKE '%getutcdate%' THEN 1 ELSE 0 END),
    @post_sysutc = SUM(CASE WHEN LOWER(definition) LIKE '%sysutcdatetime%' THEN 1 ELSE 0 END)
FROM sys.default_constraints;

PRINT 'POST → GETDATE=' + CAST(@post_gd AS VARCHAR) + ' | SYSDATETIME=' + CAST(@post_sysdt AS VARCHAR)
     + ' | GETUTCDATE=' + CAST(@post_getutc AS VARCHAR) + ' | SYSUTCDATETIME=' + CAST(@post_sysutc AS VARCHAR);

-- ─── INVARIANTE INV-NO-LOCAL-TIME-DEFAULT ───────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-NO-LOCAL-DEF')
BEGIN
    INSERT INTO dbo.business_invariants
        (code, name, description, category, ers_section, biblia_reference,
         enforcement_mechanism, verification_query, violation_severity, is_active)
    VALUES
        ('INV-NO-LOCAL-DEF',
         N'Default constraints sin GETDATE/SYSDATETIME/GETUTCDATE local',
         N'IATF 7.5.3.2 + GDPR 32: timestamps en UTC para trazabilidad cross-DST. V425 migró 668 defaults locales → SYSUTCDATETIME. Reaparición=regresión.',
         'compliance',
         'ADR-008.2 + IATF 7.5.3.2',
         N'Forense FORENSE-1 (2026-05-24) — P0-12',
         N'sp_check_all_invariants nightly',
         N'SELECT COUNT(*) AS violations FROM sys.default_constraints dc JOIN sys.tables t ON dc.parent_object_id=t.object_id WHERE t.is_ms_shipped=0 AND ((LOWER(dc.definition) LIKE ''%getdate%'' AND LOWER(dc.definition) NOT LIKE ''%utcdate%'') OR (LOWER(dc.definition) LIKE ''%sysdatetime%'' AND LOWER(dc.definition) NOT LIKE ''%utc%'') OR LOWER(dc.definition) LIKE ''%getutcdate%'')',
         'HIGH', 1);
    PRINT '  [+] INV-NO-LOCAL-DEF creado';
END
ELSE PRINT '  [=] INV-NO-LOCAL-DEF ya existía';

-- ─── REGISTRO migration_history ──────────────────────────────────────────────
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '425')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success, error_message)
    VALUES
        ('425', 'V425_defaults_to_sysutcdatetime.sql', 'sha256:pending',
         SUSER_SNAME(), SYSDATETIME(),
         CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
         NULLIF(@log, ''));
    PRINT '  [+] migration_history V425 registrado';
END
ELSE
BEGIN
    UPDATE dbo.migration_history
       SET success = CASE WHEN @errcount = 0 THEN 1 ELSE 0 END,
           error_message = NULLIF(@log, ''),
           modified_at = SYSUTCDATETIME(), applied_at = SYSDATETIME()
     WHERE version = '425';
    PRINT '  [~] migration_history V425 actualizado';
END

PRINT '────────────────────────────────────────────────────────────';
DECLARE @elapsed_ms INT = DATEDIFF(MILLISECOND, @start, SYSUTCDATETIME());
PRINT 'V425 END    ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 121)
     + ' (elapsed ' + CAST(@elapsed_ms AS VARCHAR) + ' ms)';
PRINT '════════════════════════════════════════════════════════════';

-- ─── VERIFICACIÓN POST MITOCONDRIAL ─────────────────────────────────────────
SELECT 'V425_MITOCONDRIAL' AS k,
       @pre_gd + @pre_sysdt + @pre_getutc AS pre_local_total,
       @post_gd + @post_sysdt + @post_getutc AS post_local_residual,
       @addcount AS regenerated,
       @errcount AS errors,
       (@post_sysutc - @pre_sysutc) AS sysutc_delta,
       CASE WHEN @errcount = 0 AND (@post_gd + @post_sysdt + @post_getutc) = 0 THEN 'PASS' ELSE 'FAIL' END AS verdict;
GO
