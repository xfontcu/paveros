# 11-Almacen-Fisico — Recambios / Ingenieria / Paver

## Proposito

Gestion del almacen fisico de recambios de utillajes: ubicaciones, movimientos,
condiciones de conservacion y sincronizacion con BD.

## Estructura almacen fisico

```
Almacen Recambios (Nave Taller Utillajes F27)
    |
    +-- Zona A: Componentes normalizados (PAV-N) [temperatura ambiente]
    |       +-- A1: Columnas y guias (D6-D50)
    |       +-- A2: Punzones estandar
    |       +-- A3: Muelles y retractores
    |       +-- A4: Elementos normalizados varios
    |
    +-- Zona B: Componentes fabricados (PAV-F) [temperatura controlada 15-25 C]
    |       +-- B1: Matrices y punzones especiales
    |       +-- B2: Placas y utillajes en proceso
    |
    +-- Zona C: Materiales en bruto [rack de barras]
    |       +-- C1: Aceros herramienta (1.2379, 1.2344, 1.2316)
    |       +-- C2: Aluminio estructural
    |
    +-- Zona D: Cuarentena (piezas pendientes inspeccion / baja)
```

## Codificacion ubicacion

Formato: `ZONA-ARMARIO-BALDA-POSICION`
Ejemplo: `A1-03-B-12` = Zona A, Subzona 1, Armario 03, Balda B, Posicion 12

Toda ubicacion registrada en `recambios.spare_parts.location_code`.

## Condiciones de conservacion

| Tipo pieza                      | Temperatura  | Humedad   | Notas                        |
|---------------------------------|--------------|-----------|------------------------------|
| Aceros herramienta sin coating  | 10-25 C      | < 60% HR  | Aceite anticorrosion si >30 dias|
| Piezas con coating PVD          | Ambiente     | Sin cond. | Evitar golpes, proteccion UV  |
| Muelles de gas                  | 5-35 C       | Sin cond. | Almacenar en posicion vertical|
| Materiales en bruto (barras)    | Ambiente     | < 70% HR  | Tapones proteccion extremos   |

## Inventario ciclico

Frecuencia: mensual (ver RB06-Inventario-Ciclico.md)
Metodo: ABC — A (20% refs, 80% valor): mensual / B: trimestral / C: anual

```sql
-- Clasificacion ABC stock actual
SELECT sp.paver_code, sp.description_es,
    sp.stock_quantity * sp.unit_cost_eur AS stock_value,
    NTILE(3) OVER (ORDER BY sp.stock_quantity * sp.unit_cost_eur DESC) AS abc_class
FROM recambios.spare_parts sp
WHERE sp.is_active = 1 AND sp.company_id = @company_id;
```

## Referencias

- `recambios.spare_parts.location_code`
- `recambios.inventory_audits` — registros inventarios fisicos
- RB06-Inventario-Ciclico.md
