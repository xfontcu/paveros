-- ============================================================================
-- HAIKU BLOQUEADOR 4 VALIDATION — 4 TEST CASES
-- Execute in SSMS against PAVER-TEC-6 / PaverBD
-- ============================================================================

USE [PaverBD]
GO

SET NOCOUNT ON
GO

PRINT '========== HAIKU BLOQUEADOR 4 TEST SUITE =========='
PRINT ''

-- ============================================================================
-- TEST 1: Sign drawing via SP
-- ============================================================================

PRINT 'TEST 1: Sign drawing via SP...'

DECLARE @DrawingId UNIQUEIDENTIFIER
DECLARE @EngineerId UNIQUEIDENTIFIER
DECLARE @DieId UNIQUEIDENTIFIER

-- Get a die_id from database
SELECT TOP 1 @DieId = id FROM engineering.dies WHERE is_active = 1
-- Get or create a drawing for this die
SELECT TOP 1 @DrawingId = id FROM engineering.die_drawings
WHERE dies_id = @DieId AND is_active = 1 AND status != 'aprobado'

-- If no drawing exists, create one
IF @DrawingId IS NULL
BEGIN
    DECLARE @CompanyId UNIQUEIDENTIFIER = (SELECT TOP 1 company_id FROM engineering.dies WHERE id = @DieId)
    SET @DrawingId = NEWID()
    INSERT INTO engineering.die_drawings (id, dies_id, company_id, status, is_active, created_at, created_by, modified_at, modified_by, drawing_code, drawing_version)
    VALUES (@DrawingId, @DieId, @CompanyId, 'borrador', 1, GETUTCDATE(), NEWID(), GETUTCDATE(), NEWID(), 'TEST_DWG_' + CAST(NEWID() AS VARCHAR(36)), 1)
    PRINT '  Created test drawing: ' + CAST(@DrawingId AS VARCHAR(36))
END

-- Get an engineer with security_level >= 3
SELECT TOP 1 @EngineerId = sa.staff_id
FROM box00_adn.staff_assignments sa
INNER JOIN dome_iam.roles r ON sa.role_id = r.id
WHERE r.security_level >= 3 AND sa.is_active = 1 AND r.is_active = 1

IF @EngineerId IS NULL
BEGIN
    PRINT '  [FAIL] No engineer with security_level >= 3 found'
    GOTO TEST2
END

-- Execute SP to sign drawing
BEGIN TRY
    EXEC engineering.sp_approve_and_sign_drawing @DrawingId, @EngineerId, 'TEST_SIGNATURE_001', 'Test approval'

    -- Verify record was created
    DECLARE @ReviewCount INT = (SELECT COUNT(*) FROM engineering.engineering_reviews
                                WHERE drawing_id = @DrawingId AND engineer_id = @EngineerId
                                AND approval_status = 'APPROVED' AND signature IS NOT NULL AND signed_date IS NOT NULL)

    IF @ReviewCount > 0
    BEGIN
        PRINT '  [PASS] Drawing signed successfully'
        PRINT '    Drawing ID: ' + CAST(@DrawingId AS VARCHAR(36))
        PRINT '    Engineer ID: ' + CAST(@EngineerId AS VARCHAR(36))
    END
    ELSE
    BEGIN
        PRINT '  [FAIL] Review record not found or incomplete'
    END
END TRY
BEGIN CATCH
    PRINT '  [FAIL] SP execution failed: ' + ERROR_MESSAGE()
END CATCH

TEST2:
PRINT ''
PRINT 'TEST 2: Block WO insert without drawing signature...'

-- Create a die WITHOUT signed drawing
DECLARE @TestDieId UNIQUEIDENTIFIER = NEWID()
DECLARE @TestCompanyId UNIQUEIDENTIFIER = NEWID()
DECLARE @WoNumber VARCHAR(50) = 'TEST_WO_' + CAST(NEWID() AS VARCHAR(10))

