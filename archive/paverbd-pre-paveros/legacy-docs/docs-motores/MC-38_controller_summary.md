# MC-38: Controller Summary (Resumen de Controlador Financiero)

**Motor de Calculo:** MC-38
**Tribunal:** 6 — Sostenibilidad y Finanzas
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Resumen Financiero del Controller |
| **Vista SQL** | `financial.v_controller_summary` |
| **Schema** | `financial` |
| **Proposito** | Vista 360 del estado financiero por empresa/ano fiscal: costes laborales (con provision indemnizacion), amortizaciones de activos, gastos directos/indirectos, facturacion, EBITDA estimado y tarifa horaria calculada. Es el cuadro de mando financiero completo para el controller. Motor mas complejo del Tribunal 6 con 5 CTEs y FULL OUTER JOINs. |

---

## 2. TABLAS FUENTE

### 2.1 costing.gct_staff_costs (Costes de personal)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| staff_id | uniqueidentifier | SI | FK empleado |
| company_id | tinyint | NO | **GROUP BY** empresa |
| fiscal_year | int | NO | **GROUP BY** ano |
| is_direct | bit | NO | Clasificacion directo/indirecto |
| annual_gross_salary_eur | decimal(9,?) | NO | Salario bruto |
| social_security_eur | decimal(9,?) | SI | Seguridad social |
| total_cost_eur | decimal(9,?) | SI | Coste total (bruto + SS) |
| severance_provision_eur | decimal(9,?) | NO | Provision indemnizacion |
| is_active | bit | NO | Filtro |

### 2.2 costing.gct_assets (Activos amortizables)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| company_id | tinyint | NO | **GROUP BY** empresa |
| annual_depreciation_eur | decimal(9,?) | SI | Amortizacion anual |
| is_active | bit | NO | Filtro |

### 2.3 costing.gct_expenses (Gastos generales)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| company_id | tinyint | NO | **GROUP BY** empresa |
| fiscal_year | int | NO | **GROUP BY** ano |
| annual_amount_eur | decimal(9,?) | NO | Importe anual |
| is_direct | bit | NO | Clasificacion |
| is_active | bit | NO | Filtro |

### 2.4 financial.invoices (Facturacion)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| company_id | tinyint | NO | **GROUP BY** empresa |
| invoice_date | date | NO | YEAR para grupo |
| total_amount_eur | decimal(9,?) | NO | Importe factura |
| status | varchar(20) | NO | 'paid', 'sent', 'overdue' |

### 2.5 costing.hourly_rate_config (Tarifa horaria)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| company_id | tinyint | NO | JOIN |
| fiscal_year | int | NO | JOIN |
| calculated_hourly_rate | decimal(9,?) | SI | Tarifa calculada |
| is_active | bit | NO | Filtro |

---

## 3. FORMULA MOLECULAR — Paso a paso

### CTE 1: `staff_costs` — Costes laborales agrupados

```sql
WITH staff_costs AS (
    SELECT
        company_id, fiscal_year,
        COUNT(*) AS total_employees,
        SUM(CASE WHEN is_direct = 1 THEN 1 ELSE 0 END) AS direct_employees,
        SUM(CASE WHEN is_direct = 0 THEN 1 ELSE 0 END) AS indirect_employees,
        SUM(annual_gross_salary_eur)  AS total_salaries,
        SUM(social_security_eur)      AS total_ss,
        SUM(total_cost_eur)           AS total_labor_cost,
        SUM(severance_provision_eur)  AS total_severance_provision,
        SUM(total_cost_eur) + SUM(ISNULL(severance_provision_eur, 0))
                                      AS total_cost_with_severance,
        AVG(annual_gross_salary_eur)  AS avg_salary,
        AVG(severance_provision_eur)  AS avg_severance
    FROM costing.gct_staff_costs
    WHERE is_active = 1
    GROUP BY company_id, fiscal_year
)
```

### CTE 2: `asset_costs` — Amortizaciones

```sql
asset_costs AS (
    SELECT
        company_id,
        COUNT(*) AS total_assets,
        SUM(CASE WHEN annual_depreciation_eur > 0
                 THEN annual_depreciation_eur ELSE 0 END) AS total_depreciation
    FROM costing.gct_assets
    WHERE is_active = 1
    GROUP BY company_id
)
```

### CTE 3: `expense_costs` — Gastos directos/indirectos

