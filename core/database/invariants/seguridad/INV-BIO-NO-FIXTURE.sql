-- =============================================================================
-- INV-BIO-NO-FIXTURE: Sin test fixtures biomÃ©tricos en BD
-- =============================================================================
--   Categoria:    seguridad
--   Severidad:    HIGH
--   ERS seccion:  -
--   Biblia ref:   -
--   Mecanismo:    invariant_query
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cualquier credential_id con public_key/public_key_cose conocido como test (Hello, 0x4869, etc.) es violation. Director #44 BiometrÃ­a 2026-05-27.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM security.biometric_signatures WHERE public_key_cose IN (CAST('Hello' AS varbinary(MAX)), CAST('test' AS varbinary(MAX)), 0x4869)
