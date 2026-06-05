-- =============================================================================
-- INV-AUDIT-IMMUT: dbo.audit_ledger triggers inmutabilidad activos
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    HIGH
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    invariant_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   Verifica que TR_audit_ledger_immutable_update + TR_audit_ledger_no_delete existen y estÃ¡n enabled. Sin ambos, audit ledger puede mutarse violando IATF SR-1.2.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT (CASE WHEN (SELECT COUNT(*) FROM sys.triggers WHERE name IN (N'TR_audit_ledger_immutable_update', N'TR_audit_ledger_no_delete') AND parent_id=OBJECT_ID(N'dbo.audit_ledger') AND is_disabled=0) = 2 THEN 0 ELSE 1 END) AS violations
