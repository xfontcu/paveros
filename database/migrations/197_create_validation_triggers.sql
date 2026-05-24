-- Migration 197: Crear triggers de validacion
-- Objetivo: Prevenir errores de usuario en operaciones criticas
-- Garantia: Business rules enforced en BD, no solo app

PRINT '[197] Creando triggers de validacion'

-- TRIGGER 1: Evitar escritura directa en staff (solo via app/RRHH module)
BEGIN TRY
    DROP TRIGGER [box00_adn].[tr_prevent_staff_direct_insert]
END TRY
BEGIN CATCH
END CATCH

CREATE TRIGGER [box00_adn].[tr_prevent_staff_direct_insert]
ON [box00_adn].[staff] INSTEAD OF INSERT, UPDATE, DELETE
AS BEGIN
    SET NOCOUNT ON
    DECLARE @msg VARCHAR(500) = 'Changes to staff must go through HR module. Direct SQL edits not allowed to preserve audit trail.'
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION
    THROW 50001, @msg, 1
END

-- TRIGGER 2: Audit automatico en cambios de work_orders (trazabilidad)
BEGIN TRY
    DROP TRIGGER [maintenance].[tr_audit_work_orders]
END TRY
BEGIN CATCH
END CATCH

CREATE TRIGGER [maintenance].[tr_audit_work_orders]
ON [maintenance].[work_orders] AFTER INSERT, UPDATE
AS BEGIN
    SET NOCOUNT ON
    INSERT INTO [compliance].[audit_trail] (
        [table_name], [operation], [record_id], [changed_by], [changed_at], [change_context]
    )
    SELECT
        'work_orders' as [table_name],
        CASE WHEN EXISTS(SELECT 1 FROM deleted) THEN 'UPDATE' ELSE 'INSERT' END as [operation],
        COALESCE(i.id, d.id) as [record_id],
        SUSER_NAME() as [changed_by],
        SYSUTCDATETIME() as [changed_at],
        CONCAT('Status: ', i.status, ', Priority: ', i.priority) as [change_context]
    FROM inserted i
    LEFT JOIN deleted d ON i.id = d.id
END

-- TRIGGER 3: Validar que produccion_orders tenga lineas antes de marcar completed
BEGIN TRY
    DROP TRIGGER [production].[tr_validate_po_completion]
END TRY
BEGIN CATCH
END CATCH

CREATE TRIGGER [production].[tr_validate_po_completion]
ON [production].[production_orders] INSTEAD OF UPDATE
AS BEGIN
    SET NOCOUNT ON

    DECLARE @po_id INT
    DECLARE @status VARCHAR(50)

    SELECT @po_id = id, @status = production_status FROM inserted

    -- Validar: Si status = 'completed', debe existir al menos 1 linea completada
    IF @status = 'completed'
    BEGIN
        IF NOT EXISTS (
            SELECT 1 FROM [production].[production_order_lines] pol
            WHERE pol.production_order_id = @po_id AND pol.status IN ('completed', 'shipped')
        )
        BEGIN
            THROW 50002, 'Cannot mark PO as completed: no completed lines', 1
        END
    END

    -- Si pasa validacion, hacer el UPDATE
    UPDATE [production].[production_orders]
    SET [production_status] = @status,
        [modified_at] = SYSUTCDATETIME(),
        [modified_by] = SUSER_NAME()
    WHERE [id] = @po_id
END

-- TRIGGER 4: Prevenir stock negativo automaticamente
BEGIN TRY
    DROP TRIGGER [maintenance].[tr_prevent_negative_stock]
END TRY
BEGIN CATCH
END CATCH

CREATE TRIGGER [maintenance].[tr_prevent_negative_stock]
ON [maintenance].[spare_part_movements] INSTEAD OF INSERT
AS BEGIN
    SET NOCOUNT ON

    DECLARE @comp_id INT
    DECLARE @qty DECIMAL
    DECLARE @current_qty DECIMAL
    DECLARE @reason VARCHAR(100)

    SELECT @comp_id = component_instance_id, @qty = quantity_units, @reason = movement_reason FROM inserted

    SELECT @current_qty = current_quantity FROM [maintenance].[spare_part_inventory] WHERE id = @comp_id

    -- Si seria stock negativo, rechazar
    IF @current_qty - @qty < 0
    BEGIN
        THROW 50003, CONCAT('Stock unavailable. Have: ', @current_qty, ', Requested: ', @qty), 1
    END

    -- Si es salida (qty negativa), auto-actualizar inventory
    IF @qty < 0
    BEGIN
        UPDATE [maintenance].[spare_part_inventory]
        SET [current_quantity] = [current_quantity] + @qty
        WHERE [id] = @comp_id
    END

    -- Insert el movement
    INSERT INTO [maintenance].[spare_part_movements] SELECT * FROM inserted
END

PRINT '[197] Triggers de validacion creados exitosamente'
