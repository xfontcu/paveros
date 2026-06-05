-- =============================================================================
-- INV-058: Partitioning phase_time_logs (deuda intencional documentada)
-- =============================================================================
--   Categoria:    operations
--   Severidad:    medium
--   ERS seccion:  GAP-H8
--   Biblia ref:   Concilio 45 expertos / DevOps cap.5
--   Mecanismo:    documented_plan
--   Activa:       0 (inactiva)
--
-- Descripcion:
--   GAP-H8 (Exp.12 Infraestructura): phase_time_logs SIN particionar. Volumen actual 5825 filas << 10M umbral de coste/beneficio. Plan listo en dbo.sp_partition_phase_time_logs y estado verificable en dbo.v_partitioning_status. Cuando el volumen supere ~10M filas, el DBA debe ejecutar el SP en ventana de mantenimiento. is_active=0 = deuda aceptada como decision arquitectonica vigente.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('dbo.sp_partition_phase_time_logs','P') IS NOT NULL AND OBJECT_ID('dbo.v_partitioning_status','V') IS NOT NULL THEN 0 ELSE 1 END
