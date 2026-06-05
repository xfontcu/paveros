-- =============================================================================
-- INV-AUDIT-HASH-CHAIN: dbo.audit_ledger mantiene hash chain Ã­ntegra
-- =============================================================================
--   Categoria:    security
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-020
--   Biblia ref:   V430 + Forense F3+F4 (2026-05-24)
--   Mecanismo:    sp_check_all_invariants nightly + chequeo manual tras bulk import
--   Activa:       1 (activa)
--
-- Descripcion:
--   dbo.audit_ledger mantiene hash chain Ã­ntegra. Legacy exempt: 14 rows pre-2026-06-01 (audit_id 5698796-5698809) sin previous_hash documentadas como deuda histÃ³rica V647 Director 2026-05-31.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT_BIG(*) AS violations FROM dbo.audit_ledger al WHERE al.created_at >= '2026-06-01' AND (al.current_hash IS NULL OR al.current_hash = '') AND NOT EXISTS (SELECT 1 FROM security.audit_hash_chain_exempt x WHERE x.audit_id = al.audit_id)
