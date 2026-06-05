-- =============================================================================
-- INV-017: WebAuthn anti-clonacion
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    critical
--   ERS seccion:  §2.C
--   Biblia ref:   Biblia
--   Mecanismo:    trigger
--   Activa:       1 (activa)
--
-- Descripcion:
--   sign_count_used de security.session_signatures debe ser estrictamente monotonico creciente respecto a sign_count del credential en security.biometric_signatures (mismo biometric_id). El trigger AFTER INSERT security.trg_ss_signcount_monotonic enforce esta regla: bloquea con RAISERROR + ROLLBACK si la insercion violaria monotonia y actualiza biometric_signatures.sign_count + last_used_at al pasar la validacion. Implementacion: WebAuthn FIDO2 anti-clonacion de credenciales criptograficas. Una credencial clonada presentaria un sign_count menor o igual al ultimo conocido por el authenticator legitimo.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN EXISTS (SELECT 1 FROM sys.triggers WHERE name = 'trg_ss_signcount_monotonic' AND parent_id = OBJECT_ID('security.session_signatures') AND is_disabled = 0) THEN 0 ELSE 1 END
