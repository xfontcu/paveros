-- =============================================================================
-- INV-DEVICE-BOX-COV: Devices trusted deben tener box_id asignado
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    LOW
--   ERS seccion:  BD
--   Biblia ref:   DT-ADR025-05 cierre V569
--   Mecanismo:    Devices trusted con box_id IS NULL son tolerados hasta H3.
--   Activa:       0 (inactiva)
--
-- Descripcion:
--   Forense H3 enjambre â€” todo device trusted debe estar mapeado a su caja departamental. Hoy: 0% cobertura (devices histÃ³ricos sin box). Esperado: crecimiento conforme ADR-025 H3 POC empiece a registrar devices por caja. NO bloqueante hasta H3.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT_BIG(*) AS violations FROM dome_iam.device_fingerprints WHERE is_trusted = 1 AND box_id IS NULL   AND last_seen_at > DATEADD(DAY, -90, GETDATE())
