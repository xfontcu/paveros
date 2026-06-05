-- =============================================================================
-- INV-IOT-FEATURES-FRESH: ai.component_features no debe tener registros obsoletos > 48 h
-- =============================================================================
--   Categoria:    iot
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   V628 Director 2026-05-31 Concilio TOP #6 ISO 13374 predictive
--   Mecanismo:    Invariante nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   Las features ML de instancias activas con sensores asignados deben actualizarse al menos cada 48 horas. Features obsoletas implican que el worker IoT estÃ¡ caÃ­do o el pipeline ingest ha fallado. Un RUL calculado hace >48h no es fiable para decisiones de recambio. Advisory â€” no bloquea operaciÃ³n pero genera alerta en ai.norm_alerts.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(DISTINCT ci.id) AS violations FROM engineering.component_instances ci INNER JOIN iot.component_sensor_assignments csa     ON csa.component_instance_id = ci.id AND csa.is_active = 1 WHERE ci.is_active = 1   AND NOT EXISTS (    SELECT 1 FROM ai.component_features cf     WHERE cf.component_instance_id = ci.id       AND cf.window_hours = 24       AND cf.computed_at >= DATEADD(HOUR, -48, SYSUTCDATETIME())  )
