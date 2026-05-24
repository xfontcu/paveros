-- ============================================================================
-- BLOQUEADOR 4: Engineer Workflow — Drawing approval with signature [CORRECTED]
-- PROMPT 6 (Ingeniería): WO no puede crearse sin drawing APROBADO + FIRMADO
-- CORRECCIONES APLICADAS:
--   1. engineering.drawings → engineering.die_drawings (tabla correcta)
--   2. dies_id → die_id (columna correcta en work_orders)
--   3. dome_iam.users → box00_adn.staff (tabla correcta)
--   4. Añadido filtro company_id en trigger (RLS)
--   5. INNER JOIN para forzar firma obligatoria
-- ============================================================================

USE [PaverBD]
GO

SET NOCOUNT ON
GO

PRINT '=== BLOQUEADOR 4: Engineer Workflow (Drawing Signature) — CORRECTED ==='
GO

-- ============================================================================
-- STEP 1: Create engineering_reviews table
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

        -- Constraints
        CONSTRAINT fk_review_drawing FOREIGN KEY (drawing_id) REFERENCES engineering.die_drawings(id),
        CONSTRAINT fk_review_engineer FOREIGN KEY (engineer_id) REFERENCES box00_adn.staff(id),
        CONSTRAINT chk_approval_status CHECK (approval_status IN ('PENDING', 'APPROVED', 'REJECTED')),
        CONSTRAINT chk_signed_date CHECK (signed_date IS NULL OR signed_date >= review_date)
    )

    -- Index for performance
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
-- STEP 2: Create trigger to validate drawing signature on WO creation
-- ============================================================================

PRINT ''
PRINT 'STEP 2: Creating trigger for engineer signature validation...'

IF OBJECT_ID('maintenance.trg_require_engineer_signature_on_work_order', 'TR') IS NOT NULL
    DROP TRIGGER maintenance.trg_require_engineer_signature_on_work_order
GO

CREATE TRIGGER maintenance.trg_require_engineer_signature_on_work_order
ON maintenance.work_orders
INSTEAD OF INSERT
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @MissingSignature INT = 0

    -- Check if any inserted WO references drawing WITH engineer signature
    SELECT @MissingSignature = COUNT(*)
    FROM inserted wo
    WHERE NOT EXISTS (
        -- INNER JOIN pattern: drawing MUST have approved+signed review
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
        RAISERROR('No puede emitir orden de trabajo sin firma de ingeniero en plano aprobado', 16, 1)
        ROLLBACK TRANSACTION
        RETURN
    END

    -- Insert if all checks pass
    INSERT INTO maintenance.work_orders
    SELECT * FROM inserted

    PRINT '[SUCCESS] Trigger engineer signature validation activado'
END
GO

-- ============================================================================
-- STEP 3: Create stored procedure to sign drawing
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
        -- Find staff with role security_level >= 3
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
            RAISERROR('Ingeniero no autorizado para firmar planos (nivel de seguridad < 3)', 16, 1)
        END

        -- Create or update review record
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

        -- Update drawing status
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
        PRINT '[ERROR] ' + ERROR_MESSAGE()
        THROW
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
    PRINT '  [PASS] Trigger require_engineer_signature exists'
ELSE
    PRINT '  [FAIL] Trigger missing'

IF OBJECT_ID('engineering.sp_approve_and_sign_drawing', 'P') IS NOT NULL
    PRINT '  [PASS] Procedure approve_and_sign_drawing exists'
ELSE
    PRINT '  [FAIL] Procedure missing'

GO

PRINT ''
PRINT '=== BLOQUEADOR 4 COMPLETADO (CORRECTED) ==='
GO
