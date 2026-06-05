-- INV-CAJA-16-SMART-CODE
-- Director constitucional 2026-05-25: TODO spare_part activo debe tener smart-code MDCT
-- Severity: HIGH (Director firmará incumplimiento como bloqueante)
-- Frecuencia: nightly + on-demand
-- Compliance: IATF 16949 §8.5.2 trazabilidad

SELECT COUNT(*) AS violations
FROM master.spare_parts sp
WHERE sp.is_active = 1
  AND sp.is_demo_data = 0
  AND (sp.smart_code IS NULL OR LTRIM(RTRIM(sp.smart_code)) = '');

-- Esperado: 0 (en producción NORMAL)
-- Si > 0: action_item P0 + Director notificado
