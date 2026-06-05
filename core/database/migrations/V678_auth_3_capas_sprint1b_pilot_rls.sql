-- =============================================================================
--  V678 - ADR-043 Auth 3 capas Sprint 1.B - ALTER FILTER PREDICATE dept-aware
--         sobre 6 tablas piloto.
--
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 6 expertos firmas
--  Date: 2026-06-02
--  Status: PROPOSED v4 (post bug-raiz: Opcion C invalida + sqlcmd multilinea bug)
--
--  Bugs raiz documentados en este script (lecciones 2026-06-02):
--   1. CREATE SECURITY POLICY paralela -> INVALIDO (1 policy por tabla)
--      Solucion: ALTER FILTER PREDICATE sobre policy existente.
--   2. EXEC sp_executesql con string N'...' MULTILINEA + ';' interno ->
--      sqlcmd falla parsing.
--      Solucion: cada EXEC sp_executesql en UNA SOLA LINEA.
--   3. RETURN; fuera de SP en batch con GO complejo -> parser confuso.
--      Solucion: IF/ELSE en lugar de IF + RETURN.
--   4. GO dentro de BEGIN TRY/CATCH -> END TRY huerfano.
--      Solucion: un solo batch sin GO interno.
--
--  ============================================================================
--  Estrategia OPCION F (validada): ALTER FILTER PREDICATE
--  ============================================================================
--  Sustituye fn_rls_company_and_demo (2-dim) o fn_rls_filter_by_company_guid
--  (1-dim ai.conversations) por fn_rls_dept_company_demo (4-dim graceful).
--
--  Estado RLS pre-V678 (5 con FILTER 2-dim, ai.conversations 1-dim):
--   - engineering.die_components       fn_rls_company_and_demo
--   - engineering.dies                 fn_rls_company_and_demo
--   - commercial.orders                fn_rls_company_and_demo
--   - maintenance.work_orders          fn_rls_company_and_demo
--   - ai.conversations                 fn_rls_filter_by_company_guid (sin demo)
--   - production.production_orders     fn_rls_company_and_demo
--
--  Estado RLS post-V678 (todas FILTER 4-dim graceful):
--   - 5 con dpto NULL literal o dpto real, is_demo_data columna o literal 0
--
--  ROLLBACK manual documentado al final del script.
--
--  Firma Concilio 6-0 (Rol 1/3/18/19/38/44).
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V678 Sprint 1.B ALTER FILTER PREDICATE 4-dim piloto ------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;  -- CAMBIAR A 1 PARA APPLY REAL.
DECLARE @c BIGINT;
DECLARE @missing INT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

