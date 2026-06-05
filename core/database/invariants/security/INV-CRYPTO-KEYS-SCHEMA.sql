-- =============================================================================
-- INV-CRYPTO-KEYS-SCHEMA: security.cryptographic_keys schema operativo (ADR-031)
-- =============================================================================
--   Categoria:    security
--   Severidad:    CRITICAL
--   ERS seccion:  BD
--   Biblia ref:   V602 ADR-031
--   Mecanismo:    Tabla debe existir.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Worker 23 cosign_rotation_monitor depende. Si DROP â†’ certs no rotados â†’ expiraciÃ³n silenciosa.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('security.cryptographic_keys') IS NULL THEN 1 ELSE 0 END AS violations
