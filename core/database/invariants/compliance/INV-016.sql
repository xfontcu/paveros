-- =============================================================================
-- INV-016: Cadena SHA-256 monotonica
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    critical
--   ERS seccion:  §6
--   Biblia ref:   Biblia §1
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   chain_previous_hash de cada notary_validation = chain_current_hash del registro anterior.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM (
    SELECT
        chain_previous_hash,
        LAG(chain_current_hash) OVER (ORDER BY validated_at, id) AS prev_current_hash
    FROM security.notary_validations
) x
WHERE chain_previous_hash IS NOT NULL
  AND prev_current_hash IS NOT NULL
  AND chain_previous_hash <> prev_current_hash
