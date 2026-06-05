# 06-Proveedores — Recambios / Ingenieria / Paver

## Principio

Los datos de proveedores son LIVE desde BD. No existe catalogo estatico aqui.
Toda consulta se hace via BD o frontend. Este directorio contiene politicas y queries.

## Politica de homologacion de proveedores

Un proveedor de recambios debe estar homologado en `suppliers.approved_suppliers`
antes de poder asignarse a cualquier referencia PAV-N/F/S.

Requisitos homologacion:
1. Certificado ISO 9001 vigente (o IATF 16949 para recambios criticos)
2. Muestra de pieza con informe dimensional
3. MTR (Material Test Report) si aplica
4. Evaluacion inicial >= 70/100 puntos (cuestionario Paver)
5. Aprobacion Calidad + Compras

## Queries de consulta

### Proveedores homologados por tipo recambio

```sql
SELECT
    sup.id, sup.name, sup.country_code,
    sup.iso_cert_expiry, sup.iatf_cert_expiry,
    sup.lead_time_days_avg, sup.quality_score,
    sup.is_preferred
FROM suppliers.approved_suppliers sup
JOIN suppliers.supplier_part_coverage spc ON spc.supplier_id = sup.id
WHERE spc.part_family = @part_family
AND sup.is_active = 1
ORDER BY sup.is_preferred DESC, sup.quality_score DESC;
```

### Proveedores con certificacion caducada (no conformidad)

```sql
SELECT sup.name, sup.iso_cert_expiry, sup.iatf_cert_expiry
FROM suppliers.approved_suppliers sup
WHERE (sup.iso_cert_expiry < GETDATE()
    OR sup.iatf_cert_expiry < GETDATE())
AND sup.is_active = 1;
```

### Performance proveedores recambios (ultimos 12 meses)

```sql
SELECT
    sup.name,
    COUNT(po.id) AS total_orders,
    AVG(DATEDIFF(day, po.issued_date, po.received_date)) AS avg_lead_days,
    SUM(CASE WHEN poi.qty_rejected > 0 THEN 1 ELSE 0 END) * 100.0 /
        COUNT(po.id) AS rejection_rate_pct
FROM suppliers.approved_suppliers sup
JOIN recambios.purchase_orders po ON po.supplier_id = sup.id
JOIN recambios.purchase_order_items poi ON poi.po_id = po.id
WHERE po.received_date >= DATEADD(year, -1, GETDATE())
GROUP BY sup.name
ORDER BY rejection_rate_pct ASC;
```

## Proveedores principales Recambios (directorio orientativo)

| Proveedor       | Especialidad                        | Codigos PAV tipicos |
|-----------------|-------------------------------------|---------------------|
| Meusburger      | Componentes normalizados troqueles  | PAV-N-*             |
| Hasco           | Guias, columnas, utillajes estandar | PAV-N-*             |
| Fibro           | Muelles de gas, acumuladores        | PAV-N-*             |
| Bohler (Voestalpine) | Aceros herramienta (barras/placas)  | Material PAV-F-*    |
| (subcontratistas mecanizado) | Piezas PAV-F segun plano | PAV-F-*            |

(Consultar tabla BD para datos actualizados y certificaciones vigentes)

## Referencias

- `suppliers.approved_suppliers`
- `recambios.purchase_orders`
- IATF 16949:2016 clausula 8.4 (control proveedores externos)
