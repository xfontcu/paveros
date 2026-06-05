# 16-Forecasting-Demanda — Recambios / Ingenieria / Paver

## Proposito

Predecir la demanda futura de recambios para optimizar stock y reposicion.
Implementacion: V569 `forecasting.demand_forecasts`, modelo Hadley-Whitin.

## Modelo Hadley-Whitin (V569)

Modelo para demanda estocastica con revision continua. Calcula:
- `demand_avg_daily`: demanda media diaria (rolling 90 dias)
- `demand_std_daily`: desviacion estandar
- `safety_stock`: stock seguridad = Z * sigma * sqrt(lead_time)
- `reorder_point`: demand_avg * lead_time + safety_stock
- `economic_order_qty` (EOQ): sqrt(2 * demand_anual * order_cost / holding_cost)

Nivel de servicio por clase:
- Criticos (is_critical=1): 95% (Z=1.645)
- Estandar: 90% (Z=1.282)
- Baja rotacion: 85% (Z=1.036)

## Query estado forecasting

```sql
-- Resumen forecasting recambios activos
SELECT
    sp.paver_code, sp.description_es,
    df.demand_avg_daily,
    df.safety_stock,
    df.reorder_point,
    df.economic_order_qty,
    sp.stock_quantity,
    CASE
        WHEN sp.stock_quantity = 0 THEN 'STOCKOUT'
        WHEN sp.stock_quantity <= df.reorder_point THEN 'REORDER'
        WHEN sp.stock_quantity <= df.safety_stock * 2 THEN 'LOW'
        ELSE 'OK'
    END AS forecast_status,
    CAST(sp.stock_quantity / NULLIF(df.demand_avg_daily, 0) AS INT) AS days_coverage
FROM recambios.spare_parts sp
JOIN forecasting.demand_forecasts df
    ON df.spare_part_id = sp.id
    AND df.model_type = 'HADLEY_WHITIN'
    AND df.is_active = 1
WHERE sp.is_active = 1
ORDER BY forecast_status, days_coverage ASC;
```

## Actualizacion modelo

El worker de forecasting (Python) recalcula cada 24h:
- `F:\PaverOS\GrupoPaver\core\backend\workers\forecasting_worker.py`
- Trigger: scheduled job 02:00 AM + on-demand si consumo > 3x media diaria

## Recambios con demanda irregular (lumpy demand)

Si `demand_std / demand_avg > 1.5`: demanda irregular.
Para estos se usa modelo de Croston modificado (almacenado en `model_type = 'CROSTON'`).

## Referencias

- V569 `forecasting.demand_forecasts`
- `F:\PaverOS\GrupoPaver\core\backend\workers\forecasting_worker.py`
- session_2026_05_29_sprint_maraton_concilios.md (Hadley-Whitin implementacion)
- 03-KPIs/ para KPIs de accuracy forecasting
