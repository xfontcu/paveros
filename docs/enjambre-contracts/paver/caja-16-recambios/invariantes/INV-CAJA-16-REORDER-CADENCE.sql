-- INV-CAJA-16-REORDER-CADENCE
-- Anti-spam: máx 1 draft compra por spare_part en 24h
-- Severity: MEDIUM (puede llenar Caja-05 con drafts ruido)
-- Frecuencia: cada 4h

SELECT COUNT(*) AS violations FROM (
  SELECT scd.material_type, COUNT(*) AS drafts_24h
  FROM procurement.supplier_comparison_drafts scd
  WHERE scd.created_at >= DATEADD(HOUR, -24, GETDATE())
    AND scd.is_demo_data = 0
  GROUP BY scd.material_type
  HAVING COUNT(*) > 1
) AS x;

-- Esperado: 0
-- Si > 0: revisar trigger reorder (probable bug)
