-- =============================================================================
-- INV-LIFECYCLE-INTERVENTION-PREVENTIVE-RATIO: Ratio mantenimiento preventivo/total >= 60% (IATF Â§8.5.1 TPM KPI)
-- =============================================================================
--   Categoria:    mantenimiento
--   Severidad:    HIGH
--   ERS seccion:  IATF Â§8.5.1
--   Biblia ref:   V619 Director 2026-05-31 Concilio TOP#9 Mantenimiento TPM
--   Mecanismo:    Query mensual Â· Dashboard TPM Â· Alerta IA Tier-1 Mantenimiento
--   Activa:       1 (activa)
--
-- Descripcion:
--   El porcentaje de intervenciones de tipo preventivo, predictivo o basado en condiciÃ³n sobre el total de intervenciones (Ãºltimos 90 dÃ­as) debe ser >= 0.60. Un ratio inferior indica predominio de mantenimiento reactivo (correctivo), incompatible con IATF Â§8.5.1 TPM objetivo.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE   WHEN COUNT(*) = 0 THEN 0   WHEN CAST(SUM(CASE WHEN intervention_type IN ('preventive','predictive','condition_based')        THEN 1 ELSE 0 END) AS DECIMAL(10,4)) / COUNT(*) < 0.60 THEN 1   ELSE 0 END AS violations FROM engineering.component_lifecycle_log WHERE intervention_type IN ('corrective','preventive','predictive','condition_based')   AND created_at >= DATEADD(DAY, -90, SYSUTCDATETIME())
