# 03-KPIs — Recambios / Ingenieria / Paver

## KPIs operativos Recambios

| KPI                                         | Formula                                                    | Objetivo  | Frec.    | Fuente BD                           |
|---------------------------------------------|------------------------------------------------------------|-----------|----------|-------------------------------------|
| Fill Rate                                   | peticiones_desde_stock_24h / total_peticiones * 100        | >= 95%    | Diario   | recambios.consumption_log           |
| Precision inventario fisico vs BD           | refs_ok / total_refs_invent * 100                          | >= 99%    | Mensual  | recambios.inventory_audits          |
| Stock obsoleto (>18 meses sin movimiento)   | COUNT(*) last_movement > 18 meses                          | <= 3%     | Mensual  | recambios.spare_parts               |
| Rotacion de stock                           | coste_consumo_anual / valor_stock_medio                    | 4-8 vueltas/ano | Mensual | recambios.consumption_log + costs|
| Recambios criticos con stock = 0            | COUNT(*) WHERE is_critical=1 AND stock=0                   | = 0       | Diario   | recambios.spare_parts + BCP V590    |
| Plazo medio reposicion (dias)               | avg(fecha_recepcion - fecha_PO)                            | <= plazo_pactado | Mensual | recambios.purchase_orders      |
| Tasa adopcion IA (propuestas aceptadas)     | proposals_approved / proposals_total * 100                 | >= 75%    | Mensual  | ai.proposals                        |
| Deduplicacion catalogo (duplicados activos) | COUNT(*) duplicados_activos                                | = 0       | Mensual  | master.normalized_components        |

## Query dashboard principal

```sql
SELECT
    COUNT(*) AS total_active_refs,
    SUM(CASE WHEN stock_quantity = 0 THEN 1 ELSE 0 END) AS zero_stock,
    SUM(CASE WHEN stock_quantity = 0 AND is_critical = 1 THEN 1 ELSE 0 END) AS critical_zero,
    SUM(CASE WHEN stock_quantity <= reorder_point THEN 1 ELSE 0 END) AS below_reorder,
    SUM(stock_quantity * unit_cost_eur) AS total_stock_value_eur,
    AVG(CAST(stock_quantity AS FLOAT) / NULLIF(demand_avg_daily * 30, 0)) AS avg_coverage_days
FROM recambios.spare_parts sp
LEFT JOIN forecasting.demand_forecasts df
    ON df.spare_part_id = sp.id AND df.is_active = 1
WHERE sp.is_active = 1
AND sp.company_id = @company_id;
```

## Referencias

- `recambios.spare_parts`, `recambios.consumption_log`
- V569 `forecasting.demand_forecasts`
- V590 `v_bcp_critical_components`
- 20-Dashboard-Ejecutivo/ para visualizacion consolidada
