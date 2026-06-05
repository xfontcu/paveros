-- =============================================================================
-- INV-IAM-UNIQ-DIR: Rol Director (L7) asignado a exactamente 1 staff
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    critical
--   ERS seccion:  Â§ADR-009
--   Biblia ref:   ADR-009 - Rol Director unico
--   Mecanismo:    dbo.sp_check_all_invariants
--   Activa:       1 (activa)
--
-- Descripcion:
--   ADR-009 declara ROL47 Director (security_level=7) como rol unico e irrepetible. Solo el Director Xavier Fontcuberta (staff_id 006835F4-...) puede tenerlo. Asignar L7 a otro staff requiere nuevo ADR. Este invariante enforce automaticamente la regla: viola si #staff con L7 activo != 1.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT ABS(1 - COUNT(DISTINCT sa.staff_id)) FROM box00_adn.staff_assignments sa JOIN dome_iam.roles r ON r.id = sa.role_id WHERE sa.is_active = 1 AND r.is_active = 1 AND r.security_level = 7 AND sa.valid_from <= CAST(GETDATE() AS DATE) AND (sa.valid_to IS NULL OR sa.valid_to >= CAST(GETDATE() AS DATE))
