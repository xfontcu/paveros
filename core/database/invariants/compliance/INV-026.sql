-- =============================================================================
-- INV-026: Versiones publicadas inmutables
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    critical
--   ERS seccion:  §4
--   Biblia ref:   VDA 6.3 P6
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   work_instruction_versions con released_at NOT NULL no admite cambios en content/checksum/file_path.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM engineering.work_instruction_versions
WHERE released_at IS NOT NULL
  AND (file_checksum_sha256 IS NULL
       OR (content_html IS NULL AND content_md IS NULL))
