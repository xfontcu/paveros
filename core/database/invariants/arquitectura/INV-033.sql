-- =============================================================================
-- INV-033: company_id UNIQUEIDENTIFIER en schemas productivos
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    critical
--   ERS seccion:  ERS-3.1
--   Biblia ref:   Biblia MDM - companies_canonical
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   Tras V263 todas las columnas company_id en schemas productivos deben ser UNIQUEIDENTIFIER (no INT). Una regresion a INT rompe el modelo multi-tenant canonico de MDM (V267).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id=c.object_id JOIN sys.schemas s ON s.schema_id=t.schema_id JOIN sys.types ty ON c.user_type_id=ty.user_type_id WHERE c.name='company_id' AND ty.name='int' AND s.name IN ('production','maintenance','quality','inventory','rrhh','master','engineering','dome_core','telemetry','ai','nexus','dome_sentry','commercial')
