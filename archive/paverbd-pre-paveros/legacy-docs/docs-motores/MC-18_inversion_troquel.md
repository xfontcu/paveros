# MC-18: Inversión Total del Troquel

> Motor Molecular de la agregación del coste total invertido en cada troquel a lo largo de su vida.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Inversión Total del Troquel |
| **Objeto SQL** | `maintenance.v_die_total_investment` (Vista) |
| **Schema** | `maintenance` |
| **Propósito** | Calcular la inversión total acumulada en cada troquel desglosada por tipo de OT (fabricación, mantenimiento, reemplazo), número de incidencias, y coste por millón de golpes para evaluar la rentabilidad del activo a lo largo de su vida útil. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `engineering.dies` | id, die_number, num_stages, total_strokes_lifetime, is_active | Troquel y golpes acumulados |
| `maintenance.work_orders` | id, die_id, wo_number, total_cost, is_active | Órdenes de trabajo con costes |
| `maintenance.of_incidents` | die_id, is_active | Incidencias del troquel |
| `engineering.die_production_map` | die_id, product_id | Mapeo troquel → producto |
| `engineering.products` | id, internal_code | Código del producto fabricado |

---

## 3. FÓRMULA MOLECULAR

### Clasificación de OTs por prefijo
```
fabrication_wos   = COUNT(CASE WHEN wo_number LIKE 'OT-FAB-%')
maintenance_wos   = COUNT(CASE WHEN wo_number LIKE 'OT-MTO-%')
replacement_wos   = COUNT(CASE WHEN wo_number LIKE 'OT-REP-%')
total_work_orders = COUNT(DISTINCT wo.id)
```

### Inversión desglosada por tipo
```
fabrication_cost_eur  = SUM(total_cost) WHERE wo_number LIKE 'OT-FAB-%'
maintenance_cost_eur  = SUM(total_cost) WHERE wo_number LIKE 'OT-MTO-%'
replacement_cost_eur  = SUM(total_cost) WHERE wo_number LIKE 'OT-REP-%'
total_investment_eur  = SUM(total_cost) para todas las OTs
```

### Coste por millón de golpes (KPI de rentabilidad)
```
                                    total_investment_eur
cost_per_million_strokes_eur = ────────────────────────────────
                                total_strokes_lifetime / 1,000,000

Condición: Solo si total_strokes_lifetime > 0, en caso contrario NULL
Redondeo: 2 decimales
```

### Productos asociados
```
product_codes = STRING_AGG(DISTINCT p.internal_code, ', ')
    FROM engineering.die_production_map dpm
    JOIN engineering.products p ON p.id = dpm.product_id
    WHERE dpm.die_id = d.id
```

### Total de incidencias
```
total_incidents = COUNT(*)
    FROM maintenance.of_incidents
    WHERE die_id = d.id AND is_active = 1
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripción |
|-------|----------|--------|-------|-------------|
| `total_work_orders` | INT | OTs | 0 – ∞ | Total de OTs vinculadas |
| `fabrication_wos` | INT | OTs | 0 – ∞ | OTs de fabricación original |
| `maintenance_wos` | INT | OTs | 0 – ∞ | OTs de mantenimiento/afilado |
| `replacement_wos` | INT | OTs | 0 – ∞ | OTs de reemplazo de componentes |
| `total_investment_eur` | DECIMAL | EUR | 0 – ∞ | Inversión total acumulada |
| `fabrication_cost_eur` | DECIMAL | EUR | 0 – ∞ | Coste de fabricación original |
| `maintenance_cost_eur` | DECIMAL | EUR | 0 – ∞ | Coste de mantenimiento acumulado |
| `replacement_cost_eur` | DECIMAL | EUR | 0 – ∞ | Coste de reemplazos |
| `total_incidents` | INT | incidencias | 0 – ∞ | Incidencias acumuladas |
| `cost_per_million_strokes_eur` | DECIMAL | EUR/M golpes | 0 – ∞ | KPI de rentabilidad |
| `product_codes` | VARCHAR | texto | — | Productos fabricados con este troquel |

---

## 5. JOINS Y RELACIONES

```
engineering.dies d
    ├── LEFT JOIN maintenance.work_orders wo
    │       ON wo.die_id = d.id
    │       AND wo.is_active = 1
    │       AND wo.wo_number LIKE 'OT-%'
    ├── LEFT JOIN engineering.die_production_map dpm
    │       ON dpm.die_id = d.id
    ├── LEFT JOIN engineering.products p
    │       ON p.id = dpm.product_id
    └── (Subconsulta) maintenance.of_incidents inc
            WHERE inc.die_id = d.id AND inc.is_active = 1

