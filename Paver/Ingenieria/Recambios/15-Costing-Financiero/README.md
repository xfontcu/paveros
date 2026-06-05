# 15-Costing-Financiero — Recambios / Ingenieria / Paver

## Proposito

Control de costes del area Recambios: valor de stock, coste de mantenimiento
por troquel, analisis compra vs fabricar, presupuesto anual.

## Modelo de costes Recambios

### Coste total stock recambios

```sql
SELECT
    SUM(sp.stock_quantity * sp.unit_cost_eur) AS valor_stock_eur,
    SUM(CASE WHEN sp.is_critical = 1
        THEN sp.stock_quantity * sp.unit_cost_eur ELSE 0 END) AS valor_stock_critico_eur,
    COUNT(*) AS referencias_activas
FROM recambios.spare_parts sp
WHERE sp.is_active = 1 AND sp.company_id = @company_id;
```

### Coste mantenimiento por troquel (ultimos 12 meses)

```sql
SELECT
    d.ref AS troquel,
    SUM(cl.qty_consumed * sp.unit_cost_eur) AS coste_recambios_eur,
    COUNT(DISTINCT mh.id) AS num_intervenciones,
    SUM(cl.qty_consumed * sp.unit_cost_eur) /
        NULLIF(COUNT(DISTINCT mh.id), 0) AS coste_por_intervencion_eur
FROM engineering.dies d
JOIN maintenance.intervention_history mh ON mh.die_id = d.id
JOIN recambios.consumption_log cl ON cl.work_order_id = mh.work_order_id
JOIN recambios.spare_parts sp ON sp.id = cl.spare_part_id
WHERE mh.intervention_date >= DATEADD(year, -1, GETDATE())
GROUP BY d.ref
ORDER BY coste_recambios_eur DESC;
```

### Analisis Make vs Buy (PAV-F vs PAV-N)

Para componentes fabricados internamente (PAV-F):
- Coste interno: tiempo_mecanizado * tarifa_maquina + material + overhead
- Coste externo: precio proveedor + lead_time_riesgo
- BD registra decision en `engineering.make_buy_decisions`

## KPIs financieros

| KPI                              | Objetivo        | Fuente                        |
|----------------------------------|-----------------|-------------------------------|
| Coste total stock / facturacion  | <= 0.8%         | recambios.spare_parts + finanzas|
| Coste mantenimiento / OT prensas | Benchmark anual | maintenance.costs              |
| Ahorro Make vs Buy (PAV-F)       | +15% vs externo | engineering.make_buy_decisions |
| Obsolescencia (>18m sin movto)   | <= 3% valor stock| recambios.spare_parts          |

## Presupuesto anual

Referencia: `budget.department_budgets` donde department_code = 'ING-RECAMBIOS'
Aprobacion: Jefe Ingenieria + Director (si > 50k EUR)

## Referencias

- `recambios.spare_parts.unit_cost_eur`
- `maintenance.costs`
- `engineering.make_buy_decisions`
- `budget.department_budgets`
