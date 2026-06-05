-- =============================================================================
-- INV-AUDIT-ANOM: Anomalías críticas sin revisar
-- =============================================================================
--   Categoria:    security
--   Severidad:    critical
--   ERS seccion:  ADR-008/ADR-010
--   Biblia ref:   ADR-008.2 / ADR-010
--   Mecanismo:    SQL Agent Job PaverBD_AI_Audit_Anomaly_Scanner (cada hora) + revisión manual Director
--   Activa:       1 (activa)
--
-- Descripcion:
--   Ninguna anomalía de severidad critical puede permanecer sin revisión humana más de 24 horas. El pilar IA-Observabilidad exige HITL para decisiones críticas. | V450d: fix query devolvÃ­a 2 columnas (status+violations). Ahora solo INT.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM ai.audit_anomalies WHERE severity = 'critical' AND verdict = 'pending' AND detected_at < DATEADD(HOUR, -24, SYSUTCDATETIME())
