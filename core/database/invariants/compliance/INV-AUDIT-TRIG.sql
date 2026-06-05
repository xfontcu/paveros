-- =============================================================================
-- INV-AUDIT-TRIG: Audit triggers enabled
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    HIGH
--   ERS seccion:  -
--   Biblia ref:   V303
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Triggers cupula_audit_log + boxes deben estar enabled.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations
FROM sys.triggers
WHERE name IN (
    'TR_cupula_audit_log_modified_at',
    'TR_cupula_audit_no_delete',
    'TR_cupula_audit_no_update',
    'TR_cupula_audit_seq_hash',
    'trg_audit_dome_core_cupula_audit_log',
    'tr_boxes_audit',
    'trg_audit_nexus_boxes'
)
AND is_disabled = 1
