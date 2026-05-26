# MC-37: Margen por Proyecto

**Motor de Calculo:** MC-37
**Tribunal:** 6 — Sostenibilidad y Finanzas
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Margen de Rentabilidad por Proyecto |
| **Vista SQL** | `financial.v_project_margin` |
| **Schema** | `financial` |
| **Proposito** | Agregar ingresos, costes y margen total por proyecto comercial. Incluye OEE medio y volumenes de produccion/envio. Es la vista financiera clave para evaluar la rentabilidad real de cada proyecto de estampacion. |

---

## 2. TABLAS FUENTE

### 2.1 financial.project_profitability (Rentabilidad mensual por proyecto)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| project_id | uniqueidentifier | NO | FK proyecto, **GROUP BY** |
| period_month | date | NO | Mes del periodo |
| total_revenue_eur | decimal(9,?) | SI | Ingresos totales (comp: piezas + tooling + extras) |
| total_cost_eur | decimal(9,?) | SI | Coste total (comp: material + labor + machine + sub + overhead + scrap + quality) |
| margin_eur | decimal(13,?) | SI | Margen = revenue - cost |
| pieces_produced | int | NO | Piezas producidas |
| pieces_shipped | int | NO | Piezas enviadas |
| oee_pct | decimal(5,?) | SI | OEE del periodo |

### 2.2 commercial.projects

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, JOIN |
| project_code | varchar(10) | SI | Codigo proyecto |
| project_name | nvarchar(400) | NO | Nombre proyecto |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    pp.project_id,
    p.project_code,
    p.project_name,

    SUM(pp.total_revenue_eur)   AS total_revenue,
    SUM(pp.total_cost_eur)      AS total_cost,
    SUM(pp.margin_eur)          AS total_margin,

    -- Margen porcentual
    CASE WHEN SUM(pp.total_revenue_eur) > 0
         THEN SUM(pp.margin_eur) / SUM(pp.total_revenue_eur) * 100
         ELSE 0
    END AS margin_pct,

    SUM(pp.pieces_produced) AS total_produced,
    SUM(pp.pieces_shipped)  AS total_shipped,
    AVG(pp.oee_pct)         AS avg_oee

FROM financial.project_profitability pp
JOIN commercial.projects p ON pp.project_id = p.id
GROUP BY pp.project_id, p.project_code, p.project_name;
```

### Formulas:

```
total_revenue = SUM(revenue_pieces + revenue_tooling + revenue_extras) por todos los meses
total_cost    = SUM(material + labor + machine + subcontract + overhead + scrap + quality)
total_margin  = SUM(margin_eur) = total_revenue - total_cost
margin_pct    = (total_margin / total_revenue) * 100
avg_oee       = AVG(oee_pct) por todos los meses del proyecto
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| project_id | uniqueidentifier | - | - | PK proyecto |
| project_code | varchar(10) | - | - | Codigo |
| project_name | nvarchar(400) | - | - | Nombre |
| **total_revenue** | decimal | EUR | 0-10M | Ingresos acumulados |
| **total_cost** | decimal | EUR | 0-10M | Costes acumulados |
| **total_margin** | decimal | EUR | -1M a 5M | Margen absoluto |
| **margin_pct** | decimal | % | -100 a 100 | Margen porcentual |
| total_produced | int | piezas | 0-N | Produccion total |
| total_shipped | int | piezas | 0-N | Envios totales |
| **avg_oee** | decimal | % | 0-100 | OEE medio proyecto |

---

## 5. JOINS Y RELACIONES

```
financial.project_profitability pp
    |
    |-- JOIN commercial.projects p ON pp.project_id = p.id

GROUP BY pp.project_id, p.project_code, p.project_name
```

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Efecto |
|---|---|---|
| `TR_project_auto_milestones` | commercial.projects | Auto-genera milestones al crear proyecto |
| `TR_project_status_dispatch` | commercial.projects | Emite evento al cambiar status |

---

## 7. DEPENDENCIAS

```
MC-37 (Margen Proyecto)
  |
  |-- depende de --> financial.project_profitability (datos mensuales)
  |-- depende de --> commercial.projects (maestro proyectos)
  |
  |-- alimenta a --> MC-38 (Controller Summary) — ingresos por empresa
  |-- alimenta a --> Financial Dashboard
  |-- alimenta a --> Decisiones de pricing y cotizacion
```

---

## 8. EJEMPLO NUMERICO

**Proyecto PROJ-2026-015 "Soporte motor BMW G30":**

| Mes | Revenue EUR | Cost EUR | Margin EUR | Piezas | OEE % |
|---|---|---|---|---|---|
| Ene | 45,000 | 38,000 | 7,000 | 12,000 | 82.1 |
| Feb | 52,000 | 41,500 | 10,500 | 14,000 | 84.5 |
| Mar | 48,000 | 40,200 | 7,800 | 13,000 | 81.3 |

**Totales:**
- total_revenue = 145,000 EUR
- total_cost = 119,700 EUR
- total_margin = 25,300 EUR
- **margin_pct = 25,300 / 145,000 * 100 = 17.4%**
- total_produced = 39,000
- total_shipped = 38,500
- avg_oee = 82.6%

**Interpretacion:** Margen 17.4% es aceptable para automocion (target > 15%). OEE medio 82.6% indica margen de mejora (objetivo > 85%).

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `pk_project_profit` | project_profitability | CLUSTERED | Base |
| `ix_pp_project_month` | project_profitability | NONCLUSTERED | GROUP BY proyecto |
| `pk_commercial_projects` | projects | CLUSTERED | JOIN |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Analista Financiero (ROI y Viabilidad)** | **#21** | Propietario: rentabilidad |
| Analista de Negocio | #16 | KPIs financieros |
| Experto Organizador Industrial | #30 | Relacion OEE-margen |

**Justificacion:** El Experto #21 monitoriza que cada proyecto sea rentable. Su obsesion: desperdicio de recursos. Tiempo tecnico en funciones sin valor = enemigo.
