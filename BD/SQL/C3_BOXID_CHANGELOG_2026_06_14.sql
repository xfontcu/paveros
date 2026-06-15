-- ============================================================================
-- FASE C3 — Granularidad por caja en el búfer de cambios
-- Añade nexus.change_log.box_id (UNIQUEIDENTIFIER NULL), aditivo, idempotente, reversible.
-- Filas existentes quedan NULL (no son atribuibles a una caja-depto retroactivamente: el
-- log es company-scoped). El worker (C5) rellenará box_id en las filas NUEVAS.
-- Ejecutar con sqlcmd -I o SSMS.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('nexus.change_log') AND name='box_id')
BEGIN
  ALTER TABLE nexus.change_log ADD box_id UNIQUEIDENTIFIER NULL;
  PRINT '✓ Columna nexus.change_log.box_id añadida';
END
ELSE PRINT '= nexus.change_log.box_id ya existe (idempotente)';
GO

-- VERIFICACIÓN (FORMA real)
SELECT
  CASE WHEN COL_LENGTH('nexus.change_log','box_id') IS NOT NULL THEN 'SI' ELSE 'NO' END AS columna_existe,
  (SELECT t.name FROM sys.columns c JOIN sys.types t ON t.user_type_id=c.user_type_id
     WHERE c.object_id=OBJECT_ID('nexus.change_log') AND c.name='box_id') AS tipo,
  (SELECT is_nullable FROM sys.columns WHERE object_id=OBJECT_ID('nexus.change_log') AND name='box_id') AS nullable_esp1,
  (SELECT COUNT(*) FROM nexus.change_log) AS filas_existentes_intactas;
GO

/* ROLLBACK: ALTER TABLE nexus.change_log DROP COLUMN box_id;  (aditivo, sin pérdida de datos) */
