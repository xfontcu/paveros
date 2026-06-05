-- V295: Completar RLS coverage - manejar vista indizada bloqueadora
--
-- Hallazgo V294: maintenance.of_component_phases no permite RLS porque
-- nexus.v_phase_cost_materialized es indexed view (SCHEMABINDING + unique
-- clustered index UCI_v_phase_cost_mat).
--
-- SQL Server prohibe RLS en tablas referenciadas por indexed views.
--
-- Decision arquitectonica: seguridad RLS > performance vista materializada.
--   - DROP unique clustered index (vista pierde materializacion pero sigue siendo SELECT)
--   - Aplicar RLS
--   - La vista sigue funcionando como SELECT regular, solo pierde performance del indice
--   - Si se requiere materializacion, considerar tabla intermedia con job

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V295: Completar RLS coverage ===';
GO

-- 1. Drop unique clustered index de la vista materializada
IF EXISTS (SELECT 1 FROM sys.indexes WHERE name='UCI_v_phase_cost_mat' AND object_id=OBJECT_ID('nexus.v_phase_cost_materialized'))
BEGIN
    DROP INDEX UCI_v_phase_cost_mat ON nexus.v_phase_cost_materialized;
    PRINT 'OK: UCI_v_phase_cost_mat dropped (vista ya no es materializada).';
END
ELSE PRINT 'SKIP: indice no existe';
GO

-- 2. Aplicar RLS a of_component_phases
IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name='sp_rls_maintenance_of_component_phases')
BEGIN
    CREATE SECURITY POLICY sp_rls_maintenance_of_component_phases
    ADD FILTER PREDICATE dbo.fn_rls_filter_by_company_guid(company_id)
    ON maintenance.of_component_phases
    WITH (STATE = ON, SCHEMABINDING = ON);

    UPDATE dbo.rls_coverage_catalog
    SET rls_policy_active=1, policy_name='sp_rls_maintenance_of_component_phases', applied_at=SYSUTCDATETIME()
    WHERE schema_name='maintenance' AND table_name='of_component_phases';

    PRINT 'OK: RLS aplicada a maintenance.of_component_phases';
END
GO

-- 3. Documentar la decision
IF NOT EXISTS (SELECT 1 FROM sys.extended_properties ep WHERE ep.major_id=OBJECT_ID('nexus.v_phase_cost_materialized') AND ep.minor_id=0 AND ep.name='MS_Description')
BEGIN
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Vista cost agregada por fase. Era indexed view, V295 drop indice unique para permitir RLS en of_component_phases. Sigue como SELECT regular.',
        @level0type=N'SCHEMA', @level0name=N'nexus',
        @level1type=N'VIEW', @level1name=N'v_phase_cost_materialized';
END
ELSE
BEGIN
    EXEC sys.sp_dropextendedproperty
        @name=N'MS_Description',
        @level0type=N'SCHEMA', @level0name=N'nexus',
        @level1type=N'VIEW', @level1name=N'v_phase_cost_materialized';
    EXEC sys.sp_addextendedproperty
        @name=N'MS_Description',
        @value=N'Vista cost agregada por fase. Era indexed view, V295 drop indice unique para permitir RLS en of_component_phases. Sigue como SELECT regular.',
        @level0type=N'SCHEMA', @level0name=N'nexus',
        @level1type=N'VIEW', @level1name=N'v_phase_cost_materialized';
END
GO

-- Resumen RLS final
DECLARE @prot INT, @desp INT, @ex INT;
SELECT @prot=COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=1;
SELECT @desp=COUNT(*) FROM dbo.rls_coverage_catalog WHERE rls_policy_active=0 AND priority<>'EXEMPT';
SELECT @ex=COUNT(*) FROM dbo.rls_coverage_catalog WHERE priority='EXEMPT';
PRINT '';
PRINT '=== V295 RLS coverage final ===';
PRINT '  Tablas protegidas: ' + CAST(@prot AS VARCHAR);
PRINT '  Tablas pendientes: ' + CAST(@desp AS VARCHAR);
PRINT '  Tablas EXEMPT:     ' + CAST(@ex AS VARCHAR);
GO
