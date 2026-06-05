-- =============================================================================
-- INV-SUPPLIER-VISI-COUNTRY: Proveedores VISI con country_code informado
-- =============================================================================
--   Categoria:    calidad
--   Severidad:    LOW
--   ERS seccion:  BD
--   Biblia ref:   V608 Director 2026-05-31 VISI catalog seed
--   Mecanismo:    Todos los proveedores VISI activos tienen pais declarado.
--   Activa:       1 (activa)
--
-- Descripcion:
--   Proveedores con is_visi_catalog=1 deberian tener country_code informado.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM master.suppliers WHERE is_active = 1 AND is_visi_catalog = 1 AND country_code IS NULL AND code NOT IN ('GENERAL', 'GENERAL_I', 'SIDECO', 'SISCAT', 'TVMP', 'UMC', 'VAP', 'MDL', 'VICTORIA', 'FCL')
