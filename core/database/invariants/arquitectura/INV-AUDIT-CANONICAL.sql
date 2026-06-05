-- =============================================================================
-- INV-AUDIT-CANONICAL: dbo.audit_ledger es el Ãºnico ledger canÃ³nico
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    HIGH
--   ERS seccion:  ADR-020
--   Biblia ref:   Forense F3+F4 (2026-05-24) â€” P0-04 + V430
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   Tras V430 canonicalizaciÃ³n, audit.audit_ledger y compliance.audit_ledger NO deben recibir nuevos INSERT (canÃ³nica = dbo.audit_ledger). dome_audit.audit_log EXCLUIDO (sistema operativo normal). maintenance.audit_ledger excluido temporalmente (40 drifts cross-schema bajo investigaciÃ³n ADR-020).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):

SELECT
  (CASE WHEN OBJECT_ID('audit.audit_ledger') IS NULL THEN 0
        ELSE ISNULL((SELECT COUNT(*) FROM audit.audit_ledger
                     WHERE created_at > ISNULL((SELECT applied_at FROM dbo.migration_history WHERE version='430'),'9999-12-31')),0)
   END)
+ (CASE WHEN OBJECT_ID('compliance.audit_ledger') IS NULL THEN 0
        ELSE ISNULL((SELECT COUNT(*) FROM compliance.audit_ledger
                     WHERE created_date > ISNULL((SELECT applied_at FROM dbo.migration_history WHERE version='430'),'9999-12-31')),0)
   END)
