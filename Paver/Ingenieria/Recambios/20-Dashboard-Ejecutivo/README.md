# 20-Dashboard-Ejecutivo — Recambios / Ingenieria / Paver

## Proposito

Panel de mando ejecutivo para el Jefe de Ingenieria y el Director con vision
consolidada del estado del area Recambios.

## URL frontend

`/ingenieria/recambios/dashboard` (requiere ROL >= Responsable Recambios)

## Secciones del dashboard

### Panel 1: Estado stock en tiempo real

- Total referencias activas
- Stock cero (critico + no critico)
- Referencias bajo punto reorden
- Valor total stock EUR
- Cobertura media dias

```sql
SELECT
    COUNT(*) AS total_refs,
    SUM(CASE WHEN sp.stock_quantity = 0 THEN 1 ELSE 0 END) AS zero_stock,
    SUM(CASE WHEN sp.stock_quantity = 0 AND sp.is_critical = 1 THEN 1 ELSE 0 END) AS critical_zero,
    SUM(CASE WHEN sp.stock_quantity <= df.reorder_point THEN 1 ELSE 0 END) AS below_reorder,
    SUM(sp.stock_quantity * sp.unit_cost_eur) AS total_value_eur
FROM recambios.spare_parts sp
LEFT JOIN forecasting.demand_forecasts df ON df.spare_part_id = sp.id AND df.is_active = 1
WHERE sp.is_active = 1 AND sp.company_id = @company_id;
```

### Panel 2: KPIs mes actual vs objetivo

| KPI          | Actual | Objetivo | RAG    |
|--------------|--------|----------|--------|
| Fill Rate    | %      | >= 95%   | semaforo|
| Prec. Inv.   | %      | >= 99%   | semaforo|
| Rotacion     | veces  | 4-8      | semaforo|
| Criticos OK  | count  | = 0      | semaforo|

### Panel 3: Top 10 recambios por valor stock

Grafico barras: paver_code x stock_quantity * unit_cost_eur

### Panel 4: Alertas IA activas

```sql
SELECT p.proposal_type, p.severity, p.description,
    p.entity_id, p.created_at
FROM ai.proposals p
WHERE p.node_id LIKE '%Recambios%'
AND p.status = 'PENDING'
AND p.severity IN ('HIGH', 'CRITICAL')
ORDER BY p.severity DESC, p.created_at DESC;
```

### Panel 5: Forecast proximos 30 dias

Grafico temporal: consumo previsto vs stock actual por referencia clase A.

### Panel 6: BCP Estado semaforo

Verde: todos criticos con stock >= safety_stock
Amarillo: 1-3 criticos entre reorder y safety_stock
Rojo: cualquier critico en stock cero

## Actualizacion

El dashboard es LIVE (datos en tiempo real desde BD).
Sin cache, sin snapshots (excepto para BD en modo degradado).

## Referencias

- `recambios.spare_parts`, `forecasting.demand_forecasts`
- `ai.proposals`, `recambios.v_bcp_critical_components`
- 03-KPIs/ para definicion completa de KPIs
