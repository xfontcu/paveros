-- =============================================================================
--  V703 v2 - CRITICAL Security Fix: RLS fail-open (CVSS 9.1) ATÓMICO
--
--  Versión v2 maneja SCHEMABINDING (143 predicates / 29 policies bloquean ALTER):
--    1. Captura predicates actuales en tabla temporal
--    2. DROP todos los predicates referenciando fn
--    3. DROP FUNCTION (ahora libre de dependencias)
--    4. CREATE FUNCTION nueva con cuerpo ESTRICTO (sin IS NULL fail-open
--       company/dept · capa demo graceful preservada)
--    5. RE-ADD todos los predicates idénticos (predicate_definition reutilizado)
--    6. Verify count post = count pre (atómico)
--
--  Bypass Director: security_level >= 7 (lee `security_level` Y `user_security_level`
--  compat dual key con middleware actual + V703 nuevo).
--
--  Author: Opus Concilio 7 expertos firmas (Rol 1/3/10/18/19/38/47)
--  Date: 2026-06-03 v2 (post SCHEMABINDING discovery)
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V703 v2 ATOMICO RLS fail-open fix -----------------------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
DECLARE @predicates_pre INT;
DECLARE @predicates_post INT;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '703' AND success = 1)
BEGIN
    PRINT '   [SKIP] V703 ya aplicada.';
END
ELSE IF OBJECT_ID('dbo.fn_rls_dept_company_demo', 'IF') IS NULL
BEGIN
    PRINT '   [ERROR] Falta fn_rls_dept_company_demo (V670).';
    RAISERROR('V703_REQUIRES_V670', 16, 1);