-- Create test die
BEGIN TRY
    INSERT INTO engineering.dies (id, company_id, die_code, is_active, created_at, created_by, modified_at, modified_by, maintenance_section)
    VALUES (@TestDieId, @TestCompanyId, 'TEST_DIE_' + CAST(NEWID() AS VARCHAR(10)), 1, GETUTCDATE(), NEWID(), GETUTCDATE(), NEWID(), 'TEST')

    -- Try to insert WO without drawing signature (should FAIL)
    BEGIN TRANSACTION
    BEGIN TRY
        INSERT INTO maintenance.work_orders (
            id, wo_number, die_id, company_id, maintenance_type, status, priority,
            description, total_labor_hours, total_parts_cost, total_cost, created_at,
            created_by, modified_at, modified_by, is_active, maintenance_section, approved_drawing
        )
        VALUES (
            NEWID(), @WoNumber, @TestDieId, @TestCompanyId, 'preventivo', 'creada', 1,
            'Test WO - no signature', 0, 0, 0, GETUTCDATE(),
            NEWID(), GETUTCDATE(), NEWID(), 1, 'TEST', 0
        )

        COMMIT TRANSACTION
        PRINT '  [FAIL] WO insert should have been blocked but succeeded'
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION

        DECLARE @ErrorMsg VARCHAR(MAX) = ERROR_MESSAGE()
        IF @ErrorMsg LIKE '%firma%ingeniero%' OR @ErrorMsg LIKE '%signature%'
        BEGIN
            PRINT '  [PASS] WO correctly blocked - error: ' + @ErrorMsg
        END
        ELSE
        BEGIN
            PRINT '  [FAIL] WO blocked with unexpected error: ' + @ErrorMsg
        END
    END CATCH
END TRY
BEGIN CATCH
    PRINT '  [FAIL] TEST 2 setup failed: ' + ERROR_MESSAGE()
END CATCH

PRINT ''
PRINT 'TEST 3: Allow WO insert WITH drawing signature...'

-- Use @DrawingId from TEST 1 which is now signed
-- Get the die_id from the signed drawing
DECLARE @SignedDieId UNIQUEIDENTIFIER
SELECT @SignedDieId = dies_id FROM engineering.die_drawings WHERE id = @DrawingId

IF @SignedDieId IS NULL
BEGIN
    PRINT '  [SKIP] No signed drawing available from TEST 1'
    GOTO TEST4
END

DECLARE @CompanyIdForWo UNIQUEIDENTIFIER = (SELECT company_id FROM engineering.die_drawings WHERE id = @DrawingId)
DECLARE @WoNumber2 VARCHAR(50) = 'TEST_WO_' + CAST(NEWID() AS VARCHAR(10))

BEGIN TRY
    BEGIN TRANSACTION
    INSERT INTO maintenance.work_orders (
        id, wo_number, die_id, company_id, maintenance_type, status, priority,
        description, total_labor_hours, total_parts_cost, total_cost, created_at,
        created_by, modified_at, modified_by, is_active, maintenance_section, approved_drawing
    )
    VALUES (
        NEWID(), @WoNumber2, @SignedDieId, @CompanyIdForWo, 'preventivo', 'creada', 1,
        'Test WO - WITH signature', 0, 0, 0, GETUTCDATE(),
        NEWID(), GETUTCDATE(), NEWID(), 1, 'TEST', 1
    )
    COMMIT TRANSACTION

    PRINT '  [PASS] WO insert succeeded with signed drawing'
    PRINT '    WO Number: ' + @WoNumber2
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION
    PRINT '  [FAIL] WO insert failed: ' + ERROR_MESSAGE()
END CATCH

TEST4:
PRINT ''
PRINT 'TEST 4: Verify audit trail captured...'

DECLARE @AuditCount INT = (
    SELECT COUNT(*)
    FROM audit.audit_ledger
    WHERE entity_type = 'DRAWING'
      AND action = 'SIGNED_BY_ENGINEER'
      AND entity_id = @DrawingId
      AND details LIKE '%Drawing approved%'
)

IF @AuditCount > 0
BEGIN
    PRINT '  [PASS] Audit trail recorded'
    PRINT '    Audit records: ' + CAST(@AuditCount AS VARCHAR(10))

    SELECT TOP 1 'Audit Detail:' AS type, timestamp, action, details
    FROM audit.audit_ledger
    WHERE entity_type = 'DRAWING' AND action = 'SIGNED_BY_ENGINEER' AND entity_id = @DrawingId
    ORDER BY timestamp DESC
END
ELSE
BEGIN
    PRINT '  [FAIL] No audit records found'
END

PRINT ''
PRINT '========== TEST SUITE COMPLETE =========='
GO
