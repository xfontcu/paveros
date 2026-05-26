# MC-19: Coste de Mecanizado por OT

> Motor Molecular del desglose de costes de mecanizado (mano de obra, máquina, externo) por orden de trabajo.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Coste de Mecanizado por OT |
| **Objeto SQL** | `maintenance.v_die_machining_cost_summary` (Vista) |
| **Schema** | `maintenance` |
| **Propósito** | Desglosar el coste de cada orden de trabajo (OT) vinculada a un troquel en sus componentes: mano de obra, máquina, externo (subcontratación), número de operaciones y componentes vinculados. Permite analizar la estructura de costes por tipo de intervención. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `engineering.dies` | id, die_number, num_stages, total_strokes_lifetime, current_strokes, is_active | Troquel |
| `maintenance.work_orders` | id, die_id, wo_number, maintenance_type, status, completed_at, total_cost, is_active | Orden de trabajo |
| `maintenance.work_order_operations` | work_order_id, labor_cost_eur, machine_cost_eur, external_cost_eur, is_active | Operaciones de la OT |
| `maintenance.work_order_components` | work_order_id, is_active | Componentes vinculados a la OT |
| `engineering.die_production_map` | die_id, product_id | Mapeo troquel → producto |
| `engineering.products` | id, internal_code | Código del producto |

---

## 3. FÓRMULA MOLECULAR

### Coste de mano de obra (por OT)
```
total_labor_eur = SUM(woo.labor_cost_eur)
    FROM maintenance.work_order_operations woo
    WHERE woo.work_order_id = wo.id AND woo.is_active = 1
```

### Coste de máquina (por OT)
```
total_machine_eur = SUM(woo.machine_cost_eur)
    FROM maintenance.work_order_operations woo
    WHERE woo.work_order_id = wo.id AND woo.is_active = 1
```

### Coste externo / subcontratación (por OT)
```
total_external_eur = SUM(woo.external_cost_eur)
    FROM maintenance.work_order_operations woo
    WHERE woo.work_order_id = wo.id AND woo.is_active = 1
```

### Número de operaciones
```
op_count = COUNT(*)
    FROM maintenance.work_order_operations woo
    WHERE woo.work_order_id = wo.id AND woo.is_active = 1
```

### Componentes vinculados
```
components_linked = COUNT(*)
    FROM maintenance.work_order_components woc
    WHERE woc.work_order_id = wo.id AND woc.is_active = 1
```

### Coste total de la OT
```
wo_total_cost = wo.total_cost    (precalculado, debería = labor + machine + external)
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripción |
|-------|----------|--------|-------|-------------|
| `total_labor_eur` | DECIMAL | EUR | 0 – ∞ | Coste total mano de obra de la OT |
| `total_machine_eur` | DECIMAL | EUR | 0 – ∞ | Coste total máquina de la OT |
| `total_external_eur` | DECIMAL | EUR | 0 – ∞ | Coste total subcontratación de la OT |
| `op_count` | INT | operaciones | 0 – ∞ | Número de operaciones en la OT |
| `components_linked` | INT | componentes | 0 – ∞ | Componentes afectados por la OT |
| `wo_total_cost` | DECIMAL | EUR | 0 – ∞ | Coste total directo de la OT |
| `wo_type` | VARCHAR | enum | — | Tipo de mantenimiento (alias de maintenance_type) |
| `wo_status` | VARCHAR | enum | — | Estado de la OT |
| `product_code` | VARCHAR | texto | — | Código del producto fabricado |

---

## 5. JOINS Y RELACIONES

```
engineering.dies d
    ├── JOIN maintenance.work_orders wo
    │       ON wo.die_id = d.id
    │       AND wo.is_active = 1
    │       AND wo.wo_number LIKE 'OT-%'
    ├── LEFT JOIN engineering.die_production_map dpm
    │       ON dpm.die_id = d.id
    ├── LEFT JOIN engineering.products p
    │       ON p.id = dpm.product_id
    ├── (Subconsulta correlacionada) maintenance.work_order_operations woo
    │       ON woo.work_order_id = wo.id → op_count, labor, machine, external
    └── (Subconsulta correlacionada) maintenance.work_order_components woc
            ON woc.work_order_id = wo.id → components_linked

