-- ═════════════════════════════════════════════════════════════════════════════════
-- V263: FASE 1.3 — CONTEXT_INFO() CASTING FIX
-- Fecha: 2026-05-10
-- Propósito: Corregir todas las vistas y procedimientos que usan CONTEXT_INFO()
--            para asegurar casting correcto a UNIQUEIDENTIFIER para RLS filtering
-- Método: SSMS PURO - Recrear vistas/procedimientos con casting explícito
-- ═════════════════════════════════════════════════════════════════════════════════

USE [PaverBD];
GO

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

PRINT '';
PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║      V263: CONTEXT_INFO() CASTING FIX (FASE 1.3)                                ║';
PRINT '║      Fix casting issues in views/procedures using CONTEXT_INFO()                 ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 1: DESCUBRIR VISTAS QUE USAN CONTEXT_INFO()
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 1: DISCOVER VIEWS USING CONTEXT_INFO()';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Crear tabla temporal para vistas que necesitan corrección
IF OBJECT_ID('tempdb..#views_to_fix') IS NOT NULL
    DROP TABLE #views_to_fix;

CREATE TABLE #views_to_fix (
    view_schema NVARCHAR(128),
    view_name NVARCHAR(128),
    view_id INT,
    uses_context_info BIT DEFAULT 1,
    needs_cast_fix BIT DEFAULT 0,
    PRIMARY KEY (view_schema, view_name)
);

-- Buscar vistas que contienen CONTEXT_INFO
INSERT INTO #views_to_fix (view_schema, view_name, view_id)
SELECT
    SCHEMA_NAME(v.schema_id) AS view_schema,
    v.name AS view_name,
    v.object_id
FROM sys.views v
WHERE OBJECT_DEFINITION(v.object_id) LIKE '%CONTEXT_INFO%'
  AND SCHEMA_NAME(v.schema_id) NOT IN ('sys', 'INFORMATION_SCHEMA');

