# MC-39: Rentabilidad del Troquel (Vision Financiera)

**Motor de Calculo:** MC-39
**Tribunal:** 6 — Sostenibilidad y Finanzas
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Rentabilidad por Troquel — Vision Financiera |
| **Vista SQL** | `financial.v_die_profitability` |
| **Schema** | `financial` |
| **Proposito** | Calcular la rentabilidad de cada troquel comparando costes internos de fabricacion (mano de obra + material) con precio de venta comercial. Integra datos de costing interno (v_die_total_cost) con presupuesto comercial (die_cost_breakdown) para obtener margen absoluto y porcentual. |

---

## 2. TABLAS FUENTE

### 2.1 engineering.dies (Maestro de troqueles)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| die_number | varchar(20) | NO | Numero troquel (unico) |
| status | varchar(20) | NO | Estado (design/manufacturing/active/retired) |
| company_id | tinyint | NO | Empresa |
| current_strokes | bigint | NO | Golpes acumulados |
| project_id | uniqueidentifier | SI | FK proyecto (para JOIN con presupuesto) |
| is_active | bit | NO | Filtro |

### 2.2 costing.v_die_total_cost (Vista: coste interno total del troquel)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| die_id | uniqueidentifier | NO | PK/FK a dies |
| internal_labor_cost_eur | decimal(17,?) | NO | Coste MO interna |
| internal_material_cost_eur | decimal(17,?) | NO | Coste material interno |
| internal_total_cost_eur | decimal(17,?) | NO | Total interno |
| internal_hours | decimal(17,?) | NO | Horas internas |

### 2.3 commercial.die_cost_breakdown (Desglose coste comercial)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| quotation_id | uniqueidentifier | NO | FK a presupuesto |
| total_cost_eur | decimal(13,?) | SI | Coste total presupuestado |
| selling_price_eur | numeric(17,?) | SI | Precio de venta |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    d.id AS die_id,
    d.die_number,
    d.status,
    d.company_id,
    d.current_strokes,

    -- Costes internos (via vista de costing)
    ISNULL(dtc.internal_labor_cost_eur, 0)    AS labor_cost_eur,
    ISNULL(dtc.internal_material_cost_eur, 0) AS material_cost_eur,
    ISNULL(dtc.internal_total_cost_eur, 0)    AS internal_cost_eur,
    ISNULL(dtc.internal_hours, 0)             AS total_hours,

    -- Costes y precio comercial (agrupado por presupuesto)
    ISNULL(cb.total_cost, 0)    AS commercial_total_cost_eur,
    ISNULL(cb.selling_price, 0) AS selling_price_eur,

    -- MARGEN ABSOLUTO
    ISNULL(cb.selling_price, 0) - ISNULL(cb.total_cost, 0) AS margin_eur,

    -- MARGEN PORCENTUAL
    CASE WHEN ISNULL(cb.selling_price, 0) > 0
         THEN ROUND(
             (ISNULL(cb.selling_price, 0) - ISNULL(cb.total_cost, 0))
             / cb.selling_price * 100, 1)
         ELSE 0
    END AS margin_pct

FROM engineering.dies d
LEFT JOIN costing.v_die_total_cost dtc ON d.id = dtc.die_id
LEFT JOIN (
    SELECT quotation_id,
           SUM(total_cost_eur)    AS total_cost,
           SUM(selling_price_eur) AS selling_price
    FROM commercial.die_cost_breakdown
    GROUP BY quotation_id
) cb ON d.project_id = cb.quotation_id
WHERE d.is_active = 1;
```

### Formulas:

```
internal_cost = labor_cost + material_cost  (de v_die_total_cost)

margin_eur = selling_price - commercial_total_cost

margin_pct = (selling_price - total_cost) / selling_price * 100

