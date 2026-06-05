-- =============================================================================
-- INV-014: Jerarquia inmutable
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    critical
--   ERS seccion:  §1
--   Biblia ref:   Biblia
--   Mecanismo:    app_layer
--   Activa:       1 (activa)
--
-- Descripcion:
--   Maquina/Operario ? Departamento ? Empresa ? Hub Central. Sin saltos.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM master.machines m
WHERE m.is_active = 1
  AND (
      m.company_id IS NULL
      OR NOT EXISTS (
          SELECT 1 FROM nexus.boxes b
          WHERE b.company_id = m.company_id
            AND b.is_active = 1
      )
  )