END
ELSE
BEGIN
    SELECT @predicates_pre = COUNT(*) FROM sys.security_predicates
    WHERE predicate_definition LIKE '%fn_rls_dept_company_demo%' COLLATE Modern_Spanish_CI_AS;
    PRINT '   [INFO] Predicates pre-V703: ' + CAST(@predicates_pre AS NVARCHAR);

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1: captura → DROP 143 predicates → DROP fn → CREATE fn estricta → RE-ADD 143 idénticos';
    END
    ELSE
    BEGIN
        BEGIN TRY
            BEGIN TRANSACTION v703;

            -- 1. CAPTURA predicates actuales en tabla temporal
            IF OBJECT_ID('tempdb..#v703_predicates') IS NOT NULL DROP TABLE #v703_predicates;
            CREATE TABLE #v703_predicates (
                seq                  INT IDENTITY(1,1) PRIMARY KEY,
                policy_schema        SYSNAME,
                policy_name          SYSNAME,
                target_schema        SYSNAME,
                target_table         SYSNAME,
                predicate_type_desc  NVARCHAR(20),
                operation_desc       NVARCHAR(20) NULL,
                predicate_definition NVARCHAR(MAX)
            );

            INSERT INTO #v703_predicates (policy_schema, policy_name, target_schema, target_table, predicate_type_desc, operation_desc, predicate_definition)
            SELECT
                SCHEMA_NAME(sp.schema_id),
                sp.name,
                OBJECT_SCHEMA_NAME(pred.target_object_id),
                OBJECT_NAME(pred.target_object_id),
                pred.predicate_type_desc,
                pred.operation_desc,
                pred.predicate_definition
            FROM sys.security_predicates pred
            JOIN sys.security_policies sp ON sp.object_id = pred.object_id
            WHERE pred.predicate_definition LIKE '%fn_rls_dept_company_demo%' COLLATE Modern_Spanish_CI_AS;

            DECLARE @capt INT = (SELECT COUNT(*) FROM #v703_predicates);
            PRINT '   [OK] Capturados ' + CAST(@capt AS NVARCHAR) + ' predicates en tabla temp';

            -- 2. DROP todos los predicates (dynamic SQL por policy + table + type + op)
            DECLARE @drop_sql NVARCHAR(MAX) = N'';
            SELECT @drop_sql = @drop_sql +
                N'ALTER SECURITY POLICY ' + QUOTENAME(policy_schema) + N'.' + QUOTENAME(policy_name) +
                N' DROP ' + predicate_type_desc + N' PREDICATE ON ' +
                QUOTENAME(target_schema) + N'.' + QUOTENAME(target_table) +
                CASE WHEN operation_desc IS NULL OR predicate_type_desc = N'FILTER' THEN N''
                     ELSE N' ' + operation_desc END +
                N';' + CHAR(10)
            FROM #v703_predicates ORDER BY seq;

            EXEC sp_executesql @drop_sql;
            PRINT '   [OK] DROP ' + CAST(@capt AS NVARCHAR) + ' predicates ejecutado';

            -- 3. DROP FUNCTION (ahora libre)
            EXEC sp_executesql N'DROP FUNCTION dbo.fn_rls_dept_company_demo;';
            PRINT '   [OK] DROP FUNCTION fn_rls_dept_company_demo';

            -- 4. CREATE FUNCTION nueva CUERPO ESTRICTO
            EXEC sp_executesql N'
            CREATE FUNCTION dbo.fn_rls_dept_company_demo(
                @department_id UNIQUEIDENTIFIER,
                @company_id    UNIQUEIDENTIFIER,
                @is_demo_data  BIT
            )
            RETURNS TABLE
            WITH SCHEMABINDING
            AS
            RETURN
                SELECT 1 AS allow
                WHERE
                    -- Capa demo (graceful: IS NULL ok — no es escalation cross-tenant)
                    (@is_demo_data = 0
                     OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N''see_demo_data'')) = N''true''
                     OR SESSION_CONTEXT(N''see_demo_data'') IS NULL)
                AND
                    -- Capa company ESTRICTA (V703 fix CVSS 9.1)
                    (CONVERT(NVARCHAR(36), SESSION_CONTEXT(N''user_company_id_guid''))
                        = CONVERT(NVARCHAR(36), @company_id)
                     OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N''effective_token_level'')) = N''GRUPO''
                     OR ISNULL(CONVERT(INT, SESSION_CONTEXT(N''security_level'')), 0) >= 7
                     OR ISNULL(CONVERT(INT, SESSION_CONTEXT(N''user_security_level'')), 0) >= 7)
                AND
                    -- Capa department ESTRICTA (V703 fix CVSS 9.1)
                    (@department_id IS NULL
                     OR CONVERT(NVARCHAR(36), SESSION_CONTEXT(N''user_department_id_guid''))
                        = CONVERT(NVARCHAR(36), @department_id)
                     OR CONVERT(NVARCHAR(10), SESSION_CONTEXT(N''effective_token_level''))
                        IN (N''EMPRESA'', N''GRUPO'')
                     OR ISNULL(CONVERT(INT, SESSION_CONTEXT(N''security_level'')), 0) >= 7
                     OR ISNULL(CONVERT(INT, SESSION_CONTEXT(N''user_security_level'')), 0) >= 7);';
            PRINT '   [OK] CREATE FUNCTION fn_rls_dept_company_demo (CUERPO ESTRICTO)';

            -- 5. RE-ADD predicates idénticos (strip exterior parens del definition)
            DECLARE @add_sql NVARCHAR(MAX) = N'';
            SELECT @add_sql = @add_sql +
                N'ALTER SECURITY POLICY ' + QUOTENAME(policy_schema) + N'.' + QUOTENAME(policy_name) +
                N' ADD ' + predicate_type_desc + N' PREDICATE ' +
                CASE WHEN LEFT(predicate_definition, 1) = N'(' AND RIGHT(predicate_definition, 1) = N')'
                     THEN SUBSTRING(predicate_definition, 2, LEN(predicate_definition) - 2)
                     ELSE predicate_definition END +
                N' ON ' +
                QUOTENAME(target_schema) + N'.' + QUOTENAME(target_table) +
                CASE WHEN operation_desc IS NULL OR predicate_type_desc = N'FILTER' THEN N''
                     ELSE N' ' + operation_desc END +
                N';' + CHAR(10)
            FROM #v703_predicates ORDER BY seq;

            EXEC sp_executesql @add_sql;
            PRINT '   [OK] RE-ADD ' + CAST(@capt AS NVARCHAR) + ' predicates ejecutado';

            -- 6. Verify count post = pre
            SELECT @predicates_post = COUNT(*) FROM sys.security_predicates
            WHERE predicate_definition LIKE '%fn_rls_dept_company_demo%' COLLATE Modern_Spanish_CI_AS;
            PRINT '   [INFO] Predicates post-V703: ' + CAST(@predicates_post AS NVARCHAR);

            IF @predicates_pre <> @predicates_post
            BEGIN
                PRINT '   [ERROR] Mismatch count pre=' + CAST(@predicates_pre AS NVARCHAR) + ' post=' + CAST(@predicates_post AS NVARCHAR);
                RAISERROR('V703_PREDICATE_COUNT_MISMATCH', 16, 1);
            END

            -- INV nueva
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-RLS-NO-FAIL-OPEN')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-RLS-NO-FAIL-OPEN',
                    @name = N'fn_rls_dept_company_demo sin IS NULL fail-open company/dept',
                    @description = N'V703 fix CVSS 9.1: la fn debe rechazar queries sin SESSION_CONTEXT user_company_id_guid (excepto Director security_level>=7).',
                    @category = 'security',
                    @ers_section = N'SOC2 CC6.1 + IATF §7.5.3 + Sonnet LL Cyber audit',
                    @biblia_reference = N'BIBLIA_SECURITY V703',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT CASE WHEN (SELECT COUNT_BIG(*) FROM sys.sql_modules m WHERE m.object_id = OBJECT_ID(N''dbo.fn_rls_dept_company_demo'') AND m.definition LIKE N''%user_company_id_guid%IS NULL%'') > 0 THEN 1 ELSE 0 END AS violations',
                    @violation_severity = 'critical';
            PRINT '   [OK] INV-RLS-NO-FAIL-OPEN registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('703', 'V703_rls_fail_open_strict_fix.sql', '__V703_v2_ATOMICO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

            DROP TABLE #v703_predicates;
            COMMIT TRANSACTION v703;
            PRINT '   V703 v2 APPLY OK - RLS estricta · ' + CAST(@predicates_post AS NVARCHAR) + ' predicates reconstruidos atómicamente';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION v703;
            IF OBJECT_ID('tempdb..#v703_predicates') IS NOT NULL DROP TABLE #v703_predicates;
            PRINT '   V703 v2 FAILED: ' + ERROR_MESSAGE();
            PRINT '   Línea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO
