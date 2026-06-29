-- sp_cancel_reorder_draft.sql
-- Stored Procedure para cancelar borradores de reorder
-- IATF §5.4 Auditoría + TRAN+ROLLBACK
-- Autor: Backend Expert
-- Fecha: 2026-06-26

USE PaverBD;
GO

-- ============================================================================
-- CREATE OR ALTER: sp_cancel_reorder_draft
-- ============================================================================
CREATE OR ALTER PROCEDURE maintenance.sp_cancel_reorder_draft
    @draft_id UNIQUEIDENTIFIER,
    @staff_id NVARCHAR(50),
    @result_code INT OUTPUT,
    @result_message NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @current_status NVARCHAR(50);
    DECLARE @company_id UNIQUEIDENTIFIER;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Validación: draft existe y está en estado 'draft'
        SELECT @current_status = status, @company_id = company_id
        FROM maintenance.spare_part_reorder_drafts
        WHERE id = @draft_id
          AND is_active = 1;

        -- Draft no existe
        IF @current_status IS NULL
        BEGIN
            SET @result_code = 404;
            SET @result_message = 'Borrador de reorder no encontrado o ya inactivo';
            ROLLBACK TRANSACTION;
            RETURN @result_code;
        END;

        -- Status no es 'draft': no se puede cancelar
        IF LOWER(@current_status) != 'draft'
        BEGIN
            SET @result_code = 400;
            SET @result_message = 'No se puede cancelar un borrador en estado ''' + @current_status +
                                  '''. Solo pueden cancelarse borradores en estado ''draft''.';
            ROLLBACK TRANSACTION;
            RETURN @result_code;
        END;

        -- 2. Cancelación con auditoría
        UPDATE maintenance.spare_part_reorder_drafts
        SET status = 'cancelled',
            modified_at = SYSDATETIME(),
            modified_by = @staff_id
        WHERE id = @draft_id
          AND is_active = 1;

        -- 3. Auditoría inmutable (si tabla existe)
        IF OBJECT_ID('dbo.audit_events', 'U') IS NOT NULL
        BEGIN
            INSERT INTO dbo.audit_events (
                entity_type, entity_id, action, performed_by,
                old_value, new_value, timestamp, company_id
            )
            VALUES (
                'spare_part_reorder_draft',
                CAST(@draft_id AS NVARCHAR(36)),
                'CANCEL',
                @staff_id,
                'draft',
                'cancelled',
                SYSDATETIME(),
                @company_id
            );
        END;

        COMMIT TRANSACTION;

        SET @result_code = 200;
        SET @result_message = 'Borrador cancelado correctamente';

    END TRY
    BEGIN CATCH
        IF XACT_STATE() > 0
            ROLLBACK TRANSACTION;

        SET @result_code = 500;
        SET @result_message = 'Error en BD: ' + ERROR_MESSAGE();
        RETURN @result_code;
    END CATCH;

    RETURN @result_code;
END;
GO

-- ============================================================================
-- SMOKE TEST: Verify SP compile + dry-run
-- ============================================================================
DECLARE @rc INT, @msg NVARCHAR(MAX);

-- Test 1: Draft no existe
EXEC maintenance.sp_cancel_reorder_draft
    @draft_id = '00000000-0000-0000-0000-000000000000',
    @staff_id = 'ADMIN01',
    @result_code = @rc OUTPUT,
    @result_message = @msg OUTPUT;

PRINT 'Test 1 (draft no existe):';
PRINT '  Code: ' + CAST(@rc AS VARCHAR(10)) + ', Expected: 404';
PRINT '  Msg: ' + @msg;
GO
