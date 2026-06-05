-- =============================================================================
-- INV-NORM-PAVER-INTERNAL-FORMAT: master.normalized_components.paver_internal_code formato PAV-{N|F|S}-{6digits}
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V609 Director 2026-05-31 ref interna Paver
--   Mecanismo:    Todas las filas activas con paver_internal_code tienen formato valido.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Ref interna Paver debe seguir formato PAV-{N|F|S}-NNNNNN.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM master.normalized_components WHERE is_active = 1 AND paver_internal_code IS NOT NULL AND paver_internal_code NOT LIKE 'PAV-[NFS]-[0-9][0-9][0-9][0-9][0-9][0-9]'
