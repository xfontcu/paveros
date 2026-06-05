-- =============================================================================
-- INV-TONNAGE-GATE-VIEW-OPS: engineering.v_tonnage_gate vista operativa
-- =============================================================================
--   Categoria:    engineering
--   Severidad:    CRITICAL
--   ERS seccion:  BD
--   Biblia ref:   V587 Concilio Bloque A Experto 17 Jefe Taller Prensas
--   Mecanismo:    Vista debe existir y permitir SELECT TOP 1.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Gap G-A1 Concilio Forense: vista v_tonnage_gate consolida verdict semÃ¡foro prensas. Si deja de existir el frontend TonnageGateDashboard rompe Y se pierde guard rail seguridad.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN OBJECT_ID('engineering.v_tonnage_gate') IS NULL THEN 1 ELSE 0 END AS violations
