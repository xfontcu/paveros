# MC-08: Rentabilidad Proyecto

**Tribunal:** 1 - Costes y Rentabilidad
**Fecha:** 2026-03-25
**Migración origen:** V014 (014_costing_hermes.sql)

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Rentabilidad por Proyecto (Motor Hermes) |
| **Vista/SP** | `costing.v_project_profitability` |
| **Schema** | `costing` |
| **Tipo objeto** | VIEW |
| **Propósito** | Calcular el margen de rentabilidad de cada pedido/proyecto, comparando el precio de venta (order_value_eur) contra el coste total real del troquel asociado (die_total_cost_eur de MC-06). Genera margen absoluto en EUR y porcentaje. Es la métrica final del Motor Hermes: responde a la pregunta "cuanto ganamos o perdemos en cada proyecto". |

---

## 2. TABLAS FUENTE

### 2.1 commercial.orders (tabla base -- pedidos comerciales)

| Columna | Tipo SQL | Descripción | Uso en MC-08 |
|---------|----------|-------------|--------------|
| `id` | UNIQUEIDENTIFIER | PK del pedido | Expuesto como `order_id` |
| `order_number` | VARCHAR | Código del pedido | Expuesto directamente |
| `company_id` | TINYINT | Empresa que gestiona el pedido | Expuesto directamente |
| `customer_id` | UNIQUEIDENTIFIER | FK al cliente | JOIN con engineering.customers |
| `die_id` | UNIQUEIDENTIFIER | FK al troquel asociado | JOIN con dies y v_die_total_cost |
| `order_value_eur` | DECIMAL | **Precio de venta del proyecto** | Expuesto como `invoiced_eur`; base del cálculo de margen |
| `is_active` | BIT | Filtro | WHERE o.is_active = 1 |

### 2.2 engineering.customers (tabla base -- clientes)

| Columna | Tipo SQL | Descripción | Uso en MC-08 |
|---------|----------|-------------|--------------|
| `id` | UNIQUEIDENTIFIER | PK del cliente | JOIN con orders.customer_id |
| `customer_name` | NVARCHAR | Nombre del cliente | Expuesto directamente |

### 2.3 engineering.dies (tabla base -- troqueles)

| Columna | Tipo SQL | Descripción | Uso en MC-08 |
|---------|----------|-------------|--------------|
| `id` | UNIQUEIDENTIFIER | PK del troquel | JOIN con orders.die_id |
| `die_number` | VARCHAR | Código del troquel | Expuesto directamente |

### 2.4 costing.v_die_total_cost (vista MC-06 -- coste total troquel)

| Columna | Tipo SQL | Descripción | Uso en MC-08 |
|---------|----------|-------------|--------------|
| `die_id` | UNIQUEIDENTIFIER | PK del troquel | JOIN con orders.die_id |
| `die_total_cost_eur` | DECIMAL | **Coste total acumulado del troquel** | Restado del precio de venta para calcular margen |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: JOIN base -- Pedido con cliente, troquel y coste

```sql
FROM commercial.orders o
LEFT JOIN engineering.customers c     ON c.id = o.customer_id
LEFT JOIN engineering.dies d          ON d.id = o.die_id
LEFT JOIN costing.v_die_total_cost dtc ON dtc.die_id = o.die_id
WHERE o.is_active = 1
```

### Paso 2: Campos expuestos directamente

```
order_id      = o.id
order_number  = o.order_number
company_id    = o.company_id
customer_id   = o.customer_id
customer_name = c.customer_name
die_id        = o.die_id
die_number    = d.die_number
invoiced_eur  = o.order_value_eur
die_cost_eur  = ISNULL(dtc.die_total_cost_eur, 0)
```

### Paso 3: Fórmula -- Margen absoluto

```
margin_eur = order_value_eur - ISNULL(die_total_cost_eur, 0)
```

**Notación matemática:**
```
M = P_venta - C_troquel

donde:
  P_venta    = order_value_eur (precio facturado al cliente)
  C_troquel  = die_total_cost_eur (MC-06: ISOs + externos + BOM)
```

**Si die_total_cost_eur es NULL** (troquel sin costes registrados): ISNULL convierte a 0, por lo que margin_eur = order_value_eur. Esto señala un proyecto con costes pendientes de cargar.

### Paso 4: Fórmula -- Margen porcentual

```
                    P_venta - C_troquel
margin_pct = ─────────────────────────── × 100
                      P_venta
```

```sql
CASE
    WHEN o.order_value_eur > 0
    THEN CAST(
        (o.order_value_eur - ISNULL(dtc.die_total_cost_eur, 0))
        / o.order_value_eur * 100.0
    AS DECIMAL(8,2))
    ELSE 0
END AS margin_pct
```

