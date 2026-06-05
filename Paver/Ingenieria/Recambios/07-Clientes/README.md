# 07-Clientes — Recambios / Ingenieria / Paver

## Clientes internos del area Recambios

Los recambios de utillajes tienen clientes INTERNOS (departamentos del Grupo):

| Cliente interno              | Necesidad principal                           | Prioridad |
|------------------------------|-----------------------------------------------|-----------|
| Mantenimiento-de-Troqueles   | Recambios para reparacion/preventivo troqueles | ALTA      |
| Produccion (Taller prensas)  | Componentes de sustitucion en linea           | CRITICA   |
| Mecanizados                  | Material (barras, placas) para fabricar       | MEDIA     |
| Calidad                      | Piezas referencia para calibracion/MSA        | BAJA      |

## Clientes externos (excepcional)

En casos excepcionales, Paver puede suministrar recambios normalizados a:
- Clientes finales con contrato de mantenimiento (OEM agreement)
- Relem y Fontime (cajas hermanas del Grupo)

El flujo para clientes externos requiere aprobacion Comercial.

## Queries consulta demanda por cliente interno

```sql
-- Consumo por departamento (cliente interno) ultimos 90 dias
SELECT
    b.name AS departamento,
    sp.paver_code, sp.description_es,
    SUM(cl.qty_consumed) AS qty_total,
    COUNT(DISTINCT cl.work_order_id) AS num_ots
FROM recambios.consumption_log cl
JOIN recambios.spare_parts sp ON sp.id = cl.spare_part_id
JOIN box00_adn.staff s ON s.id = cl.consumed_by_staff_id
JOIN box00_adn.boxes b ON b.id = s.primary_box_id
WHERE cl.consumed_at >= DATEADD(day, -90, GETDATE())
GROUP BY b.name, sp.paver_code, sp.description_es
ORDER BY qty_total DESC;
```

## SLA interno Recambios

- Recambio en stock: entrega fisica en < 1 hora desde peticion
- Recambio urgente sin stock: gestion pedido express en < 4 horas
- Recambio critico (BCP): stock permanente garantizado (V590)

## Referencias

- `recambios.consumption_log`
- `box00_adn.boxes` (estructura organizativa)
- 13-BCP-Continuidad/ (SLA garantia recambios criticos)
