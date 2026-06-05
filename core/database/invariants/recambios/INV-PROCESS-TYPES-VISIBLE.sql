-- =============================================================================
-- INV-PROCESS-TYPES-VISIBLE: engineering.process_types debe tener â‰¥5 catÃ¡logo visible login real
-- =============================================================================
--   Categoria:    recambios
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V578 fix bug dropdown dies + ADR-005 catÃ¡logo legÃ­timo
--   Mecanismo:    MÃ­nimo 5 process_types reales visibles.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Tipos de proceso universal de troquelado (Corte, EmbuticiÃ³n, EstampaciÃ³n Simple, Progresivo, Transfer) son catÃ¡logo permanente. Deben estar marcados is_demo_data=0 para que el dropdown del frontend DieDetail lÃ­nea 374 los muestre al Director en login real. Si baja de 5, investigar regresiÃ³n (V578 originÃ³ cobertura).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN COUNT(*) < 5 THEN 5 - COUNT(*) ELSE 0 END AS violations FROM engineering.process_types WHERE is_demo_data=0 AND is_active=1
