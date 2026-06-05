-- =============================================================================
-- INV-IDX-PROP-OK: Propuestas missing-index sin revisar â‰¤30d
-- =============================================================================
--   Categoria:    operations
--   Severidad:    high
--   ERS seccion:  ADR-008/ADR-010
--   Biblia ref:   ADR-008 BD Perfecta Â§ Performance / ADR-010 IA-Observabilidad
--   Mecanismo:    SQL Agent Job PaverBD_AI_Missing_Index_Scanner (02:30) + revisiÃ³n HITL Director
--   Activa:       1 (activa)
--
-- Descripcion:
--   Ninguna propuesta de Ã­ndice nuevo (ai.index_create_proposals) puede permanecer en estado pending mÃ¡s de 30 dÃ­as. Transcurrido ese plazo sin aprobaciÃ³n/rechazo del Director, el workflow HITL estÃ¡ roto. Las propuestas se marcan 'expired' automÃ¡ticamente por ai.sp_scan_missing_indexes, pero el invariante detecta si ese mecanismo tambiÃ©n falla. | V459: fix query devolvÃ­a string PASS/FAIL ahora INT
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM ai.index_create_proposals WHERE approval_status = 'pending' AND detected_at < DATEADD(DAY, -30, SYSUTCDATETIME())
