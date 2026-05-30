-- INV-CAJA-16-LOT-TRACEABILITY
-- IATF 16949 §8.5.2: trazabilidad lote obligatoria en consumo
-- Cada salida stock debe vincular work_order_id + lot_id
-- Severity: HIGH (auditor IATF lo verifica primer day)
-- Frecuencia: nightly (audit_trail última semana)

SELECT COUNT(*) AS violations
FROM maintenance.stock_movements sm
WHERE sm.movement_type IN ('consumption', 'output')
  AND sm.created_at >= DATEADD(DAY, -7, GETDATE())
  AND sm.is_demo_data = 0
  AND (sm.work_order_id IS NULL OR sm.lot_id IS NULL);

-- Esperado: 0
-- Si > 0: violation tracking IATF + Director notificado