-- Pre-validaciones siempre
IF OBJECT_ID('dbo.fn_rls_dept_company_demo', 'IF') IS NULL
BEGIN
    PRINT '   [ERROR] Falta dbo.fn_rls_dept_company_demo (V670).';
    RAISERROR('V678_REQUIRES_V670', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] dbo.fn_rls_dept_company_demo existe (V670).';

    IF OBJECT_ID('engineering.die_components')      IS NULL SET @missing = @missing + 1;
    IF OBJECT_ID('engineering.dies')                IS NULL SET @missing = @missing + 1;
    IF OBJECT_ID('commercial.orders')               IS NULL SET @missing = @missing + 1;
    IF OBJECT_ID('maintenance.work_orders')         IS NULL SET @missing = @missing + 1;
    IF OBJECT_ID('ai.conversations')                IS NULL SET @missing = @missing + 1;
    IF OBJECT_ID('production.production_orders')    IS NULL SET @missing = @missing + 1;

    IF @missing > 0
    BEGIN
        PRINT '   [ERROR] ' + CAST(@missing AS NVARCHAR) + ' tablas faltan.';
        RAISERROR('V678_MISSING_TABLES', 16, 1);
    END
    ELSE
    BEGIN
        PRINT '   [OK] 6 tablas piloto existen.';
        PRINT '';
        PRINT '   Counts pre-V678 (RLS actual):';
        SELECT @c = COUNT(*) FROM engineering.die_components;  PRINT '      engineering.die_components:        ' + CAST(@c AS NVARCHAR);
        SELECT @c = COUNT(*) FROM engineering.dies;            PRINT '      engineering.dies:                  ' + CAST(@c AS NVARCHAR);
        SELECT @c = COUNT(*) FROM commercial.orders;           PRINT '      commercial.orders:                 ' + CAST(@c AS NVARCHAR);
        SELECT @c = COUNT(*) FROM maintenance.work_orders;     PRINT '      maintenance.work_orders:           ' + CAST(@c AS NVARCHAR);
        SELECT @c = COUNT(*) FROM ai.conversations;            PRINT '      ai.conversations:                  ' + CAST(@c AS NVARCHAR);
        SELECT @c = COUNT(*) FROM production.production_orders;PRINT '      production.production_orders:      ' + CAST(@c AS NVARCHAR);

        IF @apply = 0
        BEGIN
            PRINT '';
            PRINT '   [DRY-RUN] Si @apply=1 se ejecutan 6 ALTER FILTER PREDICATE.';
            PRINT '   [DRY-RUN] Counts post-apply deben coincidir pre-apply (fn graceful).';
        END
        ELSE
        BEGIN
            PRINT '';
            PRINT '   [APPLY] Sustituyendo FILTER por fn_rls_dept_company_demo (4-dim graceful)...';

            BEGIN TRY
                BEGIN TRANSACTION sprint1b_apply;

                EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_die_components ALTER FILTER PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.die_components;';
                PRINT '   [OK] sp_rls_engineering_die_components';

                EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_dies ALTER FILTER PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.dies;';
                PRINT '   [OK] sp_rls_engineering_dies';

                EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_commercial_orders ALTER FILTER PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON commercial.orders;';
                PRINT '   [OK] sp_rls_commercial_orders';

                EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_maintenance_work_orders ALTER FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.work_orders;';
                PRINT '   [OK] sp_rls_maintenance_work_orders';

                EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_ai_conversations ALTER FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, CAST(0 AS BIT)) ON ai.conversations;';
                PRINT '   [OK] sp_rls_ai_conversations (demo=0 literal)';

                EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_production_production_orders ALTER FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON production.production_orders;';
                PRINT '   [OK] sp_rls_production_production_orders';

                PRINT '';
                PRINT '   Counts post-V678 (deben coincidir pre-apply, fn graceful):';
                SELECT @c = COUNT(*) FROM engineering.die_components;  PRINT '      engineering.die_components:        ' + CAST(@c AS NVARCHAR);
                SELECT @c = COUNT(*) FROM engineering.dies;            PRINT '      engineering.dies:                  ' + CAST(@c AS NVARCHAR);
                SELECT @c = COUNT(*) FROM commercial.orders;           PRINT '      commercial.orders:                 ' + CAST(@c AS NVARCHAR);
                SELECT @c = COUNT(*) FROM maintenance.work_orders;     PRINT '      maintenance.work_orders:           ' + CAST(@c AS NVARCHAR);
                SELECT @c = COUNT(*) FROM ai.conversations;            PRINT '      ai.conversations:                  ' + CAST(@c AS NVARCHAR);
                SELECT @c = COUNT(*) FROM production.production_orders;PRINT '      production.production_orders:      ' + CAST(@c AS NVARCHAR);

                IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AUTH-DEPT-PILOT-FILTER-4DIM')
                    EXEC dbo.sp_upsert_invariant
                        @code = 'INV-AUTH-DEPT-PILOT-FILTER-4DIM',
                        @name = N'6 FILTER PREDICATE 4-dim dept-aware sobre tablas piloto',
                        @description = N'V678 sustituye FILTER 2-dim por fn_rls_dept_company_demo 4-dim graceful en 6 policies piloto.',
                        @category = 'security',
                        @ers_section = N'ADR-043 Sprint 1.B + V678',
                        @biblia_reference = N'BIBLIA_SECURITY auth 3 capas',
                        @enforcement_mechanism = N'check_query',
                        @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM sys.security_predicates p JOIN sys.security_policies sp ON sp.object_id = p.object_id WHERE sp.name IN (N''sp_rls_engineering_die_components'', N''sp_rls_engineering_dies'', N''sp_rls_commercial_orders'', N''sp_rls_maintenance_work_orders'', N''sp_rls_ai_conversations'', N''sp_rls_production_production_orders'') AND p.predicate_type = 0 AND p.predicate_definition NOT LIKE N''%fn_rls_dept_company_demo%''',
                        @violation_severity = 'high';
                PRINT '   [OK] INV-AUTH-DEPT-PILOT-FILTER-4DIM registrada';

                INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
                VALUES ('678', 'V678_auth_3_capas_sprint1b_pilot_rls.sql', '__V678_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
                PRINT '   [OK] migration_history V678 insertada';

                COMMIT TRANSACTION sprint1b_apply;

                PRINT '';
                PRINT '   ============================================================';
                PRINT '   V678 APPLY OK - FILTER 4-dim activo sobre 6 tablas piloto';
                PRINT '   ============================================================';
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION sprint1b_apply;
                PRINT '   V678 APPLY FAILED - rollback ejecutado';
                PRINT '   Error: ' + ERROR_MESSAGE();
                PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
                THROW;
            END CATCH
        END
    END
END
GO

-- =============================================================================
-- ROLLBACK manual (cuando sea necesario):
-- =============================================================================
--  EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_die_components ALTER FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON engineering.die_components;';
--  EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_dies ALTER FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON engineering.dies;';
--  EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_commercial_orders ALTER FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON commercial.orders;';
--  EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_maintenance_work_orders ALTER FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON maintenance.work_orders;';
--  EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_ai_conversations ALTER FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON ai.conversations;';
--  EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_production_production_orders ALTER FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON production.production_orders;';
--  DELETE FROM dbo.migration_history WHERE version = '678';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-AUTH-DEPT-PILOT-FILTER-4DIM';
-- =============================================================================
