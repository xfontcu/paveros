-- =============================================================================
-- INV-032: CHECK constraints 100% trusted
-- =============================================================================
--   Categoria:    arquitectura
--   Severidad:    high
--   ERS seccion:  ERS-2.3
--   Biblia ref:   Biblia Arquitecto Datos cap.4 - domain constraints
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       0 (inactiva)
--
-- Descripcion:
--   Todo CHECK constraint debe estar verificado (is_not_trusted=0). Igual que FKs, un CHECK NOCHECK no se usa para query simplification ni para garantizar el invariante de dominio. | V450: excluir CHECK softlocks v430 (intencionalmente CHECK(1=0) sobre audit_ledger huÃ©rfanos) | V450c: deactivated. Reemplazada por INV-032-V2 que SÃ excluye CHECK softlocks v430 legÃ­timos.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.check_constraints WHERE (is_not_trusted=1 OR is_disabled=1) AND name NOT LIKE '%_v430_softlock'
