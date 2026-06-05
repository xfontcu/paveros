-- V640 — Fix INV-AUTO-IS-DEMO-DEFAULT (3 tablas V634/V636) + INV-MASTER-CATALOG-EXEMPT (CSR V637)
-- Tablas nuevas hoy no tenían DEFAULT fn_resolve_is_demo_from_session ni RLS predicate
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V640 START ========';
GO

-- F1. engineering.dfmea_rows DEFAULT is_demo_data
-- Verificar si tiene col is_demo_data; si no, añadirla con DEFAULT correcto
IF COL_LENGTH('engineering.dfmea_rows','is_demo_data') IS NULL
BEGIN
    ALTER TABLE engineering.dfmea_rows
        ADD is_demo_data BIT NOT NULL CONSTRAINT DF_dfmea_rows_is_demo
            DEFAULT (dbo.fn_resolve_is_demo_from_session());
    PRINT '  [F1] engineering.dfmea_rows.is_demo_data añadida con DEFAULT correcto';
END
ELSE
BEGIN
    -- Existe pero sin DEFAULT correcto — añadir constraint
    IF NOT EXISTS (SELECT 1 FROM sys.default_constraints dc
                   JOIN sys.columns c ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
                   WHERE c.object_id = OBJECT_ID('engineering.dfmea_rows') AND c.name = 'is_demo_data'
                     AND dc.definition LIKE '%fn_resolve_is_demo_from_session%')
    BEGIN
        -- Drop default existente (si lo hay) + add nuevo
        DECLARE @df1 NVARCHAR(200);
        SELECT @df1 = dc.name FROM sys.default_constraints dc
         JOIN sys.columns c ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
         WHERE c.object_id = OBJECT_ID('engineering.dfmea_rows') AND c.name = 'is_demo_data';
        IF @df1 IS NOT NULL EXEC('ALTER TABLE engineering.dfmea_rows DROP CONSTRAINT ' + @df1);
        ALTER TABLE engineering.dfmea_rows
            ADD CONSTRAINT DF_dfmea_rows_is_demo
                DEFAULT (dbo.fn_resolve_is_demo_from_session()) FOR is_demo_data;
        PRINT '  [F1] engineering.dfmea_rows DEFAULT corregido';
    END
END
GO

-- F2. engineering.pfmea_rows
IF COL_LENGTH('engineering.pfmea_rows','is_demo_data') IS NULL
BEGIN
    ALTER TABLE engineering.pfmea_rows
        ADD is_demo_data BIT NOT NULL CONSTRAINT DF_pfmea_rows_is_demo
            DEFAULT (dbo.fn_resolve_is_demo_from_session());
    PRINT '  [F2] engineering.pfmea_rows.is_demo_data añadida';
END
ELSE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.default_constraints dc
                   JOIN sys.columns c ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
                   WHERE c.object_id = OBJECT_ID('engineering.pfmea_rows') AND c.name = 'is_demo_data'
                     AND dc.definition LIKE '%fn_resolve_is_demo_from_session%')
    BEGIN
        DECLARE @df2 NVARCHAR(200);
        SELECT @df2 = dc.name FROM sys.default_constraints dc
         JOIN sys.columns c ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
         WHERE c.object_id = OBJECT_ID('engineering.pfmea_rows') AND c.name = 'is_demo_data';
        IF @df2 IS NOT NULL EXEC('ALTER TABLE engineering.pfmea_rows DROP CONSTRAINT ' + @df2);
        ALTER TABLE engineering.pfmea_rows
            ADD CONSTRAINT DF_pfmea_rows_is_demo
                DEFAULT (dbo.fn_resolve_is_demo_from_session()) FOR is_demo_data;
        PRINT '  [F2] engineering.pfmea_rows DEFAULT corregido';
    END
END
GO

-- F3. engineering.interchangeability_groups
IF COL_LENGTH('engineering.interchangeability_groups','is_demo_data') IS NULL
BEGIN
    ALTER TABLE engineering.interchangeability_groups
        ADD is_demo_data BIT NOT NULL CONSTRAINT DF_interchange_groups_is_demo
            DEFAULT (dbo.fn_resolve_is_demo_from_session());
    PRINT '  [F3] engineering.interchangeability_groups.is_demo_data añadida';
END
ELSE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.default_constraints dc
                   JOIN sys.columns c ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
                   WHERE c.object_id = OBJECT_ID('engineering.interchangeability_groups') AND c.name = 'is_demo_data'
                     AND dc.definition LIKE '%fn_resolve_is_demo_from_session%')
    BEGIN
        DECLARE @df3 NVARCHAR(200);
        SELECT @df3 = dc.name FROM sys.default_constraints dc
         JOIN sys.columns c ON dc.parent_object_id = c.object_id AND dc.parent_column_id = c.column_id
         WHERE c.object_id = OBJECT_ID('engineering.interchangeability_groups') AND c.name = 'is_demo_data';
        IF @df3 IS NOT NULL EXEC('ALTER TABLE engineering.interchangeability_groups DROP CONSTRAINT ' + @df3);
        ALTER TABLE engineering.interchangeability_groups
            ADD CONSTRAINT DF_interchange_groups_is_demo
                DEFAULT (dbo.fn_resolve_is_demo_from_session()) FOR is_demo_data;
        PRINT '  [F3] engineering.interchangeability_groups DEFAULT corregido';
    END
END
GO

-- F4. master.csr_requirements RLS predicate
-- INV-MASTER-CATALOG-EXEMPT: tabla en master con company_id debe tener RLS
IF NOT EXISTS (SELECT 1 FROM sys.security_predicates
                WHERE target_object_id = OBJECT_ID('master.csr_requirements'))
BEGIN
    -- Solo añadir si la función fn_rls_company_and_demo existe (V554d)
    IF OBJECT_ID('dbo.fn_rls_company_and_demo') IS NOT NULL
    BEGIN
        -- Crear security policy si no existe
        IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_csr_requirements')
        BEGIN
            EXEC('CREATE SECURITY POLICY sp_rls_csr_requirements
                  ADD FILTER PREDICATE dbo.fn_rls_company_and_demo(company_id, is_demo_data) ON master.csr_requirements
                  WITH (STATE = ON, SCHEMABINDING = ON)');
            PRINT '  [F4] sp_rls_csr_requirements creada';
        END
    END
    ELSE PRINT '  [F4] dbo.fn_rls_company_and_demo no existe — skip RLS CSR';
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='640')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('640', 'V640_fix_is_demo_default_and_csr_rls.sql', '__V640_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V640 DONE ========';
GO
