-- =============================================================================
-- INV-NO-FREE-TEXT: Zero-Typing: cero violations critical pendientes
-- =============================================================================
--   Categoria:    operations
--   Severidad:    medium
--   ERS seccion:  V444
--   Biblia ref:   feedback_zero_typing_constitutional / Norma Constitucional Director 2026-05-16
--   Mecanismo:    ai.sp_scan_zero_typing (semanal) + HITL revision Dashboard Director
--   Activa:       1 (activa)
--
-- Descripcion:
--   Invariante constitucional: ninguna columna con semantica de dominio finito (status/type/source/level) puede permanecer como texto libre sin FK. Toda violation severity=critical debe pasar a acknowledged/planned_fix/fixed o dismissed en ciclo semanal. Refleja la norma constitucional de Zero-Typing. | V459: 50 violations son deuda operativa V444 â€” refactor planificado crear master tables. Severity bajada a medium hasta sprint refactor.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM ai.zero_typing_violations
WHERE severity = 'critical'
  AND status   = 'pending';