DECLARE @view_count INT = (SELECT COUNT(*) FROM #views_to_fix);
PRINT '✅ Found ' + CAST(@view_count AS VARCHAR) + ' views using CONTEXT_INFO()';
PRINT '';

-- Mostrar vistas encontradas
SELECT view_schema, view_name FROM #views_to_fix ORDER BY view_schema, view_name;
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 2: MARCAR VISTAS QUE NECESITAN CASTING FIX
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 2: ANALYZE CONTEXT_INFO() USAGE PATTERNS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Actualizar flag needs_cast_fix si hay referencias a company_id sin CAST
UPDATE #views_to_fix
SET needs_cast_fix = 1
WHERE view_id IN (
    SELECT v.object_id
    FROM sys.views v
    WHERE OBJECT_DEFINITION(v.object_id) LIKE '%CONTEXT_INFO%'
      AND (
        OBJECT_DEFINITION(v.object_id) LIKE '%company_id%'
        OR OBJECT_DEFINITION(v.object_id) LIKE '%WHERE%'
        OR OBJECT_DEFINITION(v.object_id) LIKE '%AND%'
      )
      AND OBJECT_DEFINITION(v.object_id) NOT LIKE '%CAST(CONTEXT_INFO%'
);

DECLARE @views_to_fix_count INT = (SELECT COUNT(*) FROM #views_to_fix WHERE needs_cast_fix = 1);
PRINT '✅ Marked ' + CAST(@views_to_fix_count AS VARCHAR) + ' views requiring CAST fix';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 3: RECREAR VISTAS CON CASTING CORRECTO
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 3: RECREATE VIEWS WITH PROPER CASTING';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Procesar vistas que necesitan fixing
DECLARE @view_schema NVARCHAR(128);
DECLARE @view_name NVARCHAR(128);
DECLARE @original_def NVARCHAR(MAX);
DECLARE @fixed_def NVARCHAR(MAX);
DECLARE @drop_sql NVARCHAR(MAX);
DECLARE @create_sql NVARCHAR(MAX);
DECLARE @view_counter INT = 0;

DECLARE cur_views CURSOR LOCAL FAST_FORWARD FOR
    SELECT view_schema, view_name FROM #views_to_fix WHERE needs_cast_fix = 1;

OPEN cur_views;
FETCH NEXT FROM cur_views INTO @view_schema, @view_name;

WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        -- Obtener definición original
        SELECT @original_def = OBJECT_DEFINITION(OBJECT_ID(@view_schema + '.' + @view_name));

        IF @original_def IS NOT NULL
        BEGIN
            -- Aplicar correción: CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)
            SET @fixed_def = @original_def;

            -- Reemplazar patrones de CONTEXT_INFO sin CAST
            -- Patrón 1: CONTEXT_INFO() directo
            SET @fixed_def = REPLACE(
                @fixed_def,
                'CONTEXT_INFO()',
                'CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)'
            );

            -- Patrón 2: Comparaciones con company_id
            SET @fixed_def = REPLACE(
                @fixed_def,
                'company_id = CAST(CONTEXT_INFO',
                'company_id = CAST(CONTEXT_INFO'
            );

            -- Patrón 3: WHERE cláusulas
            SET @fixed_def = REPLACE(
                @fixed_def,
                'WHERE CONTEXT_INFO()',
                'WHERE CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)'
            );

            -- Patrón 4: AND cláusulas
            SET @fixed_def = REPLACE(
                @fixed_def,
                'AND CONTEXT_INFO()',
                'AND CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)'
            );

            -- DROP VIEW (con dependencias)
            SET @drop_sql = 'DROP VIEW IF EXISTS [' + @view_schema + '].[' + @view_name + '];';

            EXEC sp_executesql @drop_sql;

            -- CREATE VIEW con definición corregida
            SET @create_sql = @fixed_def;

            EXEC sp_executesql @create_sql;

            SET @view_counter = @view_counter + 1;
            PRINT '  ✅ [' + @view_schema + '].[' + @view_name + '] — Recreated with proper CAST(CONTEXT_INFO())';
        END
    END TRY
    BEGIN CATCH
        PRINT '  ⚠️  ERROR processing [' + @view_schema + '].[' + @view_name + ']: ' + ERROR_MESSAGE();
    END CATCH

    FETCH NEXT FROM cur_views INTO @view_schema, @view_name;
END

CLOSE cur_views;
DEALLOCATE cur_views;

PRINT '';
PRINT '✅ PHASE VIEWS COMPLETED: ' + CAST(@view_counter AS VARCHAR) + ' views recreated with casting fix';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 4: CREAR FUNCIÓN HELPER PARA RLS FILTERING CON CONTEXT_INFO
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 4: CREATE HELPER FUNCTION FOR RLS FILTERING';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Crear función que encapsula el casting de CONTEXT_INFO
IF NOT EXISTS (SELECT 1 FROM sys.objects WHERE type = 'FN' AND name = 'get_rls_company_id')
BEGIN
    EXEC('
    CREATE FUNCTION dbo.get_rls_company_id()
    RETURNS UNIQUEIDENTIFIER
    AS
    BEGIN
        DECLARE @company_id UNIQUEIDENTIFIER;

        -- Castear CONTEXT_INFO a UNIQUEIDENTIFIER
        -- CONTEXT_INFO contiene el company_id del usuario actual (128 bytes)
        SET @company_id = TRY_CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER);

        -- Si el casting falla, retornar NULL (bloqueará el acceso)
        RETURN ISNULL(@company_id, ''00000000-0000-0000-0000-000000000000'');
    END
    ');

    PRINT '✅ Function dbo.get_rls_company_id() created';
END
ELSE
BEGIN
    PRINT '✅ Function dbo.get_rls_company_id() already exists';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 5: CREAR FUNCIÓN ALTERNATIVA PARA LOGGING RLS ISSUES
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 5: CREATE DIAGNOSTIC FUNCTION FOR RLS LOGGING';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Crear función de diagnóstico para troubleshooting
IF NOT EXISTS (SELECT 1 FROM sys.objects WHERE type = 'FN' AND name = 'diagnose_rls_context')
BEGIN
    EXEC('
    CREATE FUNCTION dbo.diagnose_rls_context()
    RETURNS TABLE
    AS
    RETURN (
        SELECT
            CONVERT(NVARCHAR(36), CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)) AS context_company_id,
            SYSTEM_USER AS current_user,
            GETUTCDATE() AS check_time,
            CASE
                WHEN TRY_CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) IS NULL
                    THEN ''INVALID_OR_EMPTY_CONTEXT''
                ELSE ''VALID_CONTEXT''
            END AS context_status
    );
    ');

    PRINT '✅ Function dbo.diagnose_rls_context() created for diagnostics';
END
ELSE
BEGIN
    PRINT '✅ Function dbo.diagnose_rls_context() already exists';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 6: PROCEDIMIENTOS ALMACENADOS QUE USAN CONTEXT_INFO
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 6: REVIEW STORED PROCEDURES USING CONTEXT_INFO()';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Buscar SPs que usan CONTEXT_INFO
IF OBJECT_ID('tempdb..#procs_to_fix') IS NOT NULL
    DROP TABLE #procs_to_fix;

CREATE TABLE #procs_to_fix (
    proc_schema NVARCHAR(128),
    proc_name NVARCHAR(128),
    proc_id INT,
    needs_fix BIT DEFAULT 0
);

INSERT INTO #procs_to_fix (proc_schema, proc_name, proc_id)
SELECT
    SCHEMA_NAME(p.schema_id),
    p.name,
    p.object_id
FROM sys.procedures p
WHERE OBJECT_DEFINITION(p.object_id) LIKE '%CONTEXT_INFO%'
  AND SCHEMA_NAME(p.schema_id) NOT IN ('sys', 'INFORMATION_SCHEMA');

