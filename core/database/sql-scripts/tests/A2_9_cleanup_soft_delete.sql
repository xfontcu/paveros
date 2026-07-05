-- ============================================================================
-- A2_9_cleanup_soft_delete.sql — SEMANA 2 / EQUIPO A / A2.5 (post-testing)
-- Neutraliza el footprint mock del testing A2.1–A2.4 en tablas centrales de
-- PaverBD_STAGING sin borrar evidencia.
--
-- * production.production_orders (POs SYNCT-%): soft-delete (is_active=0) +
--   doble marca is_demo_data=1 (ADR-005). Las vistas/queries operativas
--   filtran is_active=1 => las POs mock desaparecen del plano operacional,
--   pero permanecen recuperables como evidencia Gate 2.
-- * maintenance.stock_movements: NO se toca — la tabla es append-only por
--   diseno (TR_stock_movements_no_delete / TR_stock_movements_append_only_update)
--   y el mock se construyo con pares receipt/issue identicos => impacto neto
--   en stock = 0 por item (verificado en A2.1 T1). reference_document
--   'SYNC-TEST-A21%' identifica las filas de test.
-- * Capa sync (inbound/dedup/po_history/audit_ledger_central) y
--   audit.audit_ledger: se CONSERVAN — son la evidencia de Gate 2 y el
--   ledger es append-only.
-- ============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

DECLARE @n INT;
UPDATE production.production_orders
SET is_active    = 0,
    is_demo_data = 1
WHERE po_number LIKE 'SYNCT-%'
  AND (is_active = 1 OR is_demo_data = 0);
SET @n = @@ROWCOUNT;
PRINT CONCAT('POs mock SYNCT- neutralizadas (is_active=0, is_demo_data=1): ', @n);

IF EXISTS (SELECT 1 FROM production.production_orders WHERE po_number LIKE 'SYNCT-%' AND is_active = 1)
    THROW 60900, N'cleanup: quedaron POs mock activas.', 1;

DECLARE @net INT = (
    SELECT COUNT(*)
    FROM (SELECT component_def_id
          FROM maintenance.stock_movements
          WHERE reference_document LIKE 'SYNC-TEST-A21%'
          GROUP BY component_def_id
          HAVING SUM(CASE WHEN movement_type = 'receipt' THEN quantity ELSE -quantity END) <> 0) x);
IF @net <> 0
    THROW 60901, N'cleanup: los movimientos mock no son neutros en stock.', 1;
PRINT 'PASS: movimientos mock neutros en stock (neto 0 por item, append-only respetado)';
PRINT 'A2.9 CLEANUP: COMPLETADO';
GO
