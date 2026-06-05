SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
SET CONCAT_NULL_YIELDS_NULL ON; SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON; SET ARITHABORT ON;
GO

PRINT '===========================================================================';
PRINT 'TEST FULL FLOW: lote aprobado -> OF -> Triple Check OK + GDPR + IoT';
PRINT '===========================================================================';
GO

-- ============================================================================
-- TEST 1: Crear lote de material APROBADO
-- ============================================================================
PRINT '';
PRINT '== TEST 1: Crear lote material aprobado ==';
DECLARE @company_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active = 1 ORDER BY name);
DECLARE @supplier_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.suppliers WHERE is_active = 1);
DECLARE @approver_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1);
DECLARE @lot_id UNIQUEIDENTIFIER = NEWID();

INSERT INTO materials.material_lots
    (id, lot_code, internal_lot_code, material_type, material_grade, supplier_id, company_id,
     reception_date, hardness_hrc, chemical_composition_json, spectrometry_test_date, spectrometry_passed,
     dimensions_specification, weight_kg, quantity_received, quantity_remaining,
     status, approved_at, approved_by, is_active, created_at, updated_at)
VALUES
    (@lot_id, 'TEST-LOT-001', 'LOT-2026-00001', 'steel_tool', '1.2379',
     @supplier_id, @company_id, SYSUTCDATETIME(), 60.5,
     N'{"C":1.55,"Cr":11.5,"Mo":0.8,"V":0.95}', SYSUTCDATETIME(), 1,
     '120x80x40mm', 32.5, 100, 100,
     'approved', SYSUTCDATETIME(), @approver_id, 1, SYSUTCDATETIME(), SYSUTCDATETIME());

PRINT '   [OK] Lote material aprobado creado: ' + CAST(@lot_id AS NVARCHAR(36));

DECLARE @lot_check NVARCHAR(20) = (SELECT status FROM materials.material_lots WHERE id = @lot_id);
PRINT '   Status del lote: ' + @lot_check;

-- ============================================================================
-- TEST 2: Buscar OF candidata y asignar el lote
-- ============================================================================
PRINT '';
PRINT '== TEST 2: Asignar lote a OF existente ==';
DECLARE @po_id UNIQUEIDENTIFIER = (
    SELECT TOP 1 id FROM production.production_orders
    WHERE status NOT IN ('en_produccion','completada','cancelada')
      AND material_lot_id IS NULL
);

IF @po_id IS NOT NULL
BEGIN
    UPDATE production.production_orders SET material_lot_id = @lot_id WHERE id = @po_id;
    PRINT '   [OK] OF actualizada con material_lot_id';
    PRINT '   PO id: ' + CAST(@po_id AS NVARCHAR(36));
END
ELSE
    PRINT '   [SKIP] No hay OF disponible';

-- ============================================================================
-- TEST 3: Triple Check sobre OF CON material aprobado -> debe PASS
-- ============================================================================
PRINT '';
PRINT '== TEST 3: Triple Check sobre OF con lote aprobado -> debe PASS ==';
IF @po_id IS NOT NULL
BEGIN
    DECLARE @result NVARCHAR(20), @reasons NVARCHAR(MAX);
    EXEC security.sp_triple_check_blocking
        @entity_type = 'production_order',
        @entity_id = @po_id,
        @company_id = @company_id,
        @validated_by = @approver_id,
        @result = @result OUTPUT,
        @reasons = @reasons OUTPUT;

    PRINT '   Triple Check resultado: ' + ISNULL(@result, 'NULL');
    PRINT '   Razones: ' + ISNULL(@reasons, 'NULL');
END

GO

-- ============================================================================
-- TEST 4: Pseudonimización GDPR — verificar determinismo
-- ============================================================================
PRINT '';
PRINT '== TEST 4: GDPR Pseudonimizacion deterministica ==';
DECLARE @sample_staff UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.staff WHERE is_active = 1);
DECLARE @pseudo1 NVARCHAR(40) = dbo.fn_gdpr_pseudo_id(@sample_staff);
DECLARE @pseudo2 NVARCHAR(40) = dbo.fn_gdpr_pseudo_id(@sample_staff);

PRINT '   staff_id: ' + CAST(@sample_staff AS NVARCHAR(36));
PRINT '   pseudo 1: ' + ISNULL(@pseudo1, 'NULL');
PRINT '   pseudo 2: ' + ISNULL(@pseudo2, 'NULL');
PRINT '   Determinismo: ' + CASE WHEN @pseudo1 = @pseudo2 THEN '[OK] mismo seudonimo' ELSE '[FAIL] diferentes!' END;

-- ============================================================================
-- TEST 5: IoT Filter Cupula Cuantica Nivel 1
-- ============================================================================
PRINT '';
PRINT '== TEST 5: IoT Filter Cupula Cuantica Nivel 1 ==';
DECLARE @company_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM box00_adn.companies WHERE is_active = 1 ORDER BY name);
DECLARE @dept_id UNIQUEIDENTIFIER = (SELECT id FROM master.departments WHERE company_id = @company_id AND department_code = 'PROD');
DECLARE @machine_id UNIQUEIDENTIFIER = (SELECT TOP 1 id FROM master.machines WHERE company_id = @company_id AND is_active = 1);

PRINT '   Test 5.1: Evento valido (debe accepted)';
EXEC telemetry.sp_filter_iot_event
    @department_id = @dept_id,
    @machine_id = @machine_id,
    @event_type = N'vibration_reading',
    @event_severity = N'info',
    @payload_json = N'{"axis":"X","amplitude":0.05,"frequency":850}';

PRINT '   Test 5.2: Evento sin machine_id (debe quarantined si critical)';
EXEC telemetry.sp_filter_iot_event
    @department_id = @dept_id,
    @machine_id = NULL,
    @event_type = N'temperature_alarm',
    @event_severity = N'critical',
    @payload_json = N'{"temp_c":85}';

PRINT '   Test 5.3: Payload invalido (debe rejected)';
EXEC telemetry.sp_filter_iot_event
    @department_id = @dept_id,
    @machine_id = @machine_id,
    @event_type = N'sensor_data',
    @event_severity = N'info',
    @payload_json = N'no es json';

PRINT '';
PRINT '   Eventos por filter_decision:';
SELECT filter_decision, COUNT(*) AS total
FROM telemetry.iot_filtered_events
GROUP BY filter_decision
ORDER BY filter_decision;

GO

PRINT '';
PRINT '===========================================================================';
PRINT 'TEST FULL FLOW COMPLETADO';
PRINT '===========================================================================';
GO