Filtro: d.is_active = 1
        AND d.die_number LIKE 'M-20%'
Agrupación: GROUP BY d.id, d.die_number, d.num_stages, d.total_strokes_lifetime
```

**Nota:** El filtro `die_number LIKE 'M-20%'` limita a troqueles con nomenclatura estándar (series M-20xx).

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `TR_work_orders_auto_number` | `maintenance.work_orders` | Auto-genera número OT secuencial con prefijo (OT-FAB-, OT-MTO-, OT-REP-) |
| `TR_work_orders_object_index` | `maintenance.work_orders` | Registra OT en el Object Index del Nexus |
| `TR_dies_immutable_die_number` | `engineering.dies` | Protege inmutabilidad del die_number |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-18 ← MC-15 | Recibe | Los costes por fase se agregan en el coste total de la OT |
| MC-18 ← MC-19 | Complementa | El coste de mecanizado es una subcategoría del coste total |
| MC-18 ← MC-16 | Relaciona | Las incidencias del MTBF generan OTs de mantenimiento |
| MC-18 → Frontend | Alimenta | Panel de inversión en gestión de troqueles |
| MC-18 → MC-16 | Retroalimenta | El coste por millón de golpes contextualiza el MTBF |

---

## 8. EJEMPLO NUMÉRICO

**Troquel M-2024-045 (progresivo 8 estaciones, 12.5M golpes):**

| Tipo OT | Cantidad | Coste EUR |
|---------|----------|-----------|
| OT-FAB (fabricación) | 3 | 45,000.00 |
| OT-MTO (mantenimiento) | 18 | 12,600.00 |
| OT-REP (reemplazos) | 5 | 8,200.00 |
| **Total** | **26** | **65,800.00** |

```
total_strokes_lifetime = 12,500,000

cost_per_million_strokes = 65,800.00 / (12,500,000 / 1,000,000)
                         = 65,800.00 / 12.5
                         = 5,264.00 EUR/M golpes

total_incidents = 5
product_codes   = 'CLIP-A380-V2, CLIP-A380-V3'
```

**Interpretación:** El troquel cuesta 5,264 EUR por cada millón de golpes. Si produce 4 piezas por golpe, eso equivale a 5,264 / 4,000,000 = 0.00132 EUR de coste troquel por pieza. El mantenimiento (12,600) representa el 19.1% de la inversión total, lo cual está dentro de ratios saludables (< 25%).

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `pk_dies` | `engineering.dies` | id | CLUSTERED |
| `uq_dies_die_number` | `engineering.dies` | die_number | UNIQUE NONCLUSTERED |
| `pk_work_orders` | `maintenance.work_orders` | id | CLUSTERED |
| `ix_work_orders_die_id` | `maintenance.work_orders` | die_id | NONCLUSTERED |
| `uq_work_orders_wo_number` | `maintenance.work_orders` | wo_number | UNIQUE NONCLUSTERED |
| `ix_of_incidents_die_id` | `maintenance.of_incidents` | die_id | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **21** | **Analista Financiero (ROI y Viabilidad del Activo)** | Monitoriza que la inversión en troquelería se traduzca en valor. Obsesión: desperdicio de recursos. |
| 25 | Experto en Diseño de Troqueles | Define la estrategia de mantenimiento que minimiza coste total |
| 16 | Analista de Negocio | Convierte el coste por millón de golpes en KPI estratégico |
| 7 | Especialista en Mantenimiento Predictivo | Optimiza el ratio mantenimiento/fabricación |