**Protección division-by-zero:** Si order_value_eur = 0, margin_pct = 0.

**Interpretación del signo:**
- `margin_pct > 0` → Proyecto rentable
- `margin_pct = 0` → Punto muerto
- `margin_pct < 0` → Proyecto con pérdidas (coste troquel supera precio de venta)

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango esperado | Descripción |
|-------|----------|--------|----------------|-------------|
| `order_id` | UNIQUEIDENTIFIER | - | - | PK del pedido |
| `order_number` | VARCHAR | - | ORD-XXXX | Código del pedido |
| `company_id` | TINYINT | - | 10, 20, 30 | Empresa |
| `customer_id` | UNIQUEIDENTIFIER | - | - | FK al cliente |
| `customer_name` | NVARCHAR | - | - | Nombre del cliente |
| `die_id` | UNIQUEIDENTIFIER | - | - | FK al troquel |
| `die_number` | VARCHAR | - | T-XXXX | Código del troquel |
| `invoiced_eur` | DECIMAL | EUR | 5.000-500.000 | Precio de venta del proyecto |
| `die_cost_eur` | DECIMAL | EUR | 0-200.000 | Coste total del troquel (de MC-06) |
| `margin_eur` | DECIMAL | EUR | -50.000 a +300.000 | **Margen absoluto (puede ser negativo)** |
| `margin_pct` | DECIMAL(8,2) | % | -100 a +80 | **Margen porcentual** |

**Rangos típicos de margen en troquelería:**
- Margen sano: 15-35%
- Margen ajustado: 5-15%
- Margen peligroso: 0-5%
- Pérdida: < 0%

---

## 5. JOINS Y RELACIONES

```sql
FROM commercial.orders o
    LEFT JOIN engineering.customers c                ON c.id = o.customer_id
    LEFT JOIN engineering.dies d                      ON d.id = o.die_id
    LEFT JOIN costing.v_die_total_cost dtc            ON dtc.die_id = o.die_id
WHERE o.is_active = 1
```

**Detalle de cada JOIN:**

| JOIN | Tipo | Condición | Motivo del LEFT |
|------|------|-----------|-----------------|
| `customers c` | LEFT | `c.id = o.customer_id` | Un pedido podría tener customer_id NULL (raro pero posible) |
| `dies d` | LEFT | `d.id = o.die_id` | Un pedido podría no tener troquel asociado (servicios, recambios) |
| `v_die_total_cost dtc` | LEFT | `dtc.die_id = o.die_id` | El troquel podría no tener costes calculados aún |

**Cadena completa de resolución (incluyendo MC-06):**

```
MC-08 (v_project_profitability)
  ├── commercial.orders o                      (pedido: precio venta)
  ├── engineering.customers c                  (nombre cliente)
  ├── engineering.dies d                       (número troquel)
  └── MC-06 (v_die_total_cost) dtc             (coste total troquel)
       ├── nexus.internal_service_orders        (ISOs: labor + material)
       ├── engineering.external_projects        (subcontratación)
       │   └── engineering.external_project_costs
       ├── engineering.die_bom                  (BOM)
       │   └── master.component_suppliers       (mejor precio)
       └── quality.non_conformances             (NCRs)
```

---

## 6. TRIGGERS ASOCIADOS

### Triggers que alimentan este motor:

| Trigger/Proceso | Tabla afectada | Efecto en MC-08 |
|-----------------|---------------|------------------|
| INSERT/UPDATE en orders | `commercial.orders` | Nuevo pedido o cambio de order_value_eur modifica invoiced_eur |
| Cierre de ISOs | `nexus.internal_service_orders` | Incrementa die_total_cost_eur (via MC-06) |
| Registro costes externos | `engineering.external_project_costs` | Incrementa die_total_cost_eur (via MC-06) |
| Actualización BOM/precios | `engineering.die_bom`, `master.component_suppliers` | Modifica normalized_components_eur (via MC-06) |

### Triggers que consumen este motor:

Ninguno directamente. Consumido por:
- Backend: endpoint `/costing/project-profitability`
- Frontend: componente ProjectProfitabilityPanel
- Reportes de dirección financiera
- Dashboard Cúpula (alertas de margen negativo)

---

## 7. DEPENDENCIAS

```
MC-08 (v_project_profitability)
  ├── commercial.orders                    (precio de venta)
  ├── engineering.customers                (nombre cliente)
  ├── engineering.dies                     (código troquel)
  └── MC-06 (v_die_total_cost)             (coste total troquel)
       ├── nexus.internal_service_orders    (ISOs)
       ├── engineering.external_projects + costs (subcontratación)
       ├── engineering.die_bom + component_suppliers (BOM valorizado)
       └── quality.non_conformances         (NCRs)
```

