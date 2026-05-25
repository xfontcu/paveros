-- V277: Fix schema mismatch en commercial.payment_entries.invoice_id FK
--
-- BUG REAL: FK_payment_entries_invoice_id apunta a commercial.internal_invoices,
-- pero el dato real (1 fila, 208120€, SEPA-GES-20260420-001, pago troquel M-2001)
-- existe en commercial.invoices. El "huérfano" no era huérfano semántico — era
-- target de FK incorrecto en el schema.
--
-- Análisis tras V270b detección INV-031:
--   - 1 payment_entry total en BD productiva
--   - 0 apuntan a internal_invoices
--   - 1 apunta a invoices (donde realmente existe)
--   - FK actual no_trust con WITH NOCHECK desde retrust fallido
--
-- Solución estructural (NO parche): redireccionar el FK a la tabla correcta.

SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
USE PaverBD;
GO

PRINT '=== V277: Fix FK target commercial.payment_entries.invoice_id ===';
GO

-- 1. Drop FK incorrecto
IF EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_payment_entries_invoice_id' AND parent_object_id=OBJECT_ID('commercial.payment_entries'))
BEGIN
    ALTER TABLE commercial.payment_entries DROP CONSTRAINT FK_payment_entries_invoice_id;
    PRINT 'OK: FK_payment_entries_invoice_id eliminado (apuntaba a internal_invoices)';
END
ELSE PRINT 'SKIP: FK ya no existe';
GO

-- 2. Crear FK correcto apuntando a commercial.invoices
ALTER TABLE commercial.payment_entries
    ADD CONSTRAINT FK_payment_entries_invoice_id
    FOREIGN KEY (invoice_id) REFERENCES commercial.invoices(id);
PRINT 'OK: FK_payment_entries_invoice_id recreado apuntando a commercial.invoices';
GO

-- 3. Forzar verificación (debe pasar — todos los pagos referencian invoices existentes)
ALTER TABLE commercial.payment_entries WITH CHECK CHECK CONSTRAINT FK_payment_entries_invoice_id;
PRINT 'OK: FK trusted (WITH CHECK CHECK CONSTRAINT)';
GO

-- 4. Verificación final
SELECT
    fk.name AS fk_name,
    OBJECT_SCHEMA_NAME(fk.referenced_object_id)+'.'+OBJECT_NAME(fk.referenced_object_id) AS new_target,
    fk.is_not_trusted,
    fk.is_disabled,
    (SELECT COUNT(*) FROM commercial.payment_entries pe WHERE pe.invoice_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM commercial.invoices i WHERE i.id=pe.invoice_id)) AS orphans_remaining
FROM sys.foreign_keys fk WHERE fk.name='FK_payment_entries_invoice_id';

PRINT '';
PRINT 'INV-031 ahora debería devolver 0 violaciones tras esta migración.';
PRINT '=== V277 COMPLETADA ===';
GO