Nota: margin usa commercial_total_cost (presupuesto), no internal_cost.
      La diferencia internal_cost vs commercial_total_cost revela desviaciones.
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| die_id | uniqueidentifier | - | - | PK troquel |
| die_number | varchar(20) | - | - | Numero troquel |
| status | varchar(20) | enum | design/manufacturing/active/retired | Estado |
| company_id | tinyint | - | 1-9 | Empresa |
| current_strokes | bigint | golpes | 0-100M | Golpes acumulados |
| labor_cost_eur | decimal | EUR | 0-500K | Coste MO interna |
| material_cost_eur | decimal | EUR | 0-300K | Coste material interno |
| internal_cost_eur | decimal | EUR | 0-800K | Total interno |
| total_hours | decimal | horas | 0-5000 | Horas internas |
| commercial_total_cost_eur | decimal | EUR | 0-1M | Coste presupuestado |
| selling_price_eur | decimal | EUR | 0-1.5M | Precio venta |
| **margin_eur** | decimal | EUR | -500K a 500K | **Margen absoluto** |
| **margin_pct** | decimal | % | -100 a 100 | **Margen porcentual** |

---

## 5. JOINS Y RELACIONES

```
engineering.dies d (base, WHERE is_active = 1)
    |
    |-- LEFT JOIN costing.v_die_total_cost dtc ON d.id = dtc.die_id
    |       (vista que agrega costes internos de fabricacion)
    |
    |-- LEFT JOIN (subquery die_cost_breakdown GROUP BY quotation_id) cb
            ON d.project_id = cb.quotation_id
            (agrega presupuesto comercial)
```

**Clave de union comercial:** `d.project_id = cb.quotation_id` — el troquel se vincula al presupuesto via el proyecto.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Efecto |
|---|---|---|
| `TR_dies_immutable_die_number` | engineering.dies | Impide cambiar die_number |
| `TR_dies_object_index` | engineering.dies | Mantiene object_index |

---

## 7. DEPENDENCIAS

```
MC-39 (Rentabilidad Troquel)
  |
  |-- depende de --> engineering.dies (maestro troqueles)
  |-- depende de --> costing.v_die_total_cost (coste interno)
  |      |-- depende de --> maintenance.of_component_phases (horas reales)
  |      |-- depende de --> maintenance.phase_time_logs (coste MO)
  |
  |-- depende de --> commercial.die_cost_breakdown (presupuesto comercial)
  |
  |-- alimenta a --> MC-37 (Margen Proyecto) — via project_id
  |-- alimenta a --> Financial Dashboard (rentabilidad troqueles)
  |-- alimenta a --> Decisiones de pricing para nuevos troqueles
```

---

## 8. EJEMPLO NUMERICO

**Troquel TR-2026-042 "Soporte motor BMW G30":**

| Concepto | Valor EUR |
|---|---|
| **Costes internos:** | |
| Mano de obra interna | 18,500 |
| Material interno | 12,300 |
| Total interno | 30,800 |
| Horas internas | 485 h |
| **Presupuesto comercial:** | |
| Coste total presupuestado | 35,200 |
| Precio de venta | 48,000 |
| **Resultados:** | |
| **Margen absoluto** | 48,000 - 35,200 = **12,800 EUR** |
| **Margen porcentual** | 12,800 / 48,000 * 100 = **26.7%** |

**Analisis adicional:**
- Desviacion interna: coste real (30,800) vs presupuestado (35,200) = **-4,400 EUR** (ahorro del 12.5%)
- El troquel se fabrico por menos de lo presupuestado, mejorando el margen real.

**Caso de troquel en perdidas:**
- Selling price: 22,000, Total cost: 28,500
- margin_eur = -6,500, margin_pct = -29.5%
- Requiere revision inmediata de pricing o proceso.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `pk_dies` | dies | CLUSTERED | Base |
| `uq_dies_die_number` | dies | UNIQUE | Unicidad troquel |
| `ix_dies_status` | dies | NONCLUSTERED | Filtro estado |
| `pk_die_cost_breakdown` | die_cost_breakdown | CLUSTERED | Subquery comercial |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Analista Financiero (ROI y Viabilidad)** | **#21** | Propietario: rentabilidad troquel |
| Experto en Seguimiento de Diseno y Fabricacion | #29 | Costes proveedor externo |
| Experto en Diseno de Troqueles | #25 | Costes de diseno |
| Analista de Negocio | #16 | Pricing estrategico |

**Justificacion:** El Experto #21 evalua la viabilidad de cada inversion en utillaje. Un troquel con margen negativo es el peor escenario financiero: inversión fija sin retorno. Su obsesion: cada euro invertido debe generar valor.
