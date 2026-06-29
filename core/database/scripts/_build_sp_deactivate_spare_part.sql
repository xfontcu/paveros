/* ============================================================================
   PROCEDURE: sp_deactivate_spare_part
   Propósito: Soft delete (is_active=0) de recambio con validación de restricciones
   - OBSESIÓN CRÍTICA: TR_spi_block_deactivate_mounted bloquea piezas montadas
   - Auditoría INMUTABLE via trigger TR_spare_parts_audit
   - Permiso L4+ verificado en API (security_level >= 4)
   - Transacción segura: SET XACT_ABORT ON en aplicador
   ============================================================================ */

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

IF NOT EXISTS (SELECT * FROM sys.objects WHERE object_id = OBJECT_ID(N'[maintenance].[sp_deactivate_spare_part]') AND type in (N'P', N'PC'))
EXEC dbo.sp_executesql @statement = N'
CREATE PROCEDURE [maintenance].[sp_deactivate_spare_part]
    @spare_id UNIQUEIDENTIFIER,
    @deactivated_by NVARCHAR(256) = NULL,
    @reason NVARCHAR(500) = NULL,
    @output_status NVARCHAR(10) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @rc INT = 0;
    DECLARE @spare_code NVARCHAR(50);
    DECLARE @current_status VARCHAR(25);
    DECLARE @mounted_die_id UNIQUEIDENTIFIER;
    DECLARE @company_id UNIQUEIDENTIFIER;

    -- Validación 1: Pieza existe y está activa
    SELECT
        @spare_code = spare_code,
        @current_status = status,
        @mounted_die_id = mounted_die_id,
        @company_id = company_id
    FROM maintenance.spare_part_inventory
    WHERE id = @spare_id AND is_active = 1;

    IF @@ROWCOUNT = 0
    BEGIN
        SET @output_status = N''NOT_FOUND'';
        RAISERROR(N''Recambio no encontrado o ya está inactivo'', 16, 1);
        RETURN 1;
    END;

    -- Validación 2: Bloquear si pieza está montada
    IF @current_status = N''montado''
    BEGIN
        SET @output_status = N''MOUNTED_BLOCKED'';
        RAISERROR(N''No se puede desactivar pieza montada. Código: %s'', 16, 1, @spare_code);
        RETURN 2;
    END;

    -- Validación 3: Registrar movimiento de desactivación (auditoría)
    BEGIN TRY
        -- Actualizar is_active=0, registrar metadata
        UPDATE maintenance.spare_part_inventory
        SET
            is_active = 0,
            modified_at = SYSUTCDATETIME(),
            modified_by = @deactivated_by
        WHERE id = @spare_id;

        -- Registrar movimiento de desactivación
        IF @reason IS NOT NULL
        BEGIN
            INSERT INTO maintenance.spare_part_movements
            (
                company_id, spare_id, movement_type, from_status, to_status,
                quantity, reason, performed_by, created_at, is_active, moved_at
            )
            VALUES
            (
                @company_id, @spare_id, N''desactivacion'', @current_status, N''inactivo'',
                0, @reason, @deactivated_by, SYSUTCDATETIME(), 1, SYSUTCDATETIME()
            );
        END;

        SET @output_status = N''SUCCESS'';
        SET @rc = 0;
    END TRY
    BEGIN CATCH
        SET @output_status = N''ERROR'';
        RAISERROR(N''Error al desactivar recambio: %s'', 16, 1, ERROR_MESSAGE());
        SET @rc = 3;
    END CATCH;

    RETURN @rc;
END
'
GO

ALTER PROCEDURE [maintenance].[sp_deactivate_spare_part]
    @spare_id UNIQUEIDENTIFIER,
    @deactivated_by NVARCHAR(256) = NULL,
    @reason NVARCHAR(500) = NULL,
    @output_status NVARCHAR(10) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @rc INT = 0;
    DECLARE @spare_code NVARCHAR(50);
    DECLARE @current_status VARCHAR(25);
    DECLARE @mounted_die_id UNIQUEIDENTIFIER;
    DECLARE @company_id UNIQUEIDENTIFIER;

    -- Validación 1: Pieza existe y está activa
    SELECT
        @spare_code = spare_code,
        @current_status = status,
        @mounted_die_id = mounted_die_id,
        @company_id = company_id
    FROM maintenance.spare_part_inventory
    WHERE id = @spare_id AND is_active = 1;

    IF @@ROWCOUNT = 0
    BEGIN
        SET @output_status = N'NOT_FOUND';
        RAISERROR(N'Recambio no encontrado o ya está inactivo', 16, 1);
        RETURN 1;
    END;

    -- Validación 2: Bloquear si pieza está montada
    IF @current_status = N'montado'
    BEGIN
        SET @output_status = N'MOUNTED_BLOCKED';
        RAISERROR(N'No se puede desactivar pieza montada. Código: %s', 16, 1, @spare_code);
        RETURN 2;
    END;

    -- Validación 3: Registrar movimiento de desactivación (auditoría)
    BEGIN TRY
        -- Actualizar is_active=0, registrar metadata
        UPDATE maintenance.spare_part_inventory
        SET
            is_active = 0,
            modified_at = SYSUTCDATETIME(),
            modified_by = @deactivated_by
        WHERE id = @spare_id;

        -- Registrar movimiento de desactivación
        IF @reason IS NOT NULL
        BEGIN
            INSERT INTO maintenance.spare_part_movements
            (
                company_id, spare_id, movement_type, from_status, to_status,
                quantity, reason, performed_by, created_at, is_active, moved_at
            )
            VALUES
            (
                @company_id, @spare_id, N'desactivacion', @current_status, N'inactivo',
                0, @reason, @deactivated_by, SYSUTCDATETIME(), 1, SYSUTCDATETIME()
            );
        END;

        SET @output_status = N'SUCCESS';
        SET @rc = 0;
    END TRY
    BEGIN CATCH
        SET @output_status = N'ERROR';
        RAISERROR(N'Error al desactivar recambio: %s', 16, 1, ERROR_MESSAGE());
        SET @rc = 3;
    END CATCH;

    RETURN @rc;
END
GO
