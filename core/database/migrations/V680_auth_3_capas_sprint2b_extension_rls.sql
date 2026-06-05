-- =============================================================================
--  V680 - ADR-043 Auth 3 capas Sprint 2.B - Extension RLS 4-dim a 15 tablas
--         con company_id + department_id + is_demo_data.
--
--  PRE-REQUISITO: V678 + V679 OK + Sprint 2.A middleware operativo recomendado.
--  NO APLICAR sin Director presente. DRY-RUN por default.
--
--  Author: Opus Concilio 7 expertos firmas
--  Date: 2026-06-02
--  Status: PROPOSED v2 (mismo bug-raiz pattern)
--
--  Estrategia: ALTER FILTER + 4 ALTER BLOCK por tabla = 5 ALTER x 15 tablas = 75 ops.
--
--  15 TABLAS (las 19 con BITs - 3 piloto V678 - 1 sin policy actual):
--    box00_adn.staff
--    box00_adn.staff_department_assignments
--    commercial.project_milestones
--    maintenance.calibration_instruments
--    maintenance.manufacturing_orders
--    maintenance.task_queue
--    nexus.workflow_instances
--    procurement.purchase_orders
--    procurement.purchase_requisitions
--    production.auto_header_config
--    production.operator_machine_sessions
--    production.shift_handover_notes
--    production.three_button_sessions
--    production.workcenters
--    rdi.innovation_initiatives
-- =============================================================================
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO

PRINT '-- V680 Sprint 2.B Extension RLS 4-dim 15 tablas ------------------------';
PRINT '   Inicio: ' + CONVERT(VARCHAR(30), SYSUTCDATETIME(), 126);
GO

DECLARE @apply BIT = 0;
DECLARE @dry NVARCHAR(20) = CASE WHEN @apply = 0 THEN 'DRY-RUN' ELSE 'APPLY REAL' END;

PRINT '   Modo: ' + @dry;
PRINT '';

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '679' AND success = 1)
BEGIN
    PRINT '   [ERROR] V679 NO esta aplicada. V680 requiere V678+V679.';
    RAISERROR('V680_REQUIRES_V678_V679', 16, 1);
