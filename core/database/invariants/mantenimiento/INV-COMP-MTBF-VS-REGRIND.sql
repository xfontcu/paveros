-- =============================================================================
-- INV-COMP-MTBF-VS-REGRIND: MTBF real < 70% nominal en â‰¥3 fallos consecutivos â€” revisar diseÃ±o o fabricaciÃ³n
-- =============================================================================
--   Categoria:    mantenimiento
--   Severidad:    LOW
--   ERS seccion:  ISO 55000 Â§3.2.9
--   Biblia ref:   V620 Director 2026-05-31 Concilio TOP#9 MTBF Advisory
--   Mecanismo:    Query mensual worker IA Tier-1 Â· Propuesta revisiÃ³n MTBF nominal
--   Activa:       1 (activa)
--
-- Descripcion:
--   Si un componente acumula 3 o mÃ¡s fallos con strokes_at_failure promedio inferior al 70% del mtbf_strokes_nominal declarado en diseÃ±o, el nominal probablemente estÃ¡ sobreestimado o hay un defecto recurrente. Advisory LOW: no bloquea producciÃ³n, activa tarea de revisiÃ³n ingenierÃ­a.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS candidates_needing_review FROM (   SELECT cf.die_component_id, dc.mtbf_strokes_nominal,          COUNT(*) AS fallo_count,          AVG(CAST(cf.strokes_at_failure AS DECIMAL(18,2))) AS avg_strokes   FROM engineering.component_failures cf   INNER JOIN engineering.die_components dc ON dc.id = cf.die_component_id   WHERE cf.strokes_at_failure IS NOT NULL     AND dc.mtbf_strokes_nominal IS NOT NULL     AND dc.mtbf_strokes_nominal > 0   GROUP BY cf.die_component_id, dc.mtbf_strokes_nominal   HAVING COUNT(*) >= 3      AND AVG(CAST(cf.strokes_at_failure AS DECIMAL(18,2)))          < dc.mtbf_strokes_nominal * 0.70 ) AS subq
