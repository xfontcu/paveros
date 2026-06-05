-- =============================================================================
-- INV-TEMPORAL-COVERAGE: ADR-026 cobertura system-versioning por dominio
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   ADR-026 + V574 primer dominio
--   Mecanismo:    Tablas contractuales deben tener temporal_type=2.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Mide cobertura system-versioning sobre dominios obligatorios ADR-026 (procurement contractual, accounting, financial, rrhh.empleados, compliance, etc.). Hoy: V574 cubre primeros 2/N contractuales. Roadmap V575-V578 completarÃ¡ otros dominios.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT_BIG(*) AS violations FROM sys.tables t JOIN sys.schemas s ON s.schema_id=t.schema_id WHERE s.name='procurement'   AND t.name IN ('purchase_orders','subcontract_orders')   AND t.temporal_type <> 2
