-- =============================================================================
-- INV-034: Backup verificado en ultimos 7 dias
-- =============================================================================
--   Categoria:    operations
--   Severidad:    critical
--   ERS seccion:  ERS-7.2
--   Biblia ref:   Biblia DevOps cap.3 - backup verification
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Politica DevOps cap.3: al menos un backup_test_log con result=success en los ultimos 7 dias. Sin verificacion reciente no podemos garantizar RTO/RPO.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN EXISTS (SELECT 1 FROM dome_core.backup_test_log WHERE test_date > DATEADD(DAY,-7,SYSUTCDATETIME()) AND result='success') THEN 0 ELSE 1 END
