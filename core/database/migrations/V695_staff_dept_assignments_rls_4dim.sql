-- =============================================================================
--  V695 - ALTER policy rls_staff_department_assignments a fn 4-dim
--
--  V680 WARN: policy real `rls_staff_department_assignments` (no `sp_rls_*`).
--  Tiene 1 FILTER + 2 BLOCK (AFTER INSERT + AFTER UPDATE) - no BEFORE.
--  Refactor v2: pre-check predicates existentes via sys.security_predicates
--               + solo ALTER los existentes (sin TRY/CATCH skip XACT_ABORT issues).
--
--  Author: Opus Concilio 5 expertos (Rol 1/3/18/19/38)
--  Date: 2026-06-03 v2
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON;
GO

PRINT '-- V695 v2 rls_staff_department_assignments 4-dim ----------------------';
DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;
DECLARE @policy_id INT = NULL;
DECLARE @policy_schema NVARCHAR(20) = NULL;
DECLARE @policy_name NVARCHAR(120) = NULL;
DECLARE @has_filter BIT = 0, @has_block_ai BIT = 0, @has_block_au BIT = 0, @has_block_bu BIT = 0, @has_block_bd BIT = 0;
PRINT '   Modo: ' + @dry;

IF EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '695' AND success = 1)
BEGIN
    PRINT '   [SKIP] V695 ya aplicada.';
END
ELSE IF OBJECT_ID('dbo.fn_rls_dept_company_demo', 'IF') IS NULL
BEGIN
    RAISERROR('V695_REQUIRES_V670_FN', 16, 1);
END
ELSE
BEGIN
    SELECT TOP 1 @policy_id = sp.object_id, @policy_schema = SCHEMA_NAME(sp.schema_id), @policy_name = sp.name
    FROM sys.security_policies sp JOIN sys.security_predicates pred ON pred.object_id = sp.object_id
    WHERE pred.target_object_id = OBJECT_ID('box00_adn.staff_department_assignments');

    PRINT '   [INFO] Policy: ' + ISNULL(@policy_schema + '.' + @policy_name, 'NONE');

    IF @policy_id IS NOT NULL
    BEGIN
        SELECT @has_filter = 1 FROM sys.security_predicates WHERE object_id = @policy_id AND predicate_type = 0 AND target_object_id = OBJECT_ID('box00_adn.staff_department_assignments');
        SELECT @has_block_ai = 1 FROM sys.security_predicates WHERE object_id = @policy_id AND predicate_type = 1 AND operation = 1 AND target_object_id = OBJECT_ID('box00_adn.staff_department_assignments');
        SELECT @has_block_au = 1 FROM sys.security_predicates WHERE object_id = @policy_id AND predicate_type = 1 AND operation = 2 AND target_object_id = OBJECT_ID('box00_adn.staff_department_assignments');
        SELECT @has_block_bu = 1 FROM sys.security_predicates WHERE object_id = @policy_id AND predicate_type = 1 AND operation = 3 AND target_object_id = OBJECT_ID('box00_adn.staff_department_assignments');
        SELECT @has_block_bd = 1 FROM sys.security_predicates WHERE object_id = @policy_id AND predicate_type = 1 AND operation = 4 AND target_object_id = OBJECT_ID('box00_adn.staff_department_assignments');
        PRINT '   [INFO] FILTER=' + CAST(@has_filter AS NVARCHAR) + ' AFTER INSERT=' + CAST(@has_block_ai AS NVARCHAR) + ' AFTER UPDATE=' + CAST(@has_block_au AS NVARCHAR) + ' BEFORE UPDATE=' + CAST(@has_block_bu AS NVARCHAR) + ' BEFORE DELETE=' + CAST(@has_block_bd AS NVARCHAR);
    END

    IF @policy_id IS NULL
    BEGIN
        PRINT '   [WARN] No policy. NOOP.';
        IF @apply = 1
            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('695', 'V695_staff_dept_assignments_rls_4dim.sql', '__V695_NOOP__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
    END
    ELSE IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 ALTER solo predicados existentes con fn 4-dim.';
    END
    ELSE
    BEGIN
        DECLARE @full_name NVARCHAR(250) = QUOTENAME(@policy_schema) + N'.' + QUOTENAME(@policy_name);
        DECLARE @sql NVARCHAR(MAX);

        IF @has_filter = 1
        BEGIN
            SET @sql = N'ALTER SECURITY POLICY ' + @full_name + N' ALTER FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON box00_adn.staff_department_assignments;';
            EXEC sp_executesql @sql; PRINT '   [OK] FILTER 4-dim';
        END

        IF @has_block_ai = 1
        BEGIN
            SET @sql = N'ALTER SECURITY POLICY ' + @full_name + N' ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON box00_adn.staff_department_assignments AFTER INSERT;';
            EXEC sp_executesql @sql; PRINT '   [OK] BLOCK AFTER INSERT';
        END

        IF @has_block_au = 1
        BEGIN
            SET @sql = N'ALTER SECURITY POLICY ' + @full_name + N' ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON box00_adn.staff_department_assignments AFTER UPDATE;';
            EXEC sp_executesql @sql; PRINT '   [OK] BLOCK AFTER UPDATE';
        END

        IF @has_block_bu = 1
        BEGIN
            SET @sql = N'ALTER SECURITY POLICY ' + @full_name + N' ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON box00_adn.staff_department_assignments BEFORE UPDATE;';
            EXEC sp_executesql @sql; PRINT '   [OK] BLOCK BEFORE UPDATE';
        END

        IF @has_block_bd = 1
        BEGIN
            SET @sql = N'ALTER SECURITY POLICY ' + @full_name + N' ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON box00_adn.staff_department_assignments BEFORE DELETE;';
            EXEC sp_executesql @sql; PRINT '   [OK] BLOCK BEFORE DELETE';
        END

        INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
        VALUES ('695', 'V695_staff_dept_assignments_rls_4dim.sql', '__V695_v2_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());

        PRINT '   V695 v2 APPLY OK';
    END
END
GO