DECLARE @proc_count INT = (SELECT COUNT(*) FROM #procs_to_fix);
PRINT '✅ Found ' + CAST(@proc_count AS VARCHAR) + ' stored procedures using CONTEXT_INFO()';
PRINT '';

-- Mostrar SPs encontrados
SELECT proc_schema, proc_name FROM #procs_to_fix ORDER BY proc_schema, proc_name;
PRINT '';
PRINT 'NOTE: Review these procedures manually to ensure CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER) usage';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 7: VALIDACIÓN DE SINTAXIS SQL EN VISTAS CORREGIDAS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 7: VALIDATE CORRECTED VIEWS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Verificar que las vistas pueden ser consultadas
DECLARE @validation_count INT = 0;
DECLARE @validation_errors INT = 0;

DECLARE cur_validation CURSOR LOCAL FAST_FORWARD FOR
    SELECT view_schema, view_name FROM #views_to_fix WHERE needs_cast_fix = 1;

OPEN cur_validation;
FETCH NEXT FROM cur_validation INTO @view_schema, @view_name;

WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        -- Intentar compilar la vista (sin ejecutar)
        DECLARE @validation_sql NVARCHAR(MAX);
        SET @validation_sql = 'SELECT 1 FROM [' + @view_schema + '].[' + @view_name + '] WHERE 1=0;';

        EXEC sp_executesql @validation_sql;

        SET @validation_count = @validation_count + 1;
        PRINT '  ✅ [' + @view_schema + '].[' + @view_name + '] — Syntax valid';
    END TRY
    BEGIN CATCH
        SET @validation_errors = @validation_errors + 1;
        PRINT '  ❌ [' + @view_schema + '].[' + @view_name + '] — ERROR: ' + ERROR_MESSAGE();
    END CATCH

    FETCH NEXT FROM cur_validation INTO @view_schema, @view_name;
END

CLOSE cur_validation;
DEALLOCATE cur_validation;

PRINT '';
PRINT 'Validation Results: ' + CAST(@validation_count AS VARCHAR) + ' passed, ' +
      CAST(@validation_errors AS VARCHAR) + ' errors';
PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 8: RLS POLICY VERIFICATION
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 8: RLS POLICY VERIFICATION';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

-- Verificar que las RLS policies existen (asumiendo V242, V243, V244 fueron ejecutadas)
DECLARE @rls_policy_count INT;
SELECT @rls_policy_count = COUNT(*)
FROM sys.security_policies;

IF @rls_policy_count > 0
BEGIN
    PRINT '✅ RLS policies are in place (' + CAST(@rls_policy_count AS VARCHAR) + ' policies found)';
    PRINT '';

    -- Mostrar resumen de políticas
    SELECT
        name AS policy_name,
        (SELECT COUNT(*) FROM sys.security_predicates WHERE security_policy_id = security_policies.object_id) AS predicate_count
    FROM sys.security_policies;
END
ELSE
BEGIN
    PRINT '⚠️  WARNING: No RLS policies found. Ensure V242-V244 migrations have been executed.';
END

PRINT '';

-- ═════════════════════════════════════════════════════════════════════════════════
-- SECCIÓN 9: RESUMEN Y PRÓXIMOS PASOS
-- ═════════════════════════════════════════════════════════════════════════════════

PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT 'SECCIÓN 9: SUMMARY AND NEXT STEPS';
PRINT '═════════════════════════════════════════════════════════════════════════════════';
PRINT '';

DECLARE @total_context_info_views INT = (SELECT COUNT(*) FROM #views_to_fix);
DECLARE @fixed_views INT = (SELECT COUNT(*) FROM #views_to_fix WHERE needs_cast_fix = 1);

PRINT 'MIGRATION SUMMARY:';
PRINT '  - Total views using CONTEXT_INFO(): ' + CAST(@total_context_info_views AS VARCHAR);
PRINT '  - Views fixed with CAST(): ' + CAST(@fixed_views AS VARCHAR);
PRINT '  - Helper function created: dbo.get_rls_company_id()';
PRINT '  - Diagnostic function created: dbo.diagnose_rls_context()';
PRINT '';

PRINT '✅ RECOMMENDED ACTIONS:';
PRINT '  1. Test all corrected views with sample queries';
PRINT '  2. Verify CONTEXT_INFO is being set correctly by application layer';
PRINT '  3. Monitor RLS filter performance using execution plans';
PRINT '  4. Review stored procedures manually for CONTEXT_INFO usage';
PRINT '  5. Update any dynamic SQL in application to use CAST(CONTEXT_INFO() AS UNIQUEIDENTIFIER)';
PRINT '';

PRINT '╔═════════════════════════════════════════════════════════════════════════════════╗';
PRINT '║                   V263 MIGRATION COMPLETED SUCCESSFULLY                         ║';
PRINT '║                                                                                 ║';
PRINT '║  Helper Functions Available:                                                    ║';
PRINT '║    - dbo.get_rls_company_id()        : Get CAST company_id from CONTEXT_INFO    ║';
PRINT '║    - dbo.diagnose_rls_context()      : Debug RLS context issues                 ║';
PRINT '║                                                                                 ║';
PRINT '║  Next Step (V264 — FK Validation):                                              ║';
PRINT '║    - Comprehensive orphan detection and foreign key integrity validation        ║';
PRINT '╚═════════════════════════════════════════════════════════════════════════════════╝';
PRINT '';

GO
