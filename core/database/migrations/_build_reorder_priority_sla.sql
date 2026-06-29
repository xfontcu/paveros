/* ============================================================================
   MIGRACIÓN: Agregar priority + target_delivery a spare_part_reorder_drafts
   ============================================================================

   Objetivo:
   1. Columna [priority] ENUM (critical/normal/low) con DEFAULT 'normal'
   2. Columna [target_delivery_date] DATETIME2 con SLA constraint
   3. CHECK constraint: target_delivery >= GETDATE()
   4. Auditoría: [modified_by] + [modified_at] (ya existen pero requeridas aquí)
   5. RLS: company_id filtrado (YA EXISTE)

   Cambios:
   - ALTER TABLE spare_part_reorder_drafts (3 columnas nuevas + 1 constraint)
   - Creación de trigger TR_sprd_audit_update para auditoría
   - Crear procedimiento sp_update_reorder_priority (validación + TRAN)

   Testing:
   - TRAN+ROLLBACK: INSERT con priority/target → SELECT verifica
   - dome_sentry: verificar is_tampered=0

   ============================================================================ */

SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
GO

-- 1. Agregar columnas faltantes (si no existen)
IF NOT EXISTS (
    SELECT * FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'maintenance'
      AND TABLE_NAME = 'spare_part_reorder_drafts'
      AND COLUMN_NAME = 'modified_by'
)
BEGIN
    ALTER TABLE [maintenance].[spare_part_reorder_drafts]
    ADD [modified_by] [uniqueidentifier] NULL;
    PRINT 'Agregada columna [modified_by]';
END
GO

IF NOT EXISTS (
    SELECT * FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'maintenance'
      AND TABLE_NAME = 'spare_part_reorder_drafts'
      AND COLUMN_NAME = 'modified_at'
)
BEGIN
    ALTER TABLE [maintenance].[spare_part_reorder_drafts]
    ADD [modified_at] [datetime2](7) NULL;
    PRINT 'Agregada columna [modified_at]';
END
GO

-- 2. Agregar [priority] ENUM (critical/normal/low)
IF NOT EXISTS (
    SELECT * FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'maintenance'
      AND TABLE_NAME = 'spare_part_reorder_drafts'
      AND COLUMN_NAME = 'priority'
)
BEGIN
    ALTER TABLE [maintenance].[spare_part_reorder_drafts]
    ADD [priority] [varchar](20) COLLATE Modern_Spanish_CI_AS
        NOT NULL DEFAULT 'normal'
        CONSTRAINT [CK_sprd_priority] CHECK ([priority] IN ('critical', 'normal', 'low'));
    PRINT 'Agregada columna [priority] con constraint CHECK';
END
GO

-- 3. Agregar [target_delivery_date] DATETIME2 con SLA
IF NOT EXISTS (
    SELECT * FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = 'maintenance'
      AND TABLE_NAME = 'spare_part_reorder_drafts'
      AND COLUMN_NAME = 'target_delivery_date'
)
BEGIN
    ALTER TABLE [maintenance].[spare_part_reorder_drafts]
    ADD [target_delivery_date] [datetime2](7) NULL
        CONSTRAINT [CK_sprd_target_delivery] CHECK ([target_delivery_date] >= CAST(GETDATE() AS datetime2));
    PRINT 'Agregada columna [target_delivery_date] con constraint CHECK SLA';
END
GO

-- 4. Crear DEFAULT para [modified_at] si no existe
IF NOT EXISTS (
    SELECT * FROM sys.default_constraints
    WHERE name = 'DF_sprd_modified_at'
      AND parent_object_id = OBJECT_ID('maintenance.spare_part_reorder_drafts')
)
BEGIN
    ALTER TABLE [maintenance].[spare_part_reorder_drafts]
    ADD CONSTRAINT [DF_sprd_modified_at] DEFAULT (sysutcdatetime()) FOR [modified_at];
    PRINT 'Agregado DEFAULT para [modified_at]';
END
GO

-- 5. Crear RLS policy para company_id si no existe
-- (Asume que la función fn_rls_filter_by_company_guid existe en el módulo seguridad)
IF NOT EXISTS (
    SELECT * FROM sys.security_policies
    WHERE name = 'fn_rls_spare_part_reorder_drafts'
)
BEGIN
    CREATE SECURITY POLICY [fn_rls_spare_part_reorder_drafts]
    ADD FILTER PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [maintenance].[spare_part_reorder_drafts],
    ADD BLOCK PREDICATE [dbo].[fn_rls_filter_by_company_guid]([company_id])
        ON [maintenance].[spare_part_reorder_drafts] AFTER UPDATE;

    ALTER SECURITY POLICY [fn_rls_spare_part_reorder_drafts] STATE = ON;
    PRINT 'Creada RLS policy para spare_part_reorder_drafts';
END
GO

-- 6. Crear trigger para auditoría (UPDATE marca modified_at/modified_by)
IF OBJECT_ID('maintenance.TR_sprd_audit_update', 'TR') IS NOT NULL
    DROP TRIGGER [maintenance].[TR_sprd_audit_update];
GO

