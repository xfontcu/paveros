-- BLOQUEADOR 4: Engineer Workflow (AFTER INSERT version, compatible con existing triggers)
-- PROMPT 6: WO no puede crearse sin drawing APROBADO + FIRMADO por ingeniero

USE [PaverBD]
GO

SET NOCOUNT ON
GO

-- ============================================================================
-- STEP 1: engineering_reviews table (si no existe)
-- ============================================================================

PRINT 'STEP 1: Creating engineering_reviews table...'

IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'engineering' AND TABLE_NAME = 'engineering_reviews'
)
BEGIN
    CREATE TABLE engineering.engineering_reviews (
        id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
        drawing_id UNIQUEIDENTIFIER NOT NULL,
        engineer_id UNIQUEIDENTIFIER NOT NULL,
        review_date DATETIME2 DEFAULT GETUTCDATE(),
        approval_status NVARCHAR(20) NOT NULL,
        signature NVARCHAR(MAX) NULL,
        signed_date DATETIME2 NULL,
        comments NVARCHAR(MAX) NULL,
        company_id INT NOT NULL DEFAULT 1,
        is_active BIT NOT NULL DEFAULT 1,

        CONSTRAINT fk_review_drawing FOREIGN KEY (drawing_id) REFERENCES engineering.die_drawings(id),
        CONSTRAINT fk_review_engineer FOREIGN KEY (engineer_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT chk_approval_status CHECK (approval_status IN ('PENDING', 'APPROVED', 'REJECTED')),
        CONSTRAINT chk_signed_date CHECK (signed_date IS NULL OR signed_date >= review_date)
    )

    CREATE INDEX idx_engineering_reviews_drawing ON engineering.engineering_reviews(drawing_id)
    CREATE INDEX idx_engineering_reviews_engineer ON engineering.engineering_reviews(engineer_id)
    CREATE INDEX idx_engineering_reviews_company ON engineering.engineering_reviews(company_id)

    PRINT '  [SUCCESS] engineering_reviews table created'
END
ELSE
BEGIN
    PRINT '  [SKIP] engineering_reviews already exists'
END

GO

-- ============================================================================
-- STEP 2: AFTER INSERT trigger (valida signature, ROLLBACK si falla)
-- ============================================================================

PRINT 'STEP 2: Creating trigger for engineer signature validation...'

IF OBJECT_ID('maintenance.trg_require_engineer_signature_on_work_order', 'TR') IS NOT NULL
    DROP TRIGGER maintenance.trg_require_engineer_signature_on_work_order
GO

CREATE TRIGGER maintenance.trg_require_engineer_signature_on_work_order
ON maintenance.work_orders
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @MissingSignature INT = 0

    -- Valida: cada WO insertado debe tener drawing con firma de ingeniero
    SELECT @MissingSignature = COUNT(*)
    FROM inserted wo
    WHERE NOT EXISTS (
        SELECT 1
        FROM engineering.die_drawings d
        INNER JOIN engineering.engineering_reviews er ON d.id = er.drawing_id
            AND er.approval_status = 'APPROVED'
            AND er.signature IS NOT NULL
            AND er.signed_date IS NOT NULL
        WHERE d.id = wo.die_id
          AND d.company_id = wo.company_id
          AND d.is_active = 1
          AND er.is_active = 1
    )

    IF @MissingSignature > 0
    BEGIN
        ROLLBACK TRANSACTION
        RAISERROR('No puede emitir orden de trabajo sin firma de ingeniero en plano aprobado', 16, 1)
        RETURN
    END

    PRINT '[SUCCESS] WO creada - Drawing firmado por ingeniero'
END
GO

-- ============================================================================
-- STEP 3: SP para firmar drawing
-- ============================================================================

PRINT ''
PRINT 'STEP 3: Creating procedure to sign approved drawing...'

IF OBJECT_ID('engineering.sp_approve_and_sign_drawing', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_approve_and_sign_drawing
GO

CREATE PROCEDURE engineering.sp_approve_and_sign_drawing
    @DrawingId UNIQUEIDENTIFIER,
    @EngineerId UNIQUEIDENTIFIER,
    @Signature NVARCHAR(MAX),
    @Comments NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON

    BEGIN TRANSACTION SignDrawing
    BEGIN TRY
        -- Valida: engineer_id debe tener security_level >= 3
        DECLARE @SecurityLevel INT = (
            SELECT MAX(r.security_level)
            FROM box00_adn.staff_assignments sa
            INNER JOIN dome_iam.roles r ON sa.role_id = r.id
            WHERE sa.staff_id = @EngineerId
              AND sa.is_active = 1
              AND r.is_active = 1
              AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
        )

        IF @SecurityLevel IS NULL OR @SecurityLevel < 3
        BEGIN
            ;THROW 50002, 'Ingeniero no autorizado para firmar planos (nivel de seguridad < 3)', 1
        END

        -- CREATE o UPDATE review record
        IF EXISTS (SELECT 1 FROM engineering.engineering_reviews WHERE drawing_id = @DrawingId AND engineer_id = @EngineerId)
        BEGIN
            UPDATE engineering.engineering_reviews
            SET approval_status = 'APPROVED',
                signature = @Signature,
                signed_date = GETUTCDATE(),
                comments = @Comments
            WHERE drawing_id = @DrawingId AND engineer_id = @EngineerId
        END
        ELSE
        BEGIN
            INSERT INTO engineering.engineering_reviews (drawing_id, engineer_id, approval_status, signature, signed_date, comments, company_id)
            SELECT @DrawingId, @EngineerId, 'APPROVED', @Signature, GETUTCDATE(), @Comments, d.company_id
            FROM engineering.die_drawings d
            WHERE d.id = @DrawingId
        END

        -- Update drawing status a 'aprobado'
        UPDATE engineering.die_drawings
        SET status = 'aprobado'
        WHERE id = @DrawingId

        -- Audit log
        INSERT INTO audit.audit_ledger (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
        SELECT 'DRAWING', @DrawingId, 'SIGNED_BY_ENGINEER', @EngineerId, GETUTCDATE(),
                'Drawing approved and signed by engineer', d.company_id
        FROM engineering.die_drawings d
        WHERE d.id = @DrawingId

        COMMIT TRANSACTION SignDrawing
        PRINT '[SUCCESS] Drawing signed and approved'
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION SignDrawing
        ;THROW
    END CATCH
END
GO

-- ============================================================================
-- STEP 4: Validation tests
-- ============================================================================

PRINT ''
PRINT 'STEP 4: Validation tests...'

IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA='engineering' AND TABLE_NAME='engineering_reviews')
    PRINT '  [PASS] engineering_reviews table exists'
ELSE
    PRINT '  [FAIL] engineering_reviews table missing'

IF OBJECT_ID('maintenance.trg_require_engineer_signature_on_work_order', 'TR') IS NOT NULL
    PRINT '  [PASS] Trigger trg_require_engineer_signature exists'
ELSE
    PRINT '  [FAIL] Trigger missing'

IF OBJECT_ID('engineering.sp_approve_and_sign_drawing', 'P') IS NOT NULL
    PRINT '  [PASS] Procedure sp_approve_and_sign_drawing exists'
ELSE
    PRINT '  [FAIL] Procedure missing'

PRINT ''
PRINT '=== BLOQUEADOR 4 IMPLEMENTATION COMPLETE ==='
GO
