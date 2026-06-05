-- INV-CAJA-16-WEAR-A-STOCK
-- ISO 22301 §8.4 BCP: componentes wear_class A deben mantener stock >= safety_stock
-- Severity: HIGH
-- Frecuencia: cada 4h
-- Worker bcp_health_monitor (Worker 18) consume este invariante

SELECT COUNT(*) AS violations
FROM master.spare_parts sp
WHERE sp.is_active = 1
  AND sp.is_demo_data = 0
  AND sp.wear_class = 'A'
  AND sp.current_stock < sp.safety_stock;

-- Esperado: 0
-- Si > 0: cada violación → action_item P1 reorder draft urgente
