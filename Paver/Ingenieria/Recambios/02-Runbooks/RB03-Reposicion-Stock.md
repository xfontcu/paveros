# RB03 — Reposicion Automatica de Stock Minimo

## Proposito

Proceso de reposicion de recambios cuando el stock cae por debajo del punto
de reorden, calculado por IA con modelo Hadley-Whitin (V569).

## Proceso

### Disparo automatico

La IA monitoriza stock en tiempo real. Cuando `stock_quantity <= reorder_point`:
1. Inserta propuesta en `ai.proposals` (tipo: REORDER_NEEDED)
2. Clasifica urgencia: NORMAL (stock > 0) o CRITICAL (stock = 0)
3. Notifica al Responsable Recambios via frontend

### Aprobacion HITL

Responsable ve propuesta en `/ia/proposals`:
- Cantidad sugerida por IA (Economic Order Quantity del modelo Hadley-Whitin)
- Proveedor recomendado (priority_rank por precio + plazo + calidad)
- Plazo entrega estimado
- Coste estimado PO

Responsable: aprueba, ajusta cantidad o rechaza con motivo.

### Generacion PO en SAGE

Si aprobado: worker SAGE envia PO automaticamente.
```
POST /api/v1/sage/purchase-orders
{
  "spare_part_id": ...,
  "supplier_id": ...,
  "qty": ...,
  "expected_delivery_date": ...
}
```

### Actualizacion BD tras recepcion

Ver RB04-Recepcion-Verificacion.md para el paso de entrada fisica.

## Parametros Hadley-Whitin (V569)

- `demand_avg`: consumo medio diario (ultimos 90 dias)
- `demand_std`: desviacion estandar demanda
- `lead_time_days`: plazo entrega proveedor (historico)
- `service_level`: 95% para recambios criticos, 90% para estandar
- `holding_cost_pct`: 20% valor anual (parametro global)
- `order_cost_eur`: coste fijo por pedido (parametro proveedor)

```sql
SELECT df.spare_part_id, df.demand_avg_daily, df.demand_std_daily,
    df.reorder_point, df.economic_order_qty, df.safety_stock,
    df.last_updated_at
FROM forecasting.demand_forecasts df
WHERE df.spare_part_id = @spare_id
AND df.model_type = 'HADLEY_WHITIN'
AND df.is_active = 1;
```

## Referencias

- V569 `forecasting.demand_forecasts`
- V590 BCP stock criticos
- 12-Sistemas-Integraciones/SAGE-Integration.md