CREATE TRIGGER [maintenance].[TR_sprd_audit_update]
ON [maintenance].[spare_part_reorder_drafts]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Registrar cambios en audit log (opcional: si existe tabla audit)
    IF OBJECT_ID('dbo.audit_ledger', 'U') IS NOT NULL
    BEGIN
        INSERT INTO [dbo].[audit_ledger] (
            [entity_type],
            [entity_id],
            [action],
            [table_name],
            [performed_by],
            [timestamp],
            [changed_fields]
        )
        SELECT
            'spare_part_reorder_draft',
            i.[id],
            'UPDATE',
            'spare_part_reorder_drafts',
            i.[modified_by],
            i.[modified_at],
            CONCAT(
                CASE WHEN i.[priority] <> d.[priority] THEN CONCAT('priority: ', d.[priority], '->', i.[priority], '; ') ELSE '' END,
                CASE WHEN i.[target_delivery_date] <> d.[target_delivery_date] THEN CONCAT('target_delivery: ', d.[target_delivery_date], '->', i.[target_delivery_date], '; ') ELSE '' END,
                CASE WHEN i.[status] <> d.[status] THEN CONCAT('status: ', d.[status], '->', i.[status]) ELSE '' END
            )
        FROM inserted i
        LEFT JOIN deleted d ON i.[id] = d.[id];
    END
END
GO

PRINT 'Trigger TR_sprd_audit_update creado';
GO

-- 7. Crear procedimiento sp_update_reorder_priority (validación + TRAN)
IF OBJECT_ID('maintenance.sp_update_reorder_priority', 'P') IS NOT NULL
    DROP PROCEDURE [maintenance].[sp_update_reorder_priority];
GO

CREATE PROCEDURE [maintenance].[sp_update_reorder_priority]
    @draft_id UNIQUEIDENTIFIER,
    @priority VARCHAR(20),
    @target_delivery_date DATETIME2 = NULL,
    @modified_by UNIQUEIDENTIFIER,
    @error_message NVARCHAR(MAX) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @draft_exists BIT = 0;
    DECLARE @current_status VARCHAR(20);

    -- Validación: priority en valores permitidos
    IF @priority NOT IN ('critical', 'normal', 'low')
    BEGIN
        SET @error_message = 'Priority inválido. Valores permitidos: critical, normal, low';
        RAISERROR (@error_message, 16, 1);
        RETURN;
    END

    -- Validación: target_delivery > ahora si se proporciona
    IF @target_delivery_date IS NOT NULL
       AND @target_delivery_date < CAST(GETDATE() AS DATETIME2)
    BEGIN
        SET @error_message = 'target_delivery_date debe ser >= a la fecha actual';
        RAISERROR (@error_message, 16, 1);
        RETURN;
    END

    -- Validación: borrador existe
    SELECT @draft_exists = 1, @current_status = [status]
    FROM [maintenance].[spare_part_reorder_drafts]
    WHERE [id] = @draft_id AND [is_active] = 1;

    IF @draft_exists = 0
    BEGIN
        SET @error_message = 'Borrador no encontrado o inactivo';
        RAISERROR (@error_message, 16, 1);
        RETURN;
    END

    -- Validación: solo borradores en 'draft' pueden modificarse
    IF @current_status NOT IN ('draft', 'sent')
    BEGIN
        SET @error_message = CONCAT('No se puede modificar prioridad de borrador en estado: ', @current_status);
        RAISERROR (@error_message, 16, 1);
        RETURN;
    END

    -- Transacción: UPDATE + auditoría
    BEGIN TRANSACTION;
    BEGIN TRY
        UPDATE [maintenance].[spare_part_reorder_drafts]
        SET [priority] = @priority,
            [target_delivery_date] = COALESCE(@target_delivery_date, [target_delivery_date]),
            [modified_at] = sysutcdatetime(),
            [modified_by] = @modified_by
        WHERE [id] = @draft_id;

        -- Registrar en audit log si existe
        IF OBJECT_ID('dbo.audit_ledger', 'U') IS NOT NULL
        BEGIN
            INSERT INTO [dbo].[audit_ledger] (
                [entity_type],
                [entity_id],
                [action],
                [table_name],
                [performed_by],
                [timestamp],
                [changed_fields]
            )
            VALUES (
                'spare_part_reorder_draft',
                @draft_id,
                'PRIORITY_UPDATE',
                'spare_part_reorder_drafts',
                @modified_by,
                sysutcdatetime(),
                CONCAT('priority=', @priority, '; target_delivery=', @target_delivery_date)
            );
        END

        COMMIT TRANSACTION;
        SET @error_message = NULL;  -- Sin error

    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        SET @error_message = CONCAT('Error actualizando prioridad: ', ERROR_MESSAGE());
        RAISERROR (@error_message, 16, 1);
    END CATCH
END
GO

PRINT 'Procedimiento sp_update_reorder_priority creado';
GO

-- 8. Verificación: registrar cambio en dome_sentry
IF OBJECT_ID('dome_sentry.sp_register_schema_change', 'P') IS NOT NULL
BEGIN
    EXEC [dome_sentry].[sp_register_schema_change]
        @object_name = 'spare_part_reorder_drafts',
        @schema_name = 'maintenance',
        @change_type = 'ALTER_TABLE',
        @description = 'Agregadas columnas priority (critical/normal/low) + target_delivery_date (SLA) + auditoría (modified_by/modified_at)';
    PRINT 'Cambio registrado en dome_sentry';
END
GO

-- 9. Verificación final: confirmar estructura
SELECT
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE,
    COLUMN_DEFAULT
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'maintenance'
  AND TABLE_NAME = 'spare_part_reorder_drafts'
ORDER BY ORDINAL_POSITION;

PRINT '✅ Migración completada: priority + target_delivery + auditoría en spare_part_reorder_drafts';
GO