**Dependencia directa:** MC-06 (coste total troquel)
**Dependencia transitiva:** Todas las tablas que alimentan MC-06

**Nota importante:** La rentabilidad calculada aquí solo considera el coste del troquel (fabricación). NO incluye:
- Coste de materia prima de producción (chapa)
- Coste de producción en serie (golpes de prensa, MC-07)
- Costes logísticos
- Costes comerciales

Para una rentabilidad completa que incluya costes de producción en serie, consultar `financial.v_project_margin` (MC-37).

---

## 8. EJEMPLO NUMERICO

### Escenario: Pedido ORD-2026-0042 para cliente Gestamp, troquel T-0247

**Datos del pedido (commercial.orders):**
```
order_number    = 'ORD-2026-0042'
company_id      = 10 (Paver)
customer_name   = 'Gestamp Automoción'
die_number      = 'T-0247'
order_value_eur = 45.000,00 EUR
```

**Coste del troquel (MC-06, v_die_total_cost):**
```
internal_total_cost_eur = 11.251,75   (ISOs: labor + material)
external_cost_eur       = 3.380,00    (tratamiento térmico)
normalized_components   = 1.420,00    (BOM valorizado)
─────────────────────────────────────
die_total_cost_eur      = 16.051,75 EUR
```

**Cálculo de rentabilidad:**

```
invoiced_eur = 45.000,00
die_cost_eur = 16.051,75

margin_eur   = 45.000,00 - 16.051,75 = 28.948,25 EUR

margin_pct   = (45.000,00 - 16.051,75) / 45.000,00 × 100
             = 28.948,25 / 45.000,00 × 100
             = 64,33%
```

**Interpretación:** Margen del 64,33% en el troquel. Este margen es alto porque solo contabiliza el coste de fabricación del troquel. El margen real del proyecto (incluyendo producción en serie, chapa, logística) será menor.

### Ejemplo de proyecto con pérdidas:

```
order_value_eur    = 12.000,00
die_total_cost_eur = 14.500,00

margin_eur  = 12.000 - 14.500 = -2.500,00 EUR
margin_pct  = -2.500 / 12.000 × 100 = -20,83%
```

**Alerta:** Margen negativo indica que el troquel costó más de lo que se facturó. Requiere análisis de desviaciones.

---

## 9. INDICES CRITICOS

| Índice | Tabla | Columnas | Tipo | Impacto |
|--------|-------|----------|------|---------|
| PK `commercial.orders` | `commercial.orders` | `(id)` | PK Clustered | Tabla driver |
| `ix_orders_active` (implícito) | `commercial.orders` | `(is_active)` | Filtrado | WHERE o.is_active = 1 |
| `ix_orders_die` (implícito) | `commercial.orders` | `(die_id)` | FK | JOIN con v_die_total_cost |
| `ix_orders_customer` (implícito) | `commercial.orders` | `(customer_id)` | FK | JOIN con customers |
| PK `engineering.customers` | `engineering.customers` | `(id)` | PK Clustered | JOIN |
| PK `engineering.dies` | `engineering.dies` | `(id)` | PK Clustered | JOIN |
| Índices de MC-06 | Múltiples tablas | Ver MC-06, sección 9 | Varios | Rendimiento de v_die_total_cost |

**Índice más crítico para MC-08:** El JOIN con `v_die_total_cost` puede ser costoso si hay muchos troqueles. El PK de `engineering.dies` y la clave de búsqueda `orders.die_id` deben tener índice.

**Consideración de rendimiento:** Como MC-08 depende de MC-06 (que a su vez hace 4 subqueries con LEFT JOIN), consultar esta vista para TODOS los pedidos puede ser lento. Recomendación: filtrar siempre por `company_id` o `customer_id` en las queries que la consumen.

---

## 10. EXPERTO RESPONSABLE

| Campo | Valor |
|-------|-------|
| **Experto principal** | #21 Director Financiero |
| **Misión** | "Saber donde esta cada euro" -- esta vista es la respuesta directa a "cuanto ganamos en este proyecto" |
| **Validación** | Confirma que el margen refleja correctamente la diferencia entre facturación y coste real |
| **Experto secundario** | #16 Business Analyst |
| **Misión secundaria** | "Solo datos que ayuden a decidir" -- detecta proyectos con margen negativo para acción correctiva |
| **Experto terciario** | #12 Director Comercial |
| **Validación terciaria** | Usa los datos de margen para ajustar la política de precios y ofertas futuras |
