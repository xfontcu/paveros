# MC-12: Dashboard Producción

> Motor Molecular de la vista de seguimiento de órdenes de producción.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Dashboard de Producción |
| **Objeto SQL** | `production.v_production_dashboard` (Vista) |
| **Schema** | `production` |
| **Propósito** | Ofrecer una vista consolidada de todas las órdenes de producción activas con porcentaje de completado, OEE global, coste por pieza, cliente, producto y centro de trabajo. Visión de planta a nivel gerencial. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `production.production_orders` | id, po_number, status, quantity_ordered, quantity_produced, quantity_scrap, quantity_good, oee_overall_pct, cost_per_piece_eur, planned_start, actual_start, actual_end, die_id, product_id, customer_id, workcenter_id, shift_id, company_id, is_active | Órdenes de producción |
| `engineering.dies` | id, die_number | Troquel asignado |
| `engineering.products` | id, internal_code | Código interno del producto |
| `engineering.customers` | id, customer_name | Cliente destinatario |
| `production.workcenters` | id, workcenter_name, workcenter_code | Centro de trabajo |
| `production.shifts` | id, shift_name | Turno de producción |
| `box00_adn.companies` | company_id, name | Empresa del grupo |

---

## 3. FÓRMULA MOLECULAR

### Porcentaje de completado
```
                     quantity_good
completion_pct = ──────────────────── × 100     (redondeado a 1 decimal)
                   quantity_ordered

Condición: Solo si quantity_ordered > 0, en caso contrario NULL
```

### Campos directos de production_orders
Los siguientes campos vienen precalculados en la orden de producción:
- `oee_overall_pct`: OEE global de la orden (calculado por el sistema de telemetría)
- `cost_per_piece_eur`: Coste unitario (actual_cost / quantity_good)

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripción |
|-------|----------|--------|-------|-------------|
| `completion_pct` | DECIMAL | % | 0.0 – 100.0+ | Piezas buenas vs pedidas |
| `product_code` | VARCHAR | texto | — | Código interno del producto (alias de `internal_code`) |
| `empresa` | NVARCHAR | texto | — | Nombre de la empresa del grupo |

---

## 5. JOINS Y RELACIONES

```
production.production_orders po
    ├── JOIN engineering.dies d
    │       ON d.id = po.die_id
    ├── JOIN box00_adn.companies comp
    │       ON comp.company_id = po.company_id
    ├── LEFT JOIN engineering.products p
    │       ON p.id = po.product_id
    ├── LEFT JOIN engineering.customers c
    │       ON c.id = po.customer_id
    ├── LEFT JOIN production.workcenters wc
    │       ON wc.id = po.workcenter_id
    └── LEFT JOIN production.shifts sh
            ON sh.id = po.shift_id

Filtro: po.is_active = 1
```

**Justificación de LEFT JOINs:**
- `products`: Una orden puede estar vinculada a un troquel sin producto específico aún.
- `customers`: Producción interna sin cliente externo.
- `workcenters`: Orden no asignada a centro de trabajo todavía.
- `shifts`: Orden sin turno asignado.

**JOINs obligatorios:**
- `dies`: Toda orden de producción DEBE tener troquel (FK).
- `companies`: Toda orden pertenece a una empresa (FK).

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `TR_readiness_check_notify` | `production.production_orders` | Notifica al sistema cuando cambia estado de la orden (verificación pre-producción) |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-12 ← MC-09 | Indirecta | Los datos OEE de turnos se consolidan en `oee_overall_pct` |
| MC-12 ← MC-13 | Relaciona | Pre-production gate valida antes de iniciar producción |
| MC-12 → Frontend | Alimenta | Página ProductionDashboard con tabla de órdenes activas |
| MC-12 ← production.workcenters | Requiere | Centros de trabajo configurados |
| MC-12 ← engineering.products | Requiere | Catálogo de productos |

---

## 8. EJEMPLO NUMÉRICO

**Orden de producción:**
```
po_number        = PO-2026-0187
status           = 'in_progress'
quantity_ordered = 500,000
quantity_produced = 387,500
quantity_good    = 375,000
quantity_scrap   = 12,500
oee_overall_pct  = 78.30
cost_per_piece_eur = 0.0234
die_number       = M-2024-045
product_code     = CLIP-A380-V2
customer_name    = Volkswagen AG
workcenter_name  = Línea Prensas 3
shift_name       = Turno Mañana
empresa          = Paver Troqueles
```

**Cálculo completion_pct:**
```
completion_pct = ROUND(375,000 / 500,000 × 100, 1) = 75.0%
```

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `pk_prod_orders` | `production.production_orders` | id | CLUSTERED |
| `uq_po_number` | `production.production_orders` | po_number | UNIQUE NONCLUSTERED |
| `ix_po_status` | `production.production_orders` | status | NONCLUSTERED |
| `ix_po_die` | `production.production_orders` | die_id | NONCLUSTERED |
| `IX_production_orders_status` | `production.production_orders` | po_number, product_id, customer_id, created_at, status, company_id | NONCLUSTERED |
| `IX_production_orders_status_planned_start` | `production.production_orders` | status, planned_start | NONCLUSTERED |
| `ix_po_wc` | `production.production_orders` | workcenter_id | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **30** | **Experto Organizador Industrial** | Controla la fluidez del proceso productivo. Obsesión: cero cuellos de botella. |
| 16 | Analista de Negocio | Define los KPIs del dashboard gerencial |
| 9 | Analista de Logística | Monitoriza entregas vs fechas planificadas |
| 24 | Experto Calidad Automotriz | Supervisa ratios de scrap por cliente |
