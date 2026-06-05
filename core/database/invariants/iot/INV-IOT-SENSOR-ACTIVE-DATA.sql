-- =============================================================================
-- INV-IOT-SENSOR-ACTIVE-DATA: Sensor IoT activo sin datos en Ãºltimas 24 h
-- =============================================================================
--   Categoria:    iot
--   Severidad:    MEDIUM
--   ERS seccion:  BD
--   Biblia ref:   V627 Director 2026-05-31 Concilio TOP #6 ISO 13374
--   Mecanismo:    Invariante nightly + worker IoT monitoring
--   Activa:       1 (activa)
--
-- Descripcion:
--   Toda asignaciÃ³n sensor-componente activa debe registrar last_data_received_at dentro de las Ãºltimas 24 horas. Un sensor sin data puede indicar desconexiÃ³n, fallo hardware o brecha en el pipeline OPC-UA. ISO 13374 Â§6.2 exige continuidad de la cadena de adquisiciÃ³n. Advisory â€” no bloquea operaciÃ³n pero dispara alerta en dashboard IoT.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT COUNT(*) AS violations FROM iot.component_sensor_assignments WHERE is_active = 1   AND (last_data_received_at IS NULL     OR last_data_received_at < DATEADD(HOUR, -24, SYSUTCDATETIME()))
