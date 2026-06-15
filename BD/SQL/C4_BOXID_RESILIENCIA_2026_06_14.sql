-- ============================================================================
-- FASE C4 — Identidad de caja en las tablas de resiliencia de la cúpula
-- Añade box_id (UNIQUEIDENTIFIER NULL) a cupula_health_log y cupula_failover_log.
-- Aditivo, idempotente, reversible. Permite saber QUÉ caja late/cae (multi-nodo).
-- Ejecutar con sqlcmd -I o SSMS.
-- ============================================================================
USE PaverBD_STAGING;
GO
SET NOCOUNT ON; SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON;
GO

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_core.cupula_health_log') AND name='box_id')
  ALTER TABLE dome_core.cupula_health_log ADD box_id UNIQUEIDENTIFIER NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id=OBJECT_ID('dome_core.cupula_failover_log') AND name='box_id')
  ALTER TABLE dome_core.cupula_failover_log ADD box_id UNIQUEIDENTIFIER NULL;
GO

-- VERIFICACIÓN
SELECT 'cupula_health_log' AS tabla,
  CASE WHEN COL_LENGTH('dome_core.cupula_health_log','box_id') IS NOT NULL THEN 'SI' ELSE 'NO' END AS box_id_existe
UNION ALL
SELECT 'cupula_failover_log',
  CASE WHEN COL_LENGTH('dome_core.cupula_failover_log','box_id') IS NOT NULL THEN 'SI' ELSE 'NO' END;
GO

/* ROLLBACK:
   ALTER TABLE dome_core.cupula_health_log DROP COLUMN box_id;
   ALTER TABLE dome_core.cupula_failover_log DROP COLUMN box_id;
*/
