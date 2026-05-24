USE [PaverBD]
GO

SET NOCOUNT ON
GO

PRINT '========== BLOQUEADOR 4 FINAL TESTS =========='
PRINT ''

-- ============================================================================
-- TEST 1: Sign drawing via SP
-- ============================================================================

PRINT 'TEST 1: Sign drawing via SP'

DECLARE @DrawingId UNIQUEIDENTIFIER
DECLARE @EngineerId UNIQUEIDENTIFIER
DECLARE @DieId UNIQUEIDENTIFIER

SELECT TOP 1 @DrawingId = id, @DieId = die_id
FROM engineering.die_drawings
WHERE is_active = 1 AND status IN ('borrador', 'revision')
ORDER BY created_at DESC

SELECT TOP 1 @EngineerId = sa.staff_id
FROM box00_adn.staff_assignments sa
INNER JOIN dome_iam.roles r ON sa.role_id = r.id
WHERE r.security_level >= 3 AND sa.is_active = 1

IF @DrawingId IS NOT NULL AND @EngineerId IS NOT NULL
BEGIN
    BEGIN TRY
        EXEC engineering.sp_approve_and_sign_drawing @DrawingId, @EngineerId, 'SIGNATURE_TEST_001', 'Bloqueador 4 test'

        IF EXISTS (SELECT 1 FROM engineering.engineering_reviews
                   WHERE drawing_id = @DrawingId AND approval_status = 'APPROVED' AND signature IS NOT NULL)
        BEGIN
            PRINT '  [PASS] Drawing signed successfully'
        END
        ELSE
        BEGIN
            PRINT '  [FAIL] Review record not created'
        END
    END TRY
    BEGIN CATCH
        PRINT '  [FAIL] SP Error: ' + ERROR_MESSAGE()
    END CATCH
END
ELSE
BEGIN
    PRINT '  [SKIP] No unsigned drawing and engineer available'
END

PRINT ''
PRINT 'TEST 2: Block WO insert without drawing signature'

DECLARE @BlockDieId UNIQUEIDENTIFIER
DECLARE @BlockCompanyId UNIQUEIDENTIFIER

SELECT TOP 1 @BlockDieId = d.id, @BlockCompanyId = d.company_id
FROM engineering.dies d
WHERE d.is_active = 1

IF @BlockDieId IS NOT NULL
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION

        INSERT INTO maintenance.work_orders (
            id, wo_number, die_id, maintenance_type, status, priority,
            description, total_labor_hours, total_parts_cost, total_cost, created_at,
            created_by, modified_at, modified_by, is_active, maintenance_section, company_id, approved_drawing
        ) VALUES (
            NEWID(), 'TEST_BLOCK_' + CONVERT(VARCHAR(10), ABS(CHECKSUM(NEWID())) % 100000),
            @BlockDieId, 'preventivo', 'creada', 1,
            'TEST - Should be blocked', 0, 0, 0, GETUTCDATE(),
            NEWID(), GETUTCDATE(), NEWID(), 1, 'TEST', @BlockCompanyId, 0
        )

        COMMIT
        PRINT '  [FAIL] WO inserted (should have been blocked)'
    END TRY
    BEGIN CATCH
        ROLLBACK
        IF ERROR_MESSAGE() LIKE '%firma%'
        BEGIN
            PRINT '  [PASS] WO correctly blocked by signature requirement'
        END
        ELSE
        BEGIN
            PRINT '  [FAIL] Unexpected error: ' + ERROR_MESSAGE()
        END
    END CATCH
END
ELSE
BEGIN
    PRINT '  [SKIP] No test die available'
END

PRINT ''
PRINT 'TEST 3: Allow WO insert WITH drawing signature'

IF @DieId IS NOT NULL AND @DrawingId IS NOT NULL
BEGIN
    DECLARE @AllowCompanyId UNIQUEIDENTIFIER = (SELECT company_id FROM engineering.die_drawings WHERE id = @DrawingId)

    BEGIN TRY
        BEGIN TRANSACTION

        INSERT INTO maintenance.work_orders (
            id, wo_number, die_id, maintenance_type, status, priority,
            description, total_labor_hours, total_parts_cost, total_cost, created_at,
            created_by, modified_at, modified_by, is_active, maintenance_section, company_id, approved_drawing
        ) VALUES (
            NEWID(), 'TEST_PASS_' + CONVERT(VARCHAR(10), ABS(CHECKSUM(NEWID())) % 100000),
            @DieId, 'preventivo', 'creada', 1,
            'TEST - With signature', 0, 0, 0, GETUTCDATE(),
            NEWID(), GETUTCDATE(), NEWID(), 1, 'TEST', @AllowCompanyId, 1
        )

        COMMIT
        PRINT '  [PASS] WO inserted successfully with signed drawing'
    END TRY
    BEGIN CATCH
        ROLLBACK
        PRINT '  [FAIL] ' + ERROR_MESSAGE()
    END CATCH
END
ELSE
BEGIN
    PRINT '  [SKIP] No signed drawing from TEST 1'
END

PRINT ''
PRINT 'TEST 4: Verify audit trail captured'

IF @DrawingId IS NOT NULL
BEGIN
    DECLARE @AuditCount INT = (
        SELECT COUNT(*)
        FROM audit.audit_ledger
        WHERE entity_type = 'DRAWING' AND action = 'SIGNED_BY_ENGINEER' AND entity_id = @DrawingId
    )

    IF @AuditCount > 0
    BEGIN
        PRINT '  [PASS] Audit trail recorded (' + CAST(@AuditCount AS VARCHAR(10)) + ' records)'
    END
    ELSE
    BEGIN
        PRINT '  [FAIL] No audit records found'
    END
END
ELSE
BEGIN
    PRINT '  [SKIP] No drawing to audit'
END

PRINT ''
PRINT '========== TESTS COMPLETE =========='
GO
