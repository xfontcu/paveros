-- =============================================================================
-- INV-IOT-PROFILE-UNIT-RANGE: iot.sensor_profiles activo requiere unidad y rango de medida
-- =============================================================================
--   Categoria:    iot
--   Severidad:    HIGH
--   ERS seccion:  BD
--   Biblia ref:   V626 Director 2026-05-31 Concilio TOP #6 ISO 13374
--   Mecanismo:    CHECK constraint CK_sensor_profiles_range + invariante nightly
--   Activa:       1 (activa)
--
-- Descripcion:
--   Todo perfil de sensor activo debe tener unidad de medida + rango mÃ­n/mÃ¡x. Sin estos datos no pueden calcularse ni alarmas ni features ML. ISO 13374 Â§5.3 exige calibraciÃ³n documentada.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM iot.sensor_profiles WHERE is_active = 1 AND (unit IS NULL OR unit = '' OR measurement_range_min IS NULL OR measurement_range_max IS NULL)
