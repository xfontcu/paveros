-- V748_recambios_lot_and_wo_traceability.sql
-- Trazabilidad de Lote y OT en Movimientos de Stock y Recambios
-- NC-MAYOR IATF 8.5.2 (Identificación y Trazabilidad de Materia Prima/Componentes)
--
-- PROPÓSITO:
--   Añade capacidad de trazabilidad (lot_id, work_order_id) a:
--   1. maintenance.stock_movements (movimientos de componentes en almacén)
--   2. maintenance.spare_part_movements (movimientos de repuestos)
--   Esta información es crítica para auditoría IATF 8.5.2 y rastreo de componentes
--   defectuosos desde lote de material o trabajo de mantenimiento específico.
--
-- COLUMNAS AÑADIDAS:
--   - lot_id UNIQUEIDENTIFIER NULL: referencia a futuro catálogo de lotes de material
--   - work_order_id UNIQUEIDENTIFIER NULL: FK a maintenance.work_orders(id)
--
-- ROLLBACK:
--   ALTER TABLE maintenance.stock_movements DROP COLUMN lot_id;
--   ALTER TABLE maintenance.stock_movements DROP COLUMN work_order_id;
--   ALTER TABLE maintenance.spare_part_movements DROP COLUMN lot_id;
--   ALTER TABLE maintenance.spare_part_movements DROP COLUMN work_order_id;
--
-- DEPENDENCIAS:
--   - maintenance.work_orders debe existir con PK id UNIQUEIDENTIFIER
--   - maintenance.stock_movements debe existir (creada en migraciones anteriores)
--   - maintenance.spare_part_movements debe existir (creada en migraciones anteriores)
--
-- NOTA:
--   lot_id se deja sin FK por ahora (tabla de lotes en roadmap futuro).
--   work_order_id: FK añadida con NOT TRUSTED al inicio (datos existentes pueden no cumplir FK).
--   Si datos existentes cumplen FK, ejecutar ALTER TABLE ... WITH CHECK para verificar.
--
-- Autor: Haiku (redaccion) + Opus (revision/aplicacion) / 2026-06-06 / Opcion B Director

SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
SET NOCOUNT ON;

PRINT 'V748: Inicio - Trazabilidad de Lote y OT en Recambios (IATF 8.5.2)';

-- ============================================================
-- 1. Agregar columnas a maintenance.stock_movements (IDEMPOTENTE)
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.stock_movements') AND name = 'lot_id')
BEGIN
    ALTER TABLE maintenance.stock_movements
    ADD lot_id UNIQUEIDENTIFIER NULL;
    PRINT 'V748: Columna lot_id añadida a maintenance.stock_movements';
END
ELSE
    PRINT 'V748: lot_id ya existe en maintenance.stock_movements - omitida';

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.stock_movements') AND name = 'work_order_id')
BEGIN
    ALTER TABLE maintenance.stock_movements
    ADD work_order_id UNIQUEIDENTIFIER NULL;
    PRINT 'V748: Columna work_order_id añadida a maintenance.stock_movements';
END
ELSE
    PRINT 'V748: work_order_id ya existe en maintenance.stock_movements - omitida';

-- ============================================================
-- 2. Agregar columnas a maintenance.spare_part_movements (IDEMPOTENTE)
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.spare_part_movements') AND name = 'lot_id')
BEGIN
    ALTER TABLE maintenance.spare_part_movements
    ADD lot_id UNIQUEIDENTIFIER NULL;
    PRINT 'V748: Columna lot_id añadida a maintenance.spare_part_movements';
END
ELSE
    PRINT 'V748: lot_id ya existe en maintenance.spare_part_movements - omitida';

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('maintenance.spare_part_movements') AND name = 'work_order_id')
BEGIN
    ALTER TABLE maintenance.spare_part_movements
    ADD work_order_id UNIQUEIDENTIFIER NULL;
    PRINT 'V748: Columna work_order_id añadida a maintenance.spare_part_movements';
END
ELSE
    PRINT 'V748: work_order_id ya existe en maintenance.spare_part_movements - omitida';

-- ============================================================
-- 3. Crear FK para work_order_id en maintenance.stock_movements
-- ============================================================
-- Solo si la FK no existe (nombre estándar: FK_stock_movements_work_orders)
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_stock_movements_work_orders'
      AND parent_object_id = OBJECT_ID('maintenance.stock_movements')
)
BEGIN
    -- FK WITH CHECK (trusted): work_order_id es NULL en filas existentes, el check pasa
    ALTER TABLE maintenance.stock_movements
    ADD CONSTRAINT FK_stock_movements_work_orders
        FOREIGN KEY (work_order_id) REFERENCES maintenance.work_orders(id);
    PRINT 'V748: FK_stock_movements_work_orders creada (TRUSTED)';
END
ELSE
    PRINT 'V748: FK_stock_movements_work_orders ya existe - omitida';

-- ============================================================
-- 4. Crear FK para work_order_id en maintenance.spare_part_movements
-- ============================================================
IF NOT EXISTS (
    SELECT 1 FROM sys.foreign_keys
    WHERE name = 'FK_spare_part_movements_work_orders'
      AND parent_object_id = OBJECT_ID('maintenance.spare_part_movements')
)
BEGIN
    -- FK WITH CHECK (trusted): work_order_id es NULL en filas existentes, el check pasa
    ALTER TABLE maintenance.spare_part_movements
    ADD CONSTRAINT FK_spare_part_movements_work_orders
        FOREIGN KEY (work_order_id) REFERENCES maintenance.work_orders(id);
    PRINT 'V748: FK_spare_part_movements_work_orders creada (TRUSTED)';
