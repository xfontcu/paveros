-- =============================================================================
-- INV-CREDS-BCRYPT: admin_credentials solo bcrypt $2b/$2a/$2y
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    CRITICAL
--   ERS seccion:  ADR-009
--   Biblia ref:   Forense FORENSE-4 (2026-05-24) â€” P0-06
--   Mecanismo:    sp_check_all_invariants nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   pbkdf2 truncado 50 chars y bcrypt: prefix truncado 39 chars NO son vÃ¡lidos. Solo $2b$12$â€¦ con 60 chars cumple polÃ­tica.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM dome_sec.admin_credentials WHERE password_hash NOT LIKE '$2b$%' AND password_hash NOT LIKE '$2a$%' AND password_hash NOT LIKE '$2y$%'
