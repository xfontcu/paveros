USE [PaverBD]
GO

SET NOCOUNT ON
GO

PRINT '========== BLOQUEADOR 4 VALIDATION =========='
PRINT ''

-- TEST 1: Sign drawing
PRINT 'TEST 1: Sign drawing via SP'

DECLARE @DrawingId UNIQUEIDENTIFIER
DECLARE @EngineerId UNIQUEIDENTIFIER
DECLARE @DieId UNIQUEIDENTIFIER

SELECT TOP 1 @DrawingId = id, @DieId = die_id
FROM engineering.die_drawings
WHERE is_active = 1 AND status IN ('borrador', 'revision')

SELECT TOP 1 @EngineerId = sa.staff_id
FROM box00_adn.staff_assignments sa
INNER JOIN dome_iam.roles r ON sa.role_id = r.id
WHERE r.security_level >= 3 AND sa.is_active = 1

IF @DrawingId IS NOT NULL AND @EngineerId IS NOT NULL
BEGIN
    BEGIN TRY
        EXEC engineering.sp_approve_and_sign_drawing @DrawingId, @EngineerId, 'SIGNATURE_TEST', 'Testing'

        IF EXISTS (SELECT 1 FROM engineering.engineering_reviews
                   WHERE drawing_id = @DrawingId AND approval_status = 'APPROVED' AND signature IS NOT NULL)
            PRINT '[PASS] Drawing signed'
        ELSE
            PRINT '[FAIL] Review not created'
    END TRY
    BEGIN CATCH
        PRINT '[FAIL] ' + ERROR_MESSAGE()
    END CATCH
END
ELSE
    PRINT '[SKIP] No test data available'

PRINT ''
PRINT 'TEST 2: Block WO without signature'

DECLARE @BlockTest INT = 0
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
            id, wo_number, die_id, company_id, maintenance_type, status, priority,
            description, total_labor_hours, total_parts_cost, total_cost, created_at,
            created_by, modified_at, modified_by, is_active, maintenance_section, approved_drawing
        ) VALUES (NEWID(), 'TEST_WO_BLOCK', @BlockDieId, @BlockCompanyId, 'preventivo', 'creada', 1,
                  'TEST', 0, 0, 0, GETUTCDATE(), NEWID(), GETUTCDATE(), NEWID(), 1, 'TEST', 0)
        COMMIT
        PRINT '[FAIL] WO inserted (should have been blocked)'
    END TRY
    BEGIN CATCH
        ROLLBACK
        IF ERROR_MESSAGE() LIKE '%firma%' OR ERROR_MESSAGE() LIKE '%signature%'
            PRINT '[PASS] WO blocked correctly'
        ELSE
            PRINT '[FAIL] Wrong error: ' + ERROR_MESSAGE()
    END CATCH
END

PRINT ''
PRINT 'TEST 3: Allow WO with signature'

IF @DieId IS NOT NULL AND @DrawingId IS NOT NULL
BEGIN
    DECLARE @AllowCompanyId UNIQUEIDENTIFIER = (SELECT company_id FROM engineering.die_drawings WHERE id = @DrawingId)
    BEGIN TRY
        BEGIN TRANSACTION
        INSERT INTO maintenance.work_orders (
            id, wo_number, die_id, company_id, maintenance_type, status, priority,
            description, total_labor_hours, total_parts_cost, total_cost, created_at,
            created_by, modified_at, modified_by, is_active, maintenance_section, approved_drawing
        ) VALUES (NEWID(), 'TEST_WO_ALLOW', @DieId, @AllowCompanyId, 'preventivo', 'creada', 1,
                  'TEST', 0, 0, 0, GETUTCDATE(), NEWID(), GETUTCDATE(), NEWID(), 1, 'TEST', 1)
        COMMIT
        PRINT '[PASS] WO inserted with signature'
    END TRY
    BEGIN CATCH
        ROLLBACK
        PRINT '[FAIL] ' + ERROR_MESSAGE()
    END CATCH
END

PRINT ''
PRINT 'TEST 4: Audit trail'

IF @DrawingId IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM audit.audit_ledger
               WHERE entity_type = 'DRAWING' AND action = 'SIGNED_BY_ENGINEER' AND entity_id = @DrawingId)
        PRINT '[PASS] Audit record created'
    ELSE
        PRINT '[FAIL] No audit record'
END

PRINT ''
PRINT '========== COMPLETE =========='
GO