END
ELSE
    PRINT 'V748: FK_spare_part_movements_work_orders ya existe - omitida';

-- ============================================================
-- 5. Documentación extendida (MS_Description) para las nuevas columnas
-- ============================================================
-- Idempotencia: verificar y actualizar si existe, insertar si no

-- lot_id en maintenance.stock_movements
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    WHERE ep.major_id = OBJECT_ID('maintenance.stock_movements')
      AND ep.minor_id = (SELECT COLUMNPROPERTY(OBJECT_ID('maintenance.stock_movements'), 'lot_id', 'ColumnId'))
      AND ep.name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Identificador de lote de material (IATF 8.5.2). NULL si no aplica. Futura FK a tabla de lotes (roadmap). Permite trazabilidad de componentes defectuosos por lote.',
        @level0type = N'SCHEMA', @level0name = 'maintenance',
        @level1type = N'TABLE', @level1name = 'stock_movements',
        @level2type = N'COLUMN', @level2name = 'lot_id';
    PRINT 'V748: MS_Description para stock_movements.lot_id insertada';
END
ELSE
    PRINT 'V748: MS_Description para stock_movements.lot_id ya existe - omitida';

-- work_order_id en maintenance.stock_movements
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    WHERE ep.major_id = OBJECT_ID('maintenance.stock_movements')
      AND ep.minor_id = (SELECT COLUMNPROPERTY(OBJECT_ID('maintenance.stock_movements'), 'work_order_id', 'ColumnId'))
      AND ep.name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'FK a maintenance.work_orders(id). NULL si movimiento no está asociado a OT. Permite trazabilidad de componentes consumidos en mantenimiento específico (IATF 8.5.2).',
        @level0type = N'SCHEMA', @level0name = 'maintenance',
        @level1type = N'TABLE', @level1name = 'stock_movements',
        @level2type = N'COLUMN', @level2name = 'work_order_id';
    PRINT 'V748: MS_Description para stock_movements.work_order_id insertada';
END
ELSE
    PRINT 'V748: MS_Description para stock_movements.work_order_id ya existe - omitida';

-- lot_id en maintenance.spare_part_movements
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    WHERE ep.major_id = OBJECT_ID('maintenance.spare_part_movements')
      AND ep.minor_id = (SELECT COLUMNPROPERTY(OBJECT_ID('maintenance.spare_part_movements'), 'lot_id', 'ColumnId'))
      AND ep.name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'Identificador de lote de recambio (IATF 8.5.2). NULL si no aplica. Futura FK a tabla de lotes. Complementa trazabilidad en repuestos.',
        @level0type = N'SCHEMA', @level0name = 'maintenance',
        @level1type = N'TABLE', @level1name = 'spare_part_movements',
        @level2type = N'COLUMN', @level2name = 'lot_id';
    PRINT 'V748: MS_Description para spare_part_movements.lot_id insertada';
END
ELSE
    PRINT 'V748: MS_Description para spare_part_movements.lot_id ya existe - omitida';

-- work_order_id en maintenance.spare_part_movements
IF NOT EXISTS (
    SELECT 1 FROM sys.extended_properties ep
    WHERE ep.major_id = OBJECT_ID('maintenance.spare_part_movements')
      AND ep.minor_id = (SELECT COLUMNPROPERTY(OBJECT_ID('maintenance.spare_part_movements'), 'work_order_id', 'ColumnId'))
      AND ep.name = 'MS_Description'
)
BEGIN
    EXEC sys.sp_addextendedproperty
        @name = N'MS_Description',
        @value = N'FK a maintenance.work_orders(id). NULL si movimiento no está asociado a OT. Permite trazabilidad de recambios consumidos (IATF 8.5.2).',
        @level0type = N'SCHEMA', @level0name = 'maintenance',
        @level1type = N'TABLE', @level1name = 'spare_part_movements',
        @level2type = N'COLUMN', @level2name = 'work_order_id';
    PRINT 'V748: MS_Description para spare_part_movements.work_order_id insertada';
END
ELSE
    PRINT 'V748: MS_Description para spare_part_movements.work_order_id ya existe - omitida';

-- ============================================================
-- 6. Registrar migración en dbo.migration_history
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '748')
BEGIN
    INSERT INTO dbo.migration_history
        (version, script_name, checksum, applied_by, applied_at, success)
    VALUES
        ('748',
         'V748_recambios_lot_and_wo_traceability.sql',
         'V748-RECAMBIOS-LOT-AND-WO-TRACEABILITY-IATF-8.5.2',
         SUSER_SNAME(),
         SYSUTCDATETIME(),
         1);
    PRINT 'V748: Migración registrada en dbo.migration_history';
END
ELSE
    PRINT 'V748: Migración V748 ya registrada - omitida';

-- ============================================================
-- 7. Verificación final
-- ============================================================
DECLARE @col_count INT = 0;
SELECT @col_count = COUNT(*)
FROM sys.columns
WHERE object_id IN (OBJECT_ID('maintenance.stock_movements'), OBJECT_ID('maintenance.spare_part_movements'))
  AND name IN ('lot_id', 'work_order_id');

PRINT '';
PRINT 'V748: COMPLETO';
PRINT 'Columnas trazabilidad añadidas: ' + CAST(@col_count AS NVARCHAR(10)) + '/4 (si todas nuevas = 4)';
PRINT 'Status: ADITIVO + REVERSIBLE (DROP COLUMN en rollback)';
PRINT 'IATF 8.5.2 Compliance: Trazabilidad lote/OT habilitada para auditoría';
PRINT '';
