-- =============================================================================
-- INV-SYSADMIN-WL: Sysadmin solo en whitelist V429
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    critical
--   ERS seccion:  ADR-009
--   Biblia ref:   Forense FORENSE-3 H-R05 + V429 (2026-05-24)
--   Mecanismo:    sp_check_all_invariants nightly + scan sys.server_role_members
--   Activa:       1 (activa)
--
-- Descripcion:
--   Whitelist V429 (8): sa+2 cert internals+4 OS services+Director. Cualquier sysadmin fuera = brecha.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM sys.server_role_members rm JOIN sys.server_principals r ON rm.role_principal_id=r.principal_id JOIN sys.server_principals sp ON sp.principal_id=rm.member_principal_id WHERE r.name='sysadmin' AND sp.name NOT IN ('sa','l_certSignPolyBaseAuthorize','l_certSignSmDetach','NT Service\MSSQLSERVER','NT SERVICE\SQLSERVERAGENT','NT SERVICE\SQLWriter','NT SERVICE\Winmgmt','DOMINIO\xfontcuberta')
