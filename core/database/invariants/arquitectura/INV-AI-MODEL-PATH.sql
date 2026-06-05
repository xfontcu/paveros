-- =============================================================================
-- INV-AI-MODEL-PATH: IA predictiva: todos los modelos activos deben tener model_path poblado
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  AI.MODEL-PATH
--   Biblia ref:   Dictamen Concilio 2026-05-25 â€” Experto 3 Predictivo + Experto 9 IA, Gap #3 CRITICO
--   Mecanismo:    BD detectiva â€” expone falsa cobertura predictiva para accion Sprint B5
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cuenta modelos en ai.predictive_models con is_active=1 y model_path NULL o vacio. Resultado 0 = todos los modelos desplegados. Gap actual: 5/5 modelos activos sin path (die_wear, oee_anomaly, failure_classifier, time_estimator, quality_defect). Modelos son catalogo virtual sin deployment real.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM ai.predictive_models WHERE is_active = 1 AND (model_path IS NULL OR model_path = N'')