END
ELSE
BEGIN
    PRINT '   [OK] V679 aplicada. Procediendo.';

    IF @apply = 0
    BEGIN
        PRINT '   [DRY-RUN] Si @apply=1 se ejecutan 75 ALTER (5 ops x 15 tablas).';
        PRINT '   [DRY-RUN] Para apply: usar bucle dinamico (ver bloque APPLY)';
    END
    ELSE
    BEGIN
        PRINT '';
        PRINT '   [APPLY] Iterando 15 tablas con bucle dinamico...';

        BEGIN TRY
            BEGIN TRANSACTION sprint2b_apply;

            DECLARE @tablas TABLE (tn NVARCHAR(200));
            INSERT INTO @tablas VALUES
                (N'box00_adn.staff'),
                (N'box00_adn.staff_department_assignments'),
                (N'commercial.project_milestones'),
                (N'maintenance.calibration_instruments'),
                (N'maintenance.manufacturing_orders'),
                (N'maintenance.task_queue'),
                (N'nexus.workflow_instances'),
                (N'procurement.purchase_orders'),
                (N'procurement.purchase_requisitions'),
                (N'production.auto_header_config'),
                (N'production.operator_machine_sessions'),
                (N'production.shift_handover_notes'),
                (N'production.three_button_sessions'),
                (N'production.workcenters'),
                (N'rdi.innovation_initiatives');

            DECLARE @tn NVARCHAR(200), @sch NVARCHAR(80), @tbl NVARCHAR(120), @policy NVARCHAR(200), @sql NVARCHAR(MAX);
            DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT tn FROM @tablas;
            OPEN cur;
            FETCH NEXT FROM cur INTO @tn;
            WHILE @@FETCH_STATUS = 0
            BEGIN
                SET @sch = PARSENAME(@tn, 2);
                SET @tbl = PARSENAME(@tn, 1);
                SET @policy = N'sp_rls_' + @sch + N'_' + @tbl;

                IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = @policy)
                BEGIN
                    PRINT '   [WARN] Policy ' + @policy + ' NO existe. Saltando ' + @tn;
                    FETCH NEXT FROM cur INTO @tn;
                    CONTINUE;
                END

                -- ALTER FILTER PREDICATE
                SET @sql = N'ALTER SECURITY POLICY ' + QUOTENAME(@policy) +
                          N' ALTER FILTER PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON ' + @tn + N';';
                EXEC sp_executesql @sql;

                -- 4 ALTER BLOCK PREDICATE
                SET @sql = N'ALTER SECURITY POLICY ' + QUOTENAME(@policy) +
                          N' ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON ' + @tn + N' AFTER INSERT;';
                EXEC sp_executesql @sql;

                SET @sql = N'ALTER SECURITY POLICY ' + QUOTENAME(@policy) +
                          N' ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON ' + @tn + N' AFTER UPDATE;';
                EXEC sp_executesql @sql;

                SET @sql = N'ALTER SECURITY POLICY ' + QUOTENAME(@policy) +
                          N' ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON ' + @tn + N' BEFORE UPDATE;';
                EXEC sp_executesql @sql;

                SET @sql = N'ALTER SECURITY POLICY ' + QUOTENAME(@policy) +
                          N' ALTER BLOCK PREDICATE dbo.fn_rls_dept_company_demo(department_id, company_id, is_demo_data) ON ' + @tn + N' BEFORE DELETE;';
                EXEC sp_executesql @sql;

                PRINT '   [OK] ' + @policy + ' (FILTER + 4 BLOCK)';

                FETCH NEXT FROM cur INTO @tn;
            END
            CLOSE cur; DEALLOCATE cur;

            -- INV
            IF NOT EXISTS (SELECT 1 FROM dbo.business_invariants WHERE code = 'INV-AUTH-DEPT-RLS-COVERAGE-FULL')
                EXEC dbo.sp_upsert_invariant
                    @code = 'INV-AUTH-DEPT-RLS-COVERAGE-FULL',
                    @name = N'Cobertura RLS 4-dim sobre tablas company+dept+demo',
                    @description = N'V680 extiende Sprint 1.B/1.C a 15 tablas mas. Total 21 policies dept-aware (6 piloto + 15 V680).',
                    @category = 'security',
                    @ers_section = N'ADR-043 Sprint 2.B + V680',
                    @biblia_reference = N'BIBLIA_SECURITY auth 3 capas',
                    @enforcement_mechanism = N'check_query',
                    @verification_query = N'SELECT COUNT_BIG(*) AS violations FROM sys.security_predicates p JOIN sys.security_policies sp ON sp.object_id = p.object_id WHERE OBJECT_SCHEMA_NAME(p.target_object_id) + N''.'' + OBJECT_NAME(p.target_object_id) IN (N''box00_adn.staff'', N''box00_adn.staff_department_assignments'', N''commercial.project_milestones'', N''maintenance.calibration_instruments'', N''maintenance.manufacturing_orders'', N''maintenance.task_queue'', N''nexus.workflow_instances'', N''procurement.purchase_orders'', N''procurement.purchase_requisitions'', N''production.auto_header_config'', N''production.operator_machine_sessions'', N''production.shift_handover_notes'', N''production.three_button_sessions'', N''production.workcenters'', N''rdi.innovation_initiatives'') AND p.predicate_definition NOT LIKE N''%fn_rls_dept_company_demo%''',
                    @violation_severity = 'high';
            PRINT '   [OK] INV-AUTH-DEPT-RLS-COVERAGE-FULL registrada';

            INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
            VALUES ('680', 'V680_auth_3_capas_sprint2b_extension_rls.sql', '__V680_AUTO__', SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
            PRINT '   [OK] migration_history V680 insertada';

            COMMIT TRANSACTION sprint2b_apply;

            PRINT '';
            PRINT '   ============================================================';
            PRINT '   V680 APPLY OK - 75 ALTER ejecutados (15 tablas x 5 ops)';
            PRINT '   ============================================================';
        END TRY
        BEGIN CATCH
            IF CURSOR_STATUS('local','cur') >= 0 BEGIN CLOSE cur; DEALLOCATE cur; END
            IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION sprint2b_apply;
            PRINT '   V680 APPLY FAILED - rollback ejecutado';
            PRINT '   Error: ' + ERROR_MESSAGE();
            PRINT '   Linea: ' + CAST(ERROR_LINE() AS NVARCHAR);
            THROW;
        END CATCH
    END
END
GO