```sql
expense_costs AS (
    SELECT
        company_id, fiscal_year,
        SUM(CASE WHEN is_direct = 1 THEN annual_amount_eur ELSE 0 END) AS direct_expenses,
        SUM(CASE WHEN is_direct = 0 THEN annual_amount_eur ELSE 0 END) AS indirect_expenses,
        SUM(annual_amount_eur) AS total_expenses
    FROM costing.gct_expenses
    WHERE is_active = 1
    GROUP BY company_id, fiscal_year
)
```

### CTE 4: `invoicing` — Facturacion

```sql
invoicing AS (
    SELECT
        company_id, YEAR(invoice_date) AS fiscal_year,
        COUNT(*) AS total_invoices,
        SUM(total_amount_eur) AS total_invoiced,
        SUM(CASE WHEN status = 'paid' THEN total_amount_eur ELSE 0 END) AS total_collected,
        SUM(CASE WHEN status IN ('sent','overdue') THEN total_amount_eur ELSE 0 END) AS total_pending
    FROM financial.invoices
    GROUP BY company_id, YEAR(invoice_date)
)
```

### CTE 5: `hourly` — Tarifa horaria

```sql
hourly AS (
    SELECT company_id, fiscal_year, calculated_hourly_rate
    FROM costing.hourly_rate_config
    WHERE is_active = 1
)
```

### SELECT final con FULL OUTER JOINs:

```sql
SELECT
    ISNULL(s.company_id, ISNULL(e.company_id, i.company_id)) AS company_id,
    ISNULL(s.fiscal_year, ISNULL(e.fiscal_year, i.fiscal_year)) AS fiscal_year,
    -- Staff
    ISNULL(s.total_employees, 0), ISNULL(s.direct_employees, 0),
    ISNULL(s.indirect_employees, 0),
    ISNULL(s.total_salaries, 0), ISNULL(s.total_ss, 0),
    ISNULL(s.total_labor_cost, 0),
    ISNULL(s.total_severance_provision, 0),
    ISNULL(s.total_cost_with_severance, 0),
    ISNULL(s.avg_salary, 0), ISNULL(s.avg_severance, 0),
    -- Assets
    ISNULL(a.total_assets, 0), ISNULL(a.total_depreciation, 0),
    -- Expenses
    ISNULL(e.direct_expenses, 0), ISNULL(e.indirect_expenses, 0),
    ISNULL(e.total_expenses, 0),

    -- GRAN TOTAL COSTE
    ISNULL(s.total_cost_with_severance, 0)
        + ISNULL(a.total_depreciation, 0)
        + ISNULL(e.total_expenses, 0) AS grand_total_cost,

    -- Invoicing
    ISNULL(i.total_invoices, 0), ISNULL(i.total_invoiced, 0),
    ISNULL(i.total_collected, 0), ISNULL(i.total_pending, 0),

    -- EBITDA ESTIMADO
    ISNULL(i.total_invoiced, 0) - (
        ISNULL(s.total_cost_with_severance, 0)
        + ISNULL(a.total_depreciation, 0)
        + ISNULL(e.total_expenses, 0)
    ) AS estimated_ebitda,

    -- Tarifa horaria
    ISNULL(h.calculated_hourly_rate, 0) AS hourly_rate

FROM staff_costs s
FULL OUTER JOIN asset_costs a ON s.company_id = a.company_id
FULL OUTER JOIN expense_costs e ON ISNULL(s.company_id, a.company_id) = e.company_id
    AND s.fiscal_year = e.fiscal_year
FULL OUTER JOIN invoicing i
    ON ISNULL(s.company_id, ISNULL(a.company_id, e.company_id)) = i.company_id
    AND ISNULL(s.fiscal_year, e.fiscal_year) = i.fiscal_year
LEFT JOIN hourly h
    ON ISNULL(s.company_id, ISNULL(a.company_id, ISNULL(e.company_id, i.company_id))) = h.company_id
    AND ISNULL(s.fiscal_year, ISNULL(e.fiscal_year, i.fiscal_year)) = h.fiscal_year;
```

### Formulas clave:

