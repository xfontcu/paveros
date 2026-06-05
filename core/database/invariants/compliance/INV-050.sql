-- =============================================================================
-- INV-050: IFC fatigue_records 12 variables completas + OMS cross-link
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    medium
--   ERS seccion:  GAP-M8 / R1
--   Biblia ref:   Concilio 45 expertos / V26 IFC 12 vars
--   Mecanismo:    columnas + FK trusted
--   Activa:       1 (activa)
--
-- Descripcion:
--   rrhh.fatigue_records debe tener las 12 variables IFC originales V26 (cognitive_load, physical_load, hours_worked, consecutive_days, ambient_noise_db, ambient_temp_c, hydration_level, commute_distance_km, ambient_lux, ambient_co2_ppm, ambient_vibration_ms2) y FK oms_session_id trusted. Cierra Regresion R1 + GAP-M8 (Exp.42 Industria 5.0).
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT (12 - (SELECT COUNT(*) FROM sys.columns WHERE object_id=OBJECT_ID('rrhh.fatigue_records') AND name IN ('cognitive_load','physical_load','hours_worked','consecutive_days','ambient_noise_db','ambient_temp_c','hydration_level','commute_distance_km','ambient_lux','ambient_co2_ppm','ambient_vibration_ms2','oms_session_id'))) + (CASE WHEN EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name='FK_fatigue_oms_session' AND is_not_trusted=0) THEN 0 ELSE 1 END)
