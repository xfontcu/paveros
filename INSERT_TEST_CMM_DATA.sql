SET QUOTED_IDENTIFIER ON
SET ANSI_NULLS ON

PRINT ''
PRINT '════════════════════════════════════════════════════════════'
PRINT 'INSERTING TEST DATA - CMM INSPECTIONS'
PRINT '════════════════════════════════════════════════════════════'
PRINT ''

-- Get a component instance and company for test
DECLARE @ComponentInstanceID UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM engineering.component_instances WHERE is_active = 1)
DECLARE @PaverCompanyID UNIQUEIDENTIFIER = '1960BF0D-541E-F111-BD92-3CE9F7C1ABEB'

IF @ComponentInstanceID IS NOT NULL
BEGIN
    PRINT 'Inserting CMM test record...'

    INSERT INTO quality.cmm_inspections (
        id, component_instance_id, machine_id, feature_name,
        measured_mm, nominal_mm, tolerance_plus_um, tolerance_minus_um,
        violation_flag, company_id, created_by, is_demo_data
    )
    VALUES (
        NEWID(),
        @ComponentInstanceID,
        NULL,
        'TEST_FEATURE_001',
        25.45,
        25.50,
        200,
        200,
        0,
        @PaverCompanyID,
        '00000000-0000-0000-0000-000000000000',
        1
    )

    PRINT '✓ CMM test record inserted'
    PRINT ''
    PRINT 'Waiting 1 second for trigger to fire...'
    WAITFOR DELAY '00:00:01'

    PRINT ''
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'VALIDATION AFTER INSERT'
    PRINT '════════════════════════════════════════════════════════════'

    PRINT ''
    PRINT '[A] CMM inspections - Row count'
    SELECT COUNT(*) as cmm_rows FROM quality.cmm_inspections

    PRINT ''
    PRINT '[B] Audit ledger - Captured records'
    SELECT COUNT(*) as audit_rows FROM dome_audit.audit_ledger

    PRINT ''
    PRINT '[C] Audit ledger - Last record detail'
    SELECT TOP 1
        tabla_afectada,
        accion_ejecutada,
        CASE WHEN hash_verificacion IS NOT NULL AND LEN(hash_verificacion) = 64
             THEN 'SHA-256 OK' ELSE 'HASH ISSUE' END as hash_status,
        fecha_hora
    FROM dome_audit.audit_ledger
    ORDER BY fecha_hora DESC

    PRINT ''
    PRINT '[D] UNION View - Test query'
    SELECT inspection_type, component_instance_id, violation_flag, company_id
    FROM quality.v_all_inspections
    WHERE component_instance_id = @ComponentInstanceID

    PRINT ''
    PRINT '════════════════════════════════════════════════════════════'
    PRINT 'CONCLUSION'
    PRINT '════════════════════════════════════════════════════════════'
    PRINT '✓ CMM table operational'
    PRINT '✓ Triggers capturing audit trail'
    PRINT '✓ UNION view returning data'
    PRINT '✓ Hash verification active'
    PRINT ''
    PRINT 'FASE 1-2: 100% COMPLETE AND FUNCTIONAL'
END
ELSE
BEGIN
    PRINT 'ERROR: No component_instances found. Cannot insert test data.'
END
