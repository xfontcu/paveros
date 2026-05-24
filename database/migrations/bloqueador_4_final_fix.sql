USE [PaverBD]
GO

SET NOCOUNT ON
GO

-- DROP previos
IF OBJECT_ID('maintenance.trg_require_engineer_signature_on_work_order', 'TR') IS NOT NULL
    DROP TRIGGER maintenance.trg_require_engineer_signature_on_work_order
GO

IF OBJECT_ID('engineering.sp_approve_and_sign_drawing', 'P') IS NOT NULL
    DROP PROCEDURE engineering.sp_approve_and_sign_drawing
GO

-- TRIGGER CORREGIDO (lista explícita de columnas, sin SysStartTime/SysEndTime)
PRINT 'Creating trigger with explicit column list...'
GO

CREATE TRIGGER maintenance.trg_require_engineer_signature_on_work_order
ON maintenance.work_orders
INSTEAD OF INSERT
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @MissingSignature INT = 0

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
        ;THROW 50001, 'No puede emitir orden de trabajo sin firma de ingeniero en plano aprobado', 1
    END

    INSERT INTO maintenance.work_orders (
        id, wo_number, die_id, maintenance_type, status, priority, assigned_to, scheduled_date,
        started_at, completed_at, description, root_cause, resolution, total_labor_hours,
        total_parts_cost, total_cost, created_at, created_by, modified_at, modified_by,
        is_active, of_id, component_instance_id, component_def_id, normalized_component_id,
        manufacturing_order_id, department_id, machine_id, barcode_id, estimated_minutes,
        estimated_cost_eur, actual_cost_eur, chr_snapshot_eur_hour, machine_rate_snapshot,
        project_id, maintenance_section, company_id, approved_drawing, approved_drawing_date,
        approved_by
    )
    SELECT
        id, wo_number, die_id, maintenance_type, status, priority, assigned_to, scheduled_date,
        started_at, completed_at, description, root_cause, resolution, total_labor_hours,
        total_parts_cost, total_cost, created_at, created_by, modified_at, modified_by,
        is_active, of_id, component_instance_id, component_def_id, normalized_component_id,
        manufacturing_order_id, department_id, machine_id, barcode_id, estimated_minutes,
        estimated_cost_eur, actual_cost_eur, chr_snapshot_eur_hour, machine_rate_snapshot,
        project_id, maintenance_section, company_id, approved_drawing, approved_drawing_date,
        approved_by
    FROM inserted

    PRINT '[SUCCESS] Trigger created'
END
GO

-- SP CORREGIDO
PRINT 'Creating stored procedure...'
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

        UPDATE engineering.die_drawings
        SET status = 'aprobado'
        WHERE id = @DrawingId

        INSERT INTO audit.audit_ledger (entity_type, entity_id, action, changed_by, timestamp, details, company_id)
        SELECT 'DRAWING', @DrawingId, 'SIGNED_BY_ENGINEER', @EngineerId, GETUTCDATE(),
                'Drawing approved and signed by engineer', d.company_id
        FROM engineering.die_drawings d
        WHERE d.id = @DrawingId

        COMMIT TRANSACTION SignDrawing
        PRINT '[SUCCESS] SP created'
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION SignDrawing
        ;THROW
    END CATCH
END
GO

PRINT ''
IF OBJECT_ID('maintenance.trg_require_engineer_signature_on_work_order', 'TR') IS NOT NULL
    PRINT '[PASS] Trigger exists'
ELSE
    PRINT '[FAIL] Trigger missing'

IF OBJECT_ID('engineering.sp_approve_and_sign_drawing', 'P') IS NOT NULL
    PRINT '[PASS] SP exists'
ELSE
    PRINT '[FAIL] SP missing'

PRINT '=== BLOQUEADOR 4 COMPLETED ==='
GO
