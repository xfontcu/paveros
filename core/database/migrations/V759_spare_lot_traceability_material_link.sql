/* ============================================================================
   V759 - Enlace de trazabilidad de lote material en cadena de recambios - IATF
   ----------------------------------------------------------------------------
   Hallazgo (lectura SSMS read-only 2026-06-09):
     - maintenance.spare_part_lot_traceability NO tiene FK al lote material:
       solo production_lot NVARCHAR (texto libre, validado por regex en backend).
     - maintenance.spare_part_movements.lot_id UNIQUEIDENTIFIER existe pero
       SIN FOREIGN KEY a materials.material_lots (columna huerfana-capaz; 0 filas
       la usan hoy, por lo que anadir el FK es seguro sin limpieza previa).
     - IATF 8.5.2 (trazabilidad / soporte a recall) exige cadena verificable
       cuna-a-tumba: recambio -> lote de material de origen.

   Esta migracion cierra la NC1 a nivel BD de forma ADITIVA y SIN REGRESION:
     1. Anade material_lot_id UNIQUEIDENTIFIER NULL a spare_part_lot_traceability
        (conserva production_lot como referencia humana; el nuevo campo es el
        enlace duro al lote real cuando exista).
     2. Crea FK opcionales (NOCHECK sobre datos existentes) hacia
        materials.material_lots para movements.lot_id y para el nuevo
        traceability.material_lot_id. NULL permitido -> sin romper las 92
        filas de movements ni las 0 de traceability actuales.
     3. Indices de apoyo para consultas de recall por lote.

   NO popula datos (linea roja: no fabricar evidencia). El backend debera
   empezar a poblar estos campos (fix de codigo aparte).

   Convencion (calcada de V758): idempotente, ASCII-only, SET NOCOUNT ON,
   batches GO, guardas IF ... IS NULL / IF NOT EXISTS.
   ============================================================================ */
SET NOCOUNT ON;
GO

/* 1. Columna de enlace duro al lote material en la trazabilidad de recambios -- */
IF COL_LENGTH('maintenance.spare_part_lot_traceability', 'material_lot_id') IS NULL
BEGIN
  ALTER TABLE maintenance.spare_part_lot_traceability
    ADD material_lot_id UNIQUEIDENTIFIER NULL;
END
GO

/* 2. FK trazabilidad.material_lot_id -> materials.material_lots.id ------------- */
IF NOT EXISTS (
  SELECT 1 FROM sys.foreign_keys
  WHERE name = 'FK_splt_material_lot'
    AND parent_object_id = OBJECT_ID('maintenance.spare_part_lot_traceability')
)
BEGIN
  /* WITH NOCHECK: no valida filas existentes (todas NULL hoy); valida futuras */
  ALTER TABLE maintenance.spare_part_lot_traceability WITH NOCHECK
    ADD CONSTRAINT FK_splt_material_lot
    FOREIGN KEY (material_lot_id) REFERENCES materials.material_lots(id);
END
GO

/* 3. FK movements.lot_id -> materials.material_lots.id ------------------------- */
/*    spare_part_movements.lot_id ya existe (UNIQUEIDENTIFIER NULL) sin FK.       */
/*    0 filas la usan hoy -> NOCHECK no encuentra huerfanos.                      */
IF NOT EXISTS (
  SELECT 1 FROM sys.foreign_keys
  WHERE name = 'FK_spm_material_lot'
    AND parent_object_id = OBJECT_ID('maintenance.spare_part_movements')
)
BEGIN
  ALTER TABLE maintenance.spare_part_movements WITH NOCHECK
    ADD CONSTRAINT FK_spm_material_lot
    FOREIGN KEY (lot_id) REFERENCES materials.material_lots(id);
END
GO

/* 4. Indices de apoyo a consultas de recall por lote -------------------------- */
IF NOT EXISTS (
  SELECT 1 FROM sys.indexes
  WHERE name = 'IX_splt_material_lot'
    AND object_id = OBJECT_ID('maintenance.spare_part_lot_traceability')
)
BEGIN
  CREATE INDEX IX_splt_material_lot
    ON maintenance.spare_part_lot_traceability(material_lot_id)
    WHERE material_lot_id IS NOT NULL;
END
GO

IF NOT EXISTS (
  SELECT 1 FROM sys.indexes
  WHERE name = 'IX_spm_material_lot'
    AND object_id = OBJECT_ID('maintenance.spare_part_movements')
)
BEGIN
  CREATE INDEX IX_spm_material_lot
    ON maintenance.spare_part_movements(lot_id)
    WHERE lot_id IS NOT NULL;
END
GO

/* 5. Registro en migration_history (formato real: version = entero) ----------- */
IF NOT EXISTS (SELECT 1 FROM dbo.migration_history WHERE version = '759')
BEGIN
  INSERT INTO dbo.migration_history (version, script_name, applied_by, applied_at, success)
  VALUES ('759', 'V759_spare_lot_traceability_material_link.sql', SUSER_SNAME(), SYSUTCDATETIME(), 1);
END
GO