Filtro: d.is_active = 1
        AND wo.wo_number LIKE 'OT-%'
```

**Nota:** La vista genera una fila por OT por troquel. Un troquel con 20 OTs generará 20 filas.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `TR_work_orders_auto_number` | `maintenance.work_orders` | Auto-genera número OT con prefijo (OT-FAB-, OT-MTO-, OT-REP-) |
| `TR_work_orders_object_index` | `maintenance.work_orders` | Registra en Object Index del Nexus |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-19 → MC-18 | Alimenta | El desglose de costes de cada OT se totaliza en la inversión del troquel |
| MC-19 ← MC-15 | Indirecta | Las fases de fabricación generan costes que se consolidan en la OT |
| MC-19 → Frontend | Alimenta | Tab "Costes" en el detalle de OT |
| MC-19 → Controlling | Alimenta | Análisis de estructura de costes (% MO / % máquina / % externo) |

---

## 8. EJEMPLO NUMÉRICO

**Troquel M-2024-045, OT-MTO-0067 (mantenimiento tipo "preventive"):**

```
wo_number        = OT-MTO-0067
wo_type          = preventive
wo_status        = completed
completed_at     = 2024-07-18
product_code     = CLIP-A380-V2
```

**Operaciones (3):**

| Operación | Labor EUR | Máquina EUR | Externo EUR |
|-----------|-----------|-------------|-------------|
| Inspección dimensional | 48.75 | 0.00 | 0.00 |
| Rectificado punzones | 97.50 | 162.50 | 0.00 |
| Nitruración (subcontratado) | 0.00 | 0.00 | 380.00 |

**Resultado:**
```
op_count          = 3
total_labor_eur   = 48.75 + 97.50 + 0.00 = 146.25 EUR
total_machine_eur = 0.00 + 162.50 + 0.00 = 162.50 EUR
total_external_eur = 0.00 + 0.00 + 380.00 = 380.00 EUR
wo_total_cost     = 688.75 EUR
components_linked = 4 (punzones P01-A, P02-A, P03-A, P04-A)

Estructura: 21.2% MO | 23.6% máquina | 55.2% externo
```

**Interpretación:** La OT de mantenimiento preventivo tiene el coste dominado por la subcontratación de nitruración (55.2%). Esto es típico: el tratamiento térmico externo es el componente más caro del mantenimiento de troqueles.

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `pk_work_orders` | `maintenance.work_orders` | id | CLUSTERED |
| `ix_work_orders_die_id` | `maintenance.work_orders` | die_id | NONCLUSTERED |
| `uq_work_orders_wo_number` | `maintenance.work_orders` | wo_number | UNIQUE NONCLUSTERED |
| `ix_work_orders_status` | `maintenance.work_orders` | status | NONCLUSTERED |
| `pk_wo_operations` | `maintenance.work_order_operations` | id | CLUSTERED |
| `ix_woo_work_order` | `maintenance.work_order_operations` | work_order_id | NONCLUSTERED |
| `ix_woo_status` | `maintenance.work_order_operations` | status | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **26** | **Experto en Mecanización (Mecanizado de Precisión)** | Domina los costes de cada operación de mecanizado. Define tarifas y tiempos estándar. |
| 21 | Analista Financiero | Evalúa la estructura de costes para optimización |
| 25 | Experto en Diseño de Troqueles | Decisiones de diseño impactan directamente en coste de mecanizado |
| 7 | Especialista en Mantenimiento Predictivo | Optimiza frecuencia de intervenciones para minimizar coste total |
