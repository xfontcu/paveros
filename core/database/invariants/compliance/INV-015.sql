-- =============================================================================
-- INV-015: Notary append-only
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    critical
--   ERS seccion:  §6
--   Biblia ref:   Biblia §1 Cupula
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   security.notary_validations no admite UPDATE ni DELETE. INSTEAD OF triggers bloquean.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM sys.triggers
WHERE name IN (
    'trg_notary_no_update_or_delete',
    'trg_notary_hash_chain',
    'trg_notary_auto_timestamp'
)
AND is_disabled = 1
