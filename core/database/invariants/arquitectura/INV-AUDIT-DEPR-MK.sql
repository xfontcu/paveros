-- =============================================================================
-- INV-AUDIT-DEPR-MK: Las 4 audit_ledger no-canÃ³nicas estÃ¡n marcadas como deprecated
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    LOW
--   ERS seccion:  ADR-020
--   Biblia ref:   V430
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   audit.audit_ledger, maintenance.audit_ledger, compliance.audit_ledger y dome_audit.audit_log deben llevar extended_property audit_ledger_deprecated_by_v430 = 'dbo.audit_ledger'. Si falta, devs nuevos no verÃ¡n que estÃ¡n deprecated.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT (4 - COUNT(*)) AS violations FROM sys.extended_properties ep WHERE ep.name = 'audit_ledger_deprecated_by_v430' AND ep.class = 1 AND ep.minor_id = 0 AND ep.major_id IN (  ISNULL(OBJECT_ID('audit.audit_ledger'),0),  ISNULL(OBJECT_ID('maintenance.audit_ledger'),0),  ISNULL(OBJECT_ID('compliance.audit_ledger'),0),  ISNULL(OBJECT_ID('dome_audit.audit_log'),0))
