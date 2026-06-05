-- =============================================================================
--  V679 - ADR-043 Auth 3 capas Sprint 1.C - ALTER BLOCK PREDICATE dept-aware
--         sobre las 6 mismas policies piloto V678.
--
--  PRE-REQUISITO: V678 aplicada (FILTER 4-dim ya activo).
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 6 expertos firmas
--  Date: 2026-06-02
--  Status: PROPOSED v2 (mismo bug-raiz pattern V678)
--
--  Estado pre-V679: 24 BLOCK PREDICATE en 6 policies, todas usan
--                   fn_rls_filter_by_company_guid(company_id) [1-dim].
--  Estado post-V679: 24 BLOCK PREDICATE actualizados a
--                    fn_rls_dept_company_demo(<dept>, company_id, <demo>) [4-dim].
--
--  4 ops por tabla: AFTER INSERT, AFTER UPDATE, BEFORE UPDATE, BEFORE DELETE.
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V679 Sprint 1.C ALTER BLOCK PREDICATE 4-dim piloto --------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '678' AND success = 1)
BEGIN
    PRINT '   [ERROR] V678 NO esta aplicada. V679 requiere V678.';
    RAISERROR('V679_REQUIRES_V678', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] V678 aplicada. Procediendo.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se ejecutan 24 ALTER BLOCK PREDICATE (4 ops x 6 tablas).';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Actualizando 24 BLOCK PREDICATE a 4-dim...';

        BEGIN TRY
            BEGIN TRANSACTION sprint1c_apply;

            -- engineering.die_components (sin dept)
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_die_components ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.die_components AFTER INSERT;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_die_components ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.die_components AFTER UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_die_components ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.die_components BEFORE UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_die_components ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.die_components BEFORE DELETE;';
            PRINT '   [OK] BLOCK x4 sp_rls_engineering_die_components';

            -- engineering.dies (sin dept)
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_dies ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.dies AFTER INSERT;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_dies ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.dies AFTER UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_dies ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.dies BEFORE UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_engineering_dies ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON engineering.dies BEFORE DELETE;';
            PRINT '   [OK] BLOCK x4 sp_rls_engineering_dies';

            -- commercial.orders (sin dept)
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_commercial_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON commercial.orders AFTER INSERT;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_commercial_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON commercial.orders AFTER UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_commercial_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON commercial.orders BEFORE UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_commercial_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(CAST(NULL AS UNIQUEIDENTIFIER), company_id, is_demo_data) ON commercial.orders BEFORE DELETE;';
            PRINT '   [OK] BLOCK x4 sp_rls_commercial_orders';

            -- maintenance.work_orders (dept real)
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_maintenance_work_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.work_orders AFTER INSERT;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_maintenance_work_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.work_orders AFTER UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_maintenance_work_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.work_orders BEFORE UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_maintenance_work_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON maintenance.work_orders BEFORE DELETE;';
            PRINT '   [OK] BLOCK x4 sp_rls_maintenance_work_orders';

            -- ai.conversations (dept real, sin demo -> literal 0)
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_ai_conversations ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, CAST(0 AS BIT)) ON ai.conversations AFTER INSERT;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_ai_conversations ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, CAST(0 AS BIT)) ON ai.conversations AFTER UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_ai_conversations ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, CAST(0 AS BIT)) ON ai.conversations BEFORE UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_ai_conversations ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, CAST(0 AS BIT)) ON ai.conversations BEFORE DELETE;';
            PRINT '   [OK] BLOCK x4 sp_rls_ai_conversations (demo=0 literal)';

            -- production.production_orders (dept real)
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_production_production_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON production.production_orders AFTER INSERT;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_production_production_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON production.production_orders AFTER UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_production_production_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON production.production_orders BEFORE UPDATE;';
            EXEC sp_executesql N'ALTER SECURITY POLICY sp_rls_production_production_orders ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON production.production_orders BEFORE DELETE;';
            PRINT '   [OK] BLOCK x4 sp_rls_production_production_orders';

            -- INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AUTH-DEPT-PILOT-BLOCK-4DIM')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-AUTH-DEPT-PILOT-BLOCK-4DIM',
                    @name = N'24 BLOCK PREDICATE 4-dim dept-aware sobre 6 tablas piloto',
                    @description = N'V679 actualiza 24 BLOCK PREDICATE de fn 1-dim a fn_rls_dept_company_demo 4-dim graceful.',
                    @category = 'security',
                    @ers_section = N'ADR-043 Sprint 1.C + V679',
                    @biblia_reference = N'BIBLIA_SECURITY auth 3 capas',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT 24 - COUNT_BIG(*) AS violations FROM sys.security_predicates p JOIN sys.security_policies sp ON sp.object_id = p.object_id WHERE sp.name IN (N''sp_rls_engineering_die_components'', N''sp_rls_engineering_dies'', N''sp_rls_commercial_orders'', N''sp_rls_maintenance_work_orders'', N''sp_rls_ai_conversations'', N''sp_rls_production_production_orders'') AND p.predicate_type = 1 AND p.predicate_definition LIKE N''%fn_rls_dept_company_demo%''',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-AUTH-DEPT-PILOT-BLOCK-4DIM registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('679', 'V679_auth_3_capas_sprint1c_pilot_block.sql', '__V679_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V679 insertada';

            COMMIT TRANSACTION sprint1c_apply;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V679 APPLY OK - 24 BLOCK 4-dim activos';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION sprint1c_apply;
            PRINT '   V679 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO

-- =============================================================================
-- ROLLBACK manual: revertir 24 BLOCK a fn_rls_filter_by_company_guid (1-dim)
-- =============================================================================
--  Por cada policy + cada op (AFTER INSERT/AFTER UPDATE/BEFORE UPDATE/BEFORE DELETE):
--      ALTER SECURITY POLICY <policy>
--      ALTER BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
--          ON <table> <op>;
--
--  DELETE FROM dbo.migration_history WHERE version = '679';
--  UPDATE dbo.business_invariants SET is_active = 0 WHERE code = 'INV-AUTH-DEPT-PILOT-BLOCK-4DIM';
-- =============================================================================
