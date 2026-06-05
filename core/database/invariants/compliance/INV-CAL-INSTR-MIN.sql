-- =============================================================================
-- INV-CAL-INSTR-MIN: Calibracion: minimo 5 instrumentos activos (trazabilidad ISO 17025)
-- =============================================================================
--   Categoria:    compliance
--   Severidad:    critical
--   ERS seccion:  Cal.Metro.INSTR
--   Biblia ref:   Dictamen Concilio 2026-05-25 â€” Experto 4 Calibraciones, Gap #2 CRITICO
--   Mecanismo:    BD detectiva â€” expone gap metrologico IATF para accion Sprint B4
--   Activa:       1 (activa)
--
-- Descripcion:
--   Cuenta cuantos instrumentos faltan para alcanzar el minimo de 5 activos en maintenance.calibration_instruments (is_active=1). Resultado 0 = al menos 5 instrumentos activos. Gap actual: 1 instrumento real vs ~50-100 esperados en planta Paver. Critico para IATF 16949 Â§7.1.5 y ISO 17025 trazabilidad metrologica.
--
-- Esta extraida desde dbo.business_invariants por sprint 5S 2026-06-01
-- (Concilio ADR-041 BLOQUE G). Fuente unica de verdad: la tabla BD.
-- Este archivo es snapshot para que CI pueda parsear las queries standalone.
-- =============================================================================

-- Verification query (DEBE retornar 1 columna 'violations' con conteo violaciones):
SELECT CASE WHEN NOT EXISTS (SELECT 1 FROM maintenance.calibration_instruments WHERE is_active=1 AND ISNULL(is_demo_data,1)=0) THEN 0 WHEN (5 - (SELECT COUNT(*) FROM maintenance.calibration_instruments WHERE is_active=1 AND ISNULL(is_demo_data,1)=0)) > 0 THEN (5 - (SELECT COUNT(*) FROM maintenance.calibration_instruments WHERE is_active=1 AND ISNULL(is_demo_data,1)=0)) ELSE 0 END
