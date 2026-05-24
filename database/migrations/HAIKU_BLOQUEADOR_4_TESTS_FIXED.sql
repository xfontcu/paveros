-- ============================================================================
-- HAIKU BLOQUEADOR 4 VALIDATION — 4 TESTS (Fixed)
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

-- Get existing drawing
SELECT TOP 1 @DrawingId = id, @DieId = die_id
FROM engineering.die_drawings
WHERE is_active = 1 AND status IN ('borrador', 'revision')
ORDER BY created_at DESC

-- Get engineer with security_level >= 3
SELECT TOP 1 @EngineerId = sa.staff_id
FROM box00_adn.staff_assignments sa
INNER JOIN dome_iam.roles r ON sa.role_id = r.id
WHERE r.security_level >= 3 AND sa.is_active = 1 AND r.is_active = 1

IF @DrawingId IS NULL
BEGIN
    PRINT '  [SKIP] No unsigned drawing found in database'
    GOTO TEST2
END

IF @EngineerId IS NULL
BEGIN
    PRINT '  [FAIL] No engineer with security_level >= 3 found'
    GOTO TEST2
END

BEGIN TRY
    EXEC engineering.sp_approve_and_sign_drawing @DrawingId, @EngineerId, 'TEST_SIG_' + CAST(GETDATE() AS VARCHAR(20)), 'Test approval'

    DECLARE @ReviewCount INT = (SELECT COUNT(*) FROM engineering.engineering_reviews
                                WHERE drawing_id = @DrawingId AND engineer_id = @EngineerId
                                AND approval_status = 'APPROVED' AND signature IS NOT NULL AND signed_date IS NOT NULL)

    IF @ReviewCount > 0
    BEGIN
        PRINT '  [PASS] Drawing signed successfully'
        PRINT '    Drawing ID: ' + CAST(@DrawingId AS VARCHAR(36))
        PRINT '    Die ID: ' + CAST(@DieId AS VARCHAR(36))
    END
    ELSE
    BEGIN
        PRINT '  [FAIL] Review record not created'
    END
END TRY
BEGIN CATCH
    PRINT '  [FAIL] SP error: ' + ERROR_MESSAGE()
END CATCH

TEST2:
PRINT ''
PRINT 'TEST 2: Block WO insert without drawing signature...'

-- Get a die that has NO signed drawing
DECLARE @UnsignedDieId UNIQUEIDENTIFIER
DECLARE @UnsignedDrawingId UNIQUEIDENTIFIER

SELECT TOP 1 @UnsignedDieId = d.id, @UnsignedDrawingId = dd.id
FROM engineering.dies d
LEFT JOIN engineering.die_drawings dd ON d.id = dd.die_id AND dd.is_active = 1
WHERE d.is_active = 1 AND (dd.id IS NULL OR NOT EXISTS (
    SELECT 1 FROM engineering.engineering_reviews er
    WHERE er.drawing_id = dd.id AND er.approval_status = 'APPROVED'
    AND er.signature IS NOT NULL AND er.signed_date IS NOT NULL
))

IF @UnsignedDieId IS NULL
BEGIN
    PRINT '  [SKIP] No die without signed drawing found'
    GOTO TEST3
END

DECLARE @TestWoNumber VARCHAR(50) = 'TEST_WO_' + FORMAT(GETDATE(), 'yyyyMMddHHmmss')
DECLARE @TestCompanyId UNIQUEIDENTIFIER = (SELECT TOP 1 company_id FROM engineering.dies WHERE id = @UnsignedDieId)

BEGIN TRY
    BEGIN TRANSACTION TEST2_TRY
    INSERT INTO maintenance.work_orders (
        id, wo_number, die_id, company_id, maintenance_type, status, priority,
        description, total_labor_hours, total_parts_cost, total_cost, created_at,
        created_by, modified_at, modified_by, is_active, maintenance_section, approved_drawing
    )
    VALUES (
        NEWID(), @TestWoNumber, @UnsignedDieId, @TestCompanyId, 'preventivo', 'creada', 1,
        'TEST: Should be blocked', 0, 0, 0, GETUTCDATE(),
        NEWID(), GETUTCDATE(), NEWID(), 1, 'TEST', 0
    )
    COMMIT TRANSACTION TEST2_TRY
    PRINT '  [FAIL] WO insert should have been blocked but succeeded'
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION TEST2_TRY

    IF ERROR_MESSAGE() LIKE '%firma%' OR ERROR_MESSAGE() LIKE '%signature%'
    BEGIN
        PRINT '  [PASS] WO correctly blocked'
        PRINT '    Error: ' + ERROR_MESSAGE()
    END
    ELSE
    BEGIN
        PRINT '  [FAIL] Blocked with unexpected error: ' + ERROR_MESSAGE()
    END
END CATCH

TEST3:
PRINT ''
PRINT 'TEST 3: Allow WO insert WITH drawing signature...'

-- Use signed drawing from TEST 1
DECLARE @SignedCompanyId UNIQUEIDENTIFIER = (SELECT TOP 1 company_id FROM engineering.die_drawings WHERE id = @DrawingId)

IF @DrawingId IS NULL OR @DieId IS NULL
BEGIN
    PRINT '  [SKIP] No signed drawing from TEST 1'
    GOTO TEST4
END

DECLARE @TestWoNumber3 VARCHAR(50) = 'TEST_WO_' + FORMAT(GETDATE(), 'yyyyMMddHHmmss') + '_SIGNED'

BEGIN TRY
    BEGIN TRANSACTION TEST3_TRY
    INSERT INTO maintenance.work_orders (
        id, wo_number, die_id, company_id, maintenance_type, status, priority,
        description, total_labor_hours, total_parts_cost, total_cost, created_at,
        created_by, modified_at, modified_by, is_active, maintenance_section, approved_drawing
    )
    VALUES (
        NEWID(), @TestWoNumber3, @DieId, @SignedCompanyId, 'preventivo', 'creada', 1,
        'TEST: Should succeed with signature', 0, 0, 0, GETUTCDATE(),
        NEWID(), GETUTCDATE(), NEWID(), 1, 'TEST', 1
    )
    COMMIT TRANSACTION TEST3_TRY

    PRINT '  [PASS] WO insert succeeded with signed drawing'
    PRINT '    WO Number: ' + @TestWoNumber3
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION TEST3_TRY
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
)

IF @AuditCount > 0
BEGIN
    PRINT '  [PASS] Audit trail recorded'
    PRINT '    Audit records: ' + CAST(@AuditCount AS VARCHAR(10))

    SELECT TOP 3 'Recent audits:' AS status, CAST(timestamp AS VARCHAR(30)) AS cuando, action, details
    FROM audit.audit_ledger
    WHERE entity_type = 'DRAWING' AND action = 'SIGNED_BY_ENGINEER'
    ORDER BY timestamp DESC
END
ELSE
BEGIN
    PRINT '  [FAIL] No audit records found'
END

PRINT ''
PRINT '========== TEST SUITE COMPLETE =========='
GO
