-- V641 — BLOCK predicate RLS para 7 tablas audit con company_id NOT NULL
-- INV-RLS-BLOCK-COV detectó 11 tablas sin BLOCK. 4 tienen company_id NULLABLE
-- (engineering.dfmea_rows/pfmea_rows/interchangeability_groups/master.csr_requirements)
-- y requieren backfill antes de ALTER NOT NULL → pendiente próxima sesión.
SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON; SET NOCOUNT ON; SET XACT_ABORT ON;
GO
PRINT '======== V641 START ========';
GO

-- Helper: añadir BLOCK predicate si no existe + crear security policy dedicada
-- Usa función existente dbo.fn_rls_filter_by_company_guid (verificado)

-- F1. quality.component_measurements
IF NOT EXISTS (SELECT 1 FROM sys.security_predicates sp
                WHERE sp.target_object_id = OBJECT_ID('quality.component_measurements')
                  AND sp.predicate_type = 1)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_component_measurements')
    BEGIN
        EXEC('CREATE SECURITY POLICY sp_rls_block_component_measurements
              ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON quality.component_measurements
              WITH (STATE = ON, SCHEMABINDING = ON)');
        PRINT '  [F1] BLOCK quality.component_measurements';
    END
END
GO

-- F2. iot.component_sensor_assignments
IF NOT EXISTS (SELECT 1 FROM sys.security_predicates sp
                WHERE sp.target_object_id = OBJECT_ID('iot.component_sensor_assignments')
                  AND sp.predicate_type = 1)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_iot_assignments')
    BEGIN
        EXEC('CREATE SECURITY POLICY sp_rls_block_iot_assignments
              ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON iot.component_sensor_assignments
              WITH (STATE = ON, SCHEMABINDING = ON)');
        PRINT '  [F2] BLOCK iot.component_sensor_assignments';
    END
END
GO

-- F3. engineering.die_component_attachments (ya tenía FILTER en V607, falta BLOCK)
IF NOT EXISTS (SELECT 1 FROM sys.security_predicates sp
                WHERE sp.target_object_id = OBJECT_ID('engineering.die_component_attachments')
                  AND sp.predicate_type = 1)
BEGIN
    -- Tabla ya tiene FILTER policy sp_rls_die_component_attachments — añadir BLOCK
    ALTER SECURITY POLICY sp_rls_die_component_attachments
        ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON engineering.die_component_attachments;
    PRINT '  [F3] BLOCK añadido a sp_rls_die_component_attachments';
END
GO

-- F4. quality.calibration_records
IF NOT EXISTS (SELECT 1 FROM sys.security_predicates sp
                WHERE sp.target_object_id = OBJECT_ID('quality.calibration_records')
                  AND sp.predicate_type = 1)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_calibration_records')
    BEGIN
        EXEC('CREATE SECURITY POLICY sp_rls_block_calibration_records
              ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON quality.calibration_records
              WITH (STATE = ON, SCHEMABINDING = ON)');
        PRINT '  [F4] BLOCK quality.calibration_records';
    END
END
GO

-- F5. procurement.supplier_comparison_drafts
IF NOT EXISTS (SELECT 1 FROM sys.security_predicates sp
                WHERE sp.target_object_id = OBJECT_ID('procurement.supplier_comparison_drafts')
                  AND sp.predicate_type = 1)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_supplier_drafts')
    BEGIN
        EXEC('CREATE SECURITY POLICY sp_rls_block_supplier_drafts
              ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON procurement.supplier_comparison_drafts
              WITH (STATE = ON, SCHEMABINDING = ON)');
        PRINT '  [F5] BLOCK procurement.supplier_comparison_drafts';
    END
END
GO

-- F6+F7. sustainability.ti_infrastructure_devices + power
IF NOT EXISTS (SELECT 1 FROM sys.security_predicates sp
                WHERE sp.target_object_id = OBJECT_ID('sustainability.ti_infrastructure_devices')
                  AND sp.predicate_type = 1)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_ti_devices')
    BEGIN
        EXEC('CREATE SECURITY POLICY sp_rls_block_ti_devices
              ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON sustainability.ti_infrastructure_devices
              WITH (STATE = ON, SCHEMABINDING = ON)');
        PRINT '  [F6] BLOCK sustainability.ti_infrastructure_devices';
    END
END
GO

IF NOT EXISTS (SELECT 1 FROM sys.security_predicates sp
                WHERE sp.target_object_id = OBJECT_ID('sustainability.ti_infrastructure_power')
                  AND sp.predicate_type = 1)
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.security_policies WHERE name = 'sp_rls_block_ti_power')
    BEGIN
        EXEC('CREATE SECURITY POLICY sp_rls_block_ti_power
              ADD BLOCK PREDICATE dbo.fn_rls_filter_by_company_guid(company_id) ON sustainability.ti_infrastructure_power
              WITH (STATE = ON, SCHEMABINDING = ON)');
        PRINT '  [F7] BLOCK sustainability.ti_infrastructure_power';
    END
END
GO

IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version='641')
INSERT INTO dbo.migration_history (version, script_name, checksum, applied_by, applied_at, success, created_at, created_by, modified_at, modified_by)
VALUES ('641', 'V641_rls_block_predicate_audit_tables.sql', '__V641_AUTO__',
        SUSER_SNAME(), SYSUTCDATETIME(), 1, SYSUTCDATETIME(), SUSER_SNAME(), SYSUTCDATETIME(), SUSER_SNAME());
GO

PRINT '======== V641 DONE — pendiente 4 tablas con company_id NULLABLE (dfmea/pfmea/interchange/csr) ========';
GO