```
grand_total_cost = total_cost_with_severance + total_depreciation + total_expenses

estimated_ebitda = total_invoiced - grand_total_cost

total_cost_with_severance = total_labor_cost + total_severance_provision
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| company_id | tinyint | - | 1-9 | Empresa |
| fiscal_year | int | ano | 2024-2030 | Ano fiscal |
| total_employees | int | personas | 0-500 | Total empleados |
| direct_employees | int | personas | 0-N | Directos |
| indirect_employees | int | personas | 0-N | Indirectos |
| total_salaries | decimal | EUR | 0-10M | Masa salarial |
| total_ss | decimal | EUR | 0-3M | Seguridad social total |
| total_labor_cost | decimal | EUR | 0-13M | Coste laboral |
| total_severance_provision | decimal | EUR | 0-2M | Provision indemnizacion |
| total_cost_with_severance | decimal | EUR | 0-15M | Laboral + indemnizacion |
| avg_salary | decimal | EUR | 0-150K | Salario medio |
| total_assets | int | activos | 0-500 | Activos amortizables |
| total_depreciation | decimal | EUR | 0-5M | Amortizacion total |
| direct_expenses | decimal | EUR | 0-5M | Gastos directos |
| indirect_expenses | decimal | EUR | 0-3M | Gastos indirectos |
| total_expenses | decimal | EUR | 0-8M | Gastos totales |
| **grand_total_cost** | decimal | EUR | 0-28M | **Coste total empresa** |
| total_invoices | int | facturas | 0-N | Facturas emitidas |
| total_invoiced | decimal | EUR | 0-30M | Facturacion total |
| total_collected | decimal | EUR | 0-30M | Cobrado |
| total_pending | decimal | EUR | 0-5M | Pendiente cobro |
| **estimated_ebitda** | decimal | EUR | -5M a 10M | **EBITDA estimado** |
| **hourly_rate** | decimal | EUR/h | 0-200 | Tarifa horaria calculada |

---

## 5. JOINS Y RELACIONES

```
staff_costs s (CTE)
    |
    |-- FULL OUTER JOIN asset_costs a ON company_id
    |-- FULL OUTER JOIN expense_costs e ON company_id + fiscal_year
    |-- FULL OUTER JOIN invoicing i ON company_id + fiscal_year
    |-- LEFT JOIN hourly h ON company_id + fiscal_year
```

**FULL OUTER JOIN:** Garantiza que aparezcan empresas/anos aunque falten datos en alguna CTE. Los ISNULL coalesce company_id y fiscal_year de la primera fuente disponible.

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directos sobre las tablas de costing.

---

## 7. DEPENDENCIAS

```
MC-38 (Controller Summary)
  |
  |-- depende de --> costing.gct_staff_costs (personal)
  |-- depende de --> costing.gct_assets (activos)
  |-- depende de --> costing.gct_expenses (gastos)
  |-- depende de --> financial.invoices (facturacion)
  |-- depende de --> costing.hourly_rate_config (tarifa)
  |
  |-- alimentado por --> MC-24 (CET) — datos salariales base
  |-- alimentado por --> MC-37 (Margen Proyecto) — ingresos
  |-- alimenta a --> Cuadro de mando direccion
  |-- alimenta a --> Budget vs Actual reporting
```

---

## 8. EJEMPLO NUMERICO

**Empresa 1, Ano fiscal 2026:**

| Componente | Importe EUR |
|---|---|
| Total salarios | 840,000 |
| Seguridad social | 255,000 |
| Total laboral | 1,095,000 |
| Provision indemnizacion | 42,000 |
| **Laboral con indemnizacion** | **1,137,000** |
| Amortizaciones (25 activos) | 185,000 |
| Gastos directos | 320,000 |
| Gastos indirectos | 180,000 |
| **Total gastos** | **500,000** |
| **GRAND TOTAL COST** | **1,822,000** |
| Facturacion total (120 facturas) | 2,350,000 |
| Cobrado | 2,100,000 |
| Pendiente | 250,000 |
| **EBITDA estimado** | **528,000** |
| Tarifa horaria | 38.50 EUR/h |

**Interpretacion:** EBITDA estimado de 528K EUR sobre facturacion de 2.35M = margen bruto 22.5%. Pendiente de cobro 250K EUR (10.6% de facturacion) — vigilar.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `ix_gctstaff_company_year` | gct_staff_costs | NONCLUSTERED | GROUP BY empresa+ano |
| `ix_gctasset_company` | gct_assets | NONCLUSTERED | GROUP BY empresa |
| `ix_gctexp_company_year` | gct_expenses | NONCLUSTERED | GROUP BY empresa+ano |
| `PK_invoices` | invoices | CLUSTERED | Agregacion facturas |
| `IX_invoices_customer_id` | invoices | NONCLUSTERED | Filtros adicionales |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Analista Financiero (ROI y Viabilidad)** | **#21** | Propietario: vision financiera 360 |
| Analista de Negocio | #16 | KPIs estrategicos |
| Experto en RRHH | #31 | Datos laborales y provision |

**Justificacion:** El Experto #21 necesita una vision consolidada de todos los costes e ingresos para evaluar la viabilidad del negocio. El EBITDA estimado y la tarifa horaria son las metricas de decision mas criticas.
