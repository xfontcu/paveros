-- =============================================================================
-- BLOQUEADOR_1: TRIGGER block_work_order_without_approved_drawing
-- =============================================================================
-- Objetivo: Bloquear creación/actualización de work_orders sin drawing aprobado
-- Referencia: OPUS AUDIT CRITICAL 1 (PROMPT 6)
-- Fecha: 2026-04-19
-- Ejecutor: SONNET SECURITY
-- =============================================================================

USE PaverBD
GO

-- Crear el trigger que bloquea work orders sin drawing approved
CREATE TRIGGER [maintenance].[trg_block_work_order_without_approved_drawing]
ON [maintenance].[work_orders]
AFTER INSERT, UPDATE
NOT FOR REPLICATION
AS
BEGIN
    SET NOCOUNT ON

    DECLARE @invalid_count INT = 0
    DECLARE @msg NVARCHAR(500)

    -- Validar: Si se intenta insertar/actualizar WO, DEBE tener approved_drawing = 1
    SELECT @invalid_count = COUNT(*)
    FROM inserted i
    WHERE i.approved_drawing IS NULL OR i.approved_drawing = 0

    -- Si hay work orders sin drawing aprobado, rollback
    IF @invalid_count > 0
    BEGIN
        ROLLBACK TRANSACTION
        SET @msg = 'BLOQUEADOR_1 VIOLATION: Cannot create/update work order without approved drawing (approved_drawing must be 1). Count of invalid records: ' + CAST(@invalid_count AS NVARCHAR(10))
        RAISERROR(@msg, 16, 1)
        RETURN
    END

END
GO

-- =============================================================================
-- VALIDACIONES POST-CREACIÓN
-- =============================================================================

-- 1. Verificar que el trigger fue creado
SELECT
    'TRIGGER_CREATED' AS validation,
    OBJECT_ID('maintenance.trg_block_work_order_without_approved_drawing', 'TR') AS trigger_object_id
GO

-- 2. Verificar que el trigger está habilitado y configurado correctamente
SELECT
    'TRIGGER_ENABLED' AS validation,
    name AS trigger_name,
    is_disabled,
    OBJECT_NAME(parent_id) AS parent_table,
    is_instead_of_trigger
FROM sys.triggers
WHERE name = 'trg_block_work_order_without_approved_drawing'
GO

-- 3. COMPLETION TIMESTAMP
SELECT
    'BLOQUEADOR_1_COMPLETE' AS status,
    GETUTCDATE() AS completion_timestamp,
    'maintenance.trg_block_work_order_without_approved_drawing' AS trigger_name,
    'OPUS AUDIT CRITICAL 1 (PROMPT 6 - Work Order Approved Drawing Enforcement)' AS bloqueador_reference
GO
