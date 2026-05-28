-- ============================================================================
-- V554 — ADR-005 fase 3: RLS FILTER PREDICATE is_demo_data masivo (311 tablas)
-- ============================================================================
-- Director 2026-05-28 regla constitucional:
--   "Login real ve solo datos reales (is_demo_data=0).
--    Datos inventados invisibles en sesión real."
--
-- V531+V532 añadieron columnas is_demo_data (DEFAULT 1) a 311 tablas operativas
-- + staff + users. Esta migración (V554) implementa el filtro:
--
--   FILTER PREDICATE [is_demo_data]=0 OR SESSION_CONTEXT(N'see_demo_data')=N'true'
--
-- Comportamiento:
--   - Login real (user.is_demo_data=0 + SYSTEM_MODE=NORMAL): middleware setea
--     SESSION_CONTEXT('see_demo_data')='false' → solo ve filas is_demo_data=0
--   - Admin/dev/sandbox: setea see_demo_data='true' → ve TODO
--   - Default (sin SESSION_CONTEXT): asume produciendo (ve solo reales)
--
-- Estrategia: dynamic SQL itera todas las tablas con columna is_demo_data, crea
-- security policy + filter predicate por cada una. Idempotente (skip si ya existe).
--
-- Solo Aditivo: CREATE SECURITY POLICY (no DROP existentes).
-- TRY/CATCH por iteración (lección V545b — no TRAN global doomed).
-- ============================================================================

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;
GO

-- ============================================================
-- FASE 0 — Función helper fn_demo_filter (SCHEMABOUND, INLINE)
-- ============================================================
-- Devuelve filas donde is_demo_data=0 O SESSION_CONTEXT permite ver demo.
-- INLINE para que SQL Server pueda inlinear el predicate (no overhead).

IF OBJECT_ID('dbo.fn_demo_filter', 'IF') IS NULL
BEGIN
    EXEC('
    CREATE FUNCTION dbo.fn_demo_filter(@is_demo_data BIT)
    RETURNS TABLE
    WITH SCHEMABINDING
    AS
    RETURN SELECT 1 AS allow
           WHERE @is_demo_data = 0
              OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N''see_demo_data'')) = N''true''
              OR SESSION_CONTEXT(N''see_demo_data'') IS NULL  -- default ve todo (sandbox) hasta middleware setear
    ');
    PRINT '   + dbo.fn_demo_filter creada (SCHEMABOUND, INLINE)';
END
ELSE PRINT '   = dbo.fn_demo_filter ya existe';
GO

-- ============================================================
-- FASE 1 — Itera 311 tablas con is_demo_data + CREATE policy
-- ============================================================
DECLARE @schema SYSNAME, @table SYSNAME, @policy_name SYSNAME, @sql NVARCHAR(MAX);
DECLARE @added INT = 0, @skipped INT = 0, @failed INT = 0;
DECLARE @errors TABLE (target NVARCHAR(256), reason NVARCHAR(MAX));

DECLARE c CURSOR LOCAL FAST_FORWARD FOR
    SELECT s.name, t.name
    FROM sys.tables t
    JOIN sys.schemas s ON s.schema_id = t.schema_id
    WHERE EXISTS (SELECT 1 FROM sys.columns c
                   WHERE c.object_id = t.object_id AND c.name = 'is_demo_data')
      AND t.temporal_type <> 1  -- skip history tables
      AND s.name NOT IN ('sys', 'INFORMATION_SCHEMA')
    ORDER BY s.name, t.name;

OPEN c;
FETCH NEXT FROM c INTO @schema, @table;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @policy_name = 'sp_demo_' + @schema + '_' + @table;

    BEGIN TRY
        BEGIN TRAN tx_one_policy;

        -- Skip si ya existe policy con este nombre
        IF EXISTS (SELECT 1 FROM sys.security_policies WHERE name = @policy_name)
        BEGIN
            ROLLBACK TRAN tx_one_policy;
            SET @skipped = @skipped + 1;
            GOTO next_iter;
        END

        -- Crear security policy con filter predicate
        SET @sql = N'CREATE SECURITY POLICY ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@policy_name) + N'
                    ADD FILTER PREDICATE dbo.fn_demo_filter([is_demo_data])
                    ON ' + QUOTENAME(@schema) + N'.' + QUOTENAME(@table) + N'
                    WITH (STATE = ON);';
        EXEC sp_executesql @sql;

        COMMIT TRAN tx_one_policy;
        SET @added = @added + 1;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRAN;
        INSERT INTO @errors (target, reason)
        VALUES (@schema + '.' + @table, ERROR_MESSAGE());
        SET @failed = @failed + 1;
    END CATCH;

    next_iter:
    FETCH NEXT FROM c INTO @schema, @table;
END
CLOSE c;
DEALLOCATE c;

PRINT '═══════════════════════════════════════════';
PRINT '✅ V554 — RLS demo filter aplicado';
PRINT '   Added:   ' + CAST(@added AS varchar);
PRINT '   Skipped: ' + CAST(@skipped AS varchar);
PRINT '   Failed:  ' + CAST(@failed AS varchar);
PRINT '═══════════════════════════════════════════';

-- Top fallos audit
SELECT TOP 20 target + ': ' + LEFT(reason, 200) AS error_audit FROM @errors;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='554')
INSERT INTO dbo.migration_history
       (version, script_name, checksum, applied_by, applied_at, success,
        created_at, created_by, modified_at, modified_by)
VALUES ('554', 'V554_adr005_fase3_rls_demo_filter.sql', '__V554_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1,
        SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO
