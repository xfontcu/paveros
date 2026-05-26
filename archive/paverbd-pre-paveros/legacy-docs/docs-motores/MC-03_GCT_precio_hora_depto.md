# MC-03: GCT Precio Hora Departamento

**Tribunal:** 1 - Costes y Rentabilidad
**Fecha:** 2026-03-25
**Migración origen:** V022 (022_motor_gct_precio_hora.sql)

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | GCT Precio Hora Departamento |
| **Vista/SP** | `costing.v_gct_department_hourly_rate` |
| **Schema** | `costing` |
| **Tipo objeto** | VIEW |
| **Propósito** | Calcular el precio hora real de cada departamento productivo de cada empresa, sumando todos los componentes de coste (personal directo, personal indirecto, amortización, gastos directos, gastos indirectos prorrateados y beneficio objetivo) y dividiendo entre las horas facturables efectivas. Es la BASE de la pirámide GCT y el motor más complejo del Tribunal 1. |

---

## 2. TABLAS FUENTE

### 2.1 costing.gct_config (tabla base -- configuración por departamento/empresa/año)

| Columna | Tipo SQL | Descripción | Uso en la vista |
|---------|----------|-------------|-----------------|
| `id` | UNIQUEIDENTIFIER | PK | Expuesto como `config_id` |
| `department_id` | UNIQUEIDENTIFIER | FK a box00_adn.departments | JOIN principal + GROUP BY; NULL = empresa completa (excluido por WHERE) |
| `company_id` | TINYINT | FK a box00_adn.companies | JOIN con companies + filtro en CTEs |
| `fiscal_year` | INT | Ejercicio fiscal (2020-2050) | JOIN con CTEs de staff, expenses |
| `working_days` | DECIMAL(7,2) | Días laborables al año | Componente de billable_hours. Ej: 218.8 |
| `hours_per_day` | DECIMAL(3,1) | Horas por jornada | Componente de billable_hours. Ej: 8.0 |
| `efficiency_factor` | DECIMAL(5,4) | Factor eficiencia (0-1) | Componente de billable_hours. Ej: 0.8800 |
| `direct_staff_count` | INT | Operarios directos | Componente de billable_hours |
| `indirect_staff_count` | INT | Personal indirecto | Informativo (no entra en fórmula horas) |
| `profit_target_eur` | DECIMAL(12,2) | Beneficio objetivo anual | Sumando en total_cost_eur |
| `is_active` | BIT | Filtro activo | WHERE cfg.is_active = 1 |

**Constraints relevantes:**
- `UNIQUE (department_id, company_id, fiscal_year)` -- máximo 1 configuración por depto/empresa/año
- `CHECK efficiency_factor > 0 AND <= 1`
- `CHECK working_days > 0 AND <= 365`
- `CHECK hours_per_day > 0 AND <= 24`

### 2.2 costing.gct_staff_costs (tabla base -- costes de personal)

| Columna | Tipo SQL | Descripción | Uso en CTE staff_agg |
|---------|----------|-------------|---------------------|
| `department_id` | UNIQUEIDENTIFIER | FK a departments | GROUP BY + JOIN con cfg |
| `company_id` | TINYINT | FK a companies | GROUP BY + JOIN con cfg |
| `fiscal_year` | INT | Ejercicio fiscal | GROUP BY + JOIN con cfg |
| `is_direct` | BIT | 1=directo, 0=indirecto | CASE WHEN para separar costes |
| `annual_gross_salary_eur` | DECIMAL(12,2) | Salario bruto anual | SUM para salarios directos/indirectos |
| `social_security_pct` | DECIMAL(5,2) | % Seguridad Social | Calculada (columna PERSISTED) |
| `social_security_eur` | DECIMAL(12,2) PERSISTED | = bruto * ss_pct / 100 | SUM para SS directa/indirecta |
| `total_cost_eur` | DECIMAL(12,2) PERSISTED | = bruto + SS | SUM para coste total por tipo |
| `is_active` | BIT | Filtro | WHERE s.is_active = 1 |

**Columnas PERSISTED (calculadas automáticamente):**
```sql
social_security_eur = CAST(annual_gross_salary_eur * social_security_pct / 100.0 AS DECIMAL(12,2))
total_cost_eur      = CAST(annual_gross_salary_eur + annual_gross_salary_eur * social_security_pct / 100.0 AS DECIMAL(12,2))
```

### 2.3 costing.gct_assets (tabla base -- activos con amortización)

| Columna | Tipo SQL | Descripción | Uso en CTE asset_agg |
|---------|----------|-------------|---------------------|
| `department_id` | UNIQUEIDENTIFIER | FK a departments | GROUP BY + JOIN con cfg |
| `company_id` | TINYINT | FK a companies | GROUP BY + JOIN con cfg |
| `purchase_price_eur` | DECIMAL(12,2) | Precio de compra | Base para amortización |
| `useful_life_years` | INT | Vida útil en años | Divisor para amortización |
| `annual_depreciation_eur` | DECIMAL(12,2) PERSISTED | = precio / vida_util | SUM para depreciation_eur |
| `machine_id` | UNIQUEIDENTIFIER | FK a master.machines (opcional) | No usado en vista, solo trazabilidad |
| `is_active` | BIT | Filtro | WHERE a.is_active = 1 |

**Columna PERSISTED:**
```sql
annual_depreciation_eur = CASE WHEN useful_life_years > 0
                          THEN CAST(purchase_price_eur / useful_life_years AS DECIMAL(12,2))
                          ELSE 0.00 END
```

### 2.4 costing.gct_expenses (tabla base -- gastos directos e indirectos)

| Columna | Tipo SQL | Descripción | Uso en CTEs direct_exp / indirect_exp |
|---------|----------|-------------|--------------------------------------|
| `department_id` | UNIQUEIDENTIFIER | NULL = gasto empresa (indirecto) | Discrimina directo vs indirecto |
| `company_id` | TINYINT | FK a companies | GROUP BY + JOIN |
| `fiscal_year` | INT | Ejercicio fiscal | GROUP BY + JOIN |
| `is_direct` | BIT | 1=directo depto, 0=indirecto empresa | WHERE para separar en 2 CTEs |
| `annual_amount_eur` | DECIMAL(12,2) | Importe anual | SUM en cada CTE |
| `expense_type` | VARCHAR(30) | Categoría del gasto | No usado en cálculo, solo informativo |
| `is_active` | BIT | Filtro | WHERE e.is_active = 1 |

**Regla de discriminación:**
- `is_direct = 1 AND department_id IS NOT NULL` → gasto directo del departamento
- `is_direct = 0 AND department_id IS NULL` → gasto indirecto de empresa (se prorratean)

### 2.5 box00_adn.departments (tabla ADN)

| Columna | Tipo SQL | Uso en MC-03 |
|---------|----------|--------------|
| `id` | UNIQUEIDENTIFIER | PK; INNER JOIN con cfg.department_id |
| `code` | VARCHAR | Expuesto como `department_code` |
| `name` | NVARCHAR | Expuesto como `department_name` |

### 2.6 box00_adn.companies (tabla ADN)

| Columna | Tipo SQL | Uso en MC-03 |
|---------|----------|--------------|
| `company_id` | TINYINT | PK; INNER JOIN con cfg.company_id |
| `name` | NVARCHAR(100) | Expuesto como `company_name` |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: CTE `staff_agg` -- Agregación de costes de personal por departamento

```sql
SELECT
    s.department_id,
    s.company_id,
    s.fiscal_year,
    SUM(CASE WHEN s.is_direct = 1 THEN s.total_cost_eur ELSE 0 END)           AS direct_staff_cost_eur,
    SUM(CASE WHEN s.is_direct = 0 THEN s.total_cost_eur ELSE 0 END)           AS indirect_staff_cost_eur,
    SUM(CASE WHEN s.is_direct = 1 THEN s.annual_gross_salary_eur ELSE 0 END)  AS direct_salaries_eur,
    SUM(CASE WHEN s.is_direct = 1 THEN s.social_security_eur ELSE 0 END)      AS direct_ss_eur,
    SUM(CASE WHEN s.is_direct = 0 THEN s.annual_gross_salary_eur ELSE 0 END)  AS indirect_salaries_eur,
    SUM(CASE WHEN s.is_direct = 0 THEN s.social_security_eur ELSE 0 END)      AS indirect_ss_eur
FROM costing.gct_staff_costs s
WHERE s.is_active = 1
GROUP BY s.department_id, s.company_id, s.fiscal_year
```

**Notación:**
```
CosteDirPersonal  = Σ (bruto_i + SS_i)  donde is_direct = 1
CosteIndPersonal  = Σ (bruto_j + SS_j)  donde is_direct = 0
```

### Paso 2: CTE `asset_agg` -- Agregación de amortización por departamento

```sql
SELECT
    a.department_id,
    a.company_id,
    SUM(a.annual_depreciation_eur) AS depreciation_eur,
    COUNT(*)                       AS asset_count
FROM costing.gct_assets a
WHERE a.is_active = 1
GROUP BY a.department_id, a.company_id
```

**Notación:**
```
Amortización = Σ (precio_compra_k / vida_util_k)  para cada activo k del departamento
```

### Paso 3: CTE `direct_exp` -- Gastos directos del departamento

```sql
SELECT
    e.department_id,
    e.company_id,
    e.fiscal_year,
    SUM(e.annual_amount_eur) AS direct_expenses_eur
FROM costing.gct_expenses e
WHERE e.is_active = 1
    AND e.is_direct = 1
    AND e.department_id IS NOT NULL
GROUP BY e.department_id, e.company_id, e.fiscal_year
```

### Paso 4: CTE `indirect_exp` -- Gastos indirectos de empresa (a prorratear)

```sql
SELECT
    e.company_id,
    e.fiscal_year,
    SUM(e.annual_amount_eur) AS total_indirect_expenses_eur
FROM costing.gct_expenses e
WHERE e.is_active = 1
    AND e.is_direct = 0
    AND e.department_id IS NULL
GROUP BY e.company_id, e.fiscal_year
```

### Paso 5: CTE `dept_count` -- Contar departamentos para prorrateo

```sql
SELECT
    c.company_id,
    c.fiscal_year,
    COUNT(DISTINCT c.department_id) AS num_departments
FROM costing.gct_config c
WHERE c.is_active = 1 AND c.department_id IS NOT NULL
GROUP BY c.company_id, c.fiscal_year
```

### Paso 6: Gastos indirectos prorrateados

```
                                              total_indirect_expenses_eur
prorated_indirect_expenses_eur = ─────────────────────────────────────────────
                                  NULLIF(ISNULL(num_departments, 1), 0)
```

**Regla:** Los gastos indirectos de empresa se dividen equitativamente entre todos los departamentos con configuración GCT activa.

### Paso 7: Horas facturables

```
billable_hours = direct_staff_count × working_days × hours_per_day × efficiency_factor
```

**Notación matemática:**
```
H = N × D × h × η

donde:
  N = número de operarios directos
  D = días laborables (ej: 218.8)
  h = horas por jornada (ej: 8.0)
  η = factor de eficiencia (ej: 0.88)
```

### Paso 8: Coste total departamento

```
total_cost_eur = direct_staff_cost_eur
               + depreciation_eur
               + direct_expenses_eur
               + indirect_staff_cost_eur
               + prorated_indirect_expenses_eur
               + profit_target_eur
```

**Notación matemática:**
```
C_total = C_directo_personal + Amortización + G_directos + C_indirecto_personal + G_indirectos_prorrateados + Beneficio_objetivo
```

### Paso 9: FÓRMULA FINAL -- Precio hora departamento

```
                    C_total
hourly_rate_eur = ──────────
                      H

                 direct_staff_cost + depreciation + direct_expenses
                 + indirect_staff_cost + (indirect_expenses / num_depts)
                 + profit_target
               = ──────────────────────────────────────────────────────────
                  direct_staff_count × working_days × hours_per_day × efficiency
```

**Protección division-by-zero:**
```sql
NULLIF(cfg.direct_staff_count * cfg.working_days * cfg.hours_per_day * cfg.efficiency_factor, 0)
```

**CAST final:** `DECIMAL(10,4)`

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango esperado | Descripción |
|-------|----------|--------|----------------|-------------|
| `config_id` | UNIQUEIDENTIFIER | - | - | PK de gct_config |
| `department_id` | UNIQUEIDENTIFIER | - | - | FK al departamento |
| `department_code` | VARCHAR | - | MEC, MNT, PROD... | Código del departamento |
| `department_name` | NVARCHAR | - | - | Nombre legible del departamento |
| `company_id` | TINYINT | - | 10, 20, 30 | ID de la empresa |
| `company_name` | NVARCHAR(100) | - | - | Nombre de la empresa |
| `fiscal_year` | INT | Año | 2026 | Ejercicio fiscal |
| `working_days` | DECIMAL(7,2) | Días | 200-230 | Días laborables configurados |
| `hours_per_day` | DECIMAL(3,1) | Horas | 7.0-8.5 | Horas por jornada |
| `efficiency_factor` | DECIMAL(5,4) | Ratio | 0.80-0.95 | Factor de eficiencia real |
| `direct_staff_count` | INT | Personas | 1-50 | Operarios directos en el departamento |
| `indirect_staff_count` | INT | Personas | 0-10 | Personal indirecto del departamento |
| `profit_target_eur` | DECIMAL(12,2) | EUR | 0-100.000 | Objetivo de beneficio del departamento |
| `direct_staff_cost_eur` | DECIMAL(12,2) | EUR | 30.000-2.000.000 | Salarios + SS del personal directo |
| `direct_salaries_eur` | DECIMAL(12,2) | EUR | 20.000-1.500.000 | Solo salarios brutos directos |
| `direct_ss_eur` | DECIMAL(12,2) | EUR | 7.000-500.000 | Solo Seguridad Social directa |
| `indirect_staff_cost_eur` | DECIMAL(12,2) | EUR | 0-500.000 | Salarios + SS del personal indirecto |
| `depreciation_eur` | DECIMAL(12,2) | EUR | 0-200.000 | Amortización anual de activos |
| `asset_count` | INT | Unidades | 0-50 | Número de activos amortizables |
| `direct_expenses_eur` | DECIMAL(12,2) | EUR | 0-300.000 | Gastos asignados al departamento |
| `prorated_indirect_expenses_eur` | DECIMAL(12,2) | EUR | 0-100.000 | Gastos empresa / num_departamentos |
| `billable_hours` | DECIMAL(12,2) | Horas | 500-30.000 | N * D * h * eta |
| `total_cost_eur` | DECIMAL(14,2) | EUR | 50.000-3.000.000 | Suma de todos los componentes |
| `hourly_rate_eur` | DECIMAL(10,4) | EUR/hora | 25,00-80,00 | **Precio hora del departamento** |

---

## 5. JOINS Y RELACIONES

```sql
FROM costing.gct_config cfg                                         -- TABLA DRIVER
    INNER JOIN box00_adn.departments d   ON cfg.department_id = d.id
    INNER JOIN box00_adn.companies co    ON cfg.company_id = co.company_id

    LEFT JOIN staff_agg sa               ON sa.department_id = cfg.department_id
                                        AND sa.company_id   = cfg.company_id
                                        AND sa.fiscal_year  = cfg.fiscal_year

    LEFT JOIN asset_agg aa               ON aa.department_id = cfg.department_id
                                        AND aa.company_id   = cfg.company_id

    LEFT JOIN direct_exp de              ON de.department_id = cfg.department_id
                                        AND de.company_id   = cfg.company_id
                                        AND de.fiscal_year  = cfg.fiscal_year

    LEFT JOIN indirect_exp ie            ON ie.company_id    = cfg.company_id
                                        AND ie.fiscal_year  = cfg.fiscal_year

    LEFT JOIN dept_count dc              ON dc.company_id    = cfg.company_id
                                        AND dc.fiscal_year  = cfg.fiscal_year

WHERE cfg.is_active = 1
  AND cfg.department_id IS NOT NULL      -- Solo departamentos, no configuraciones empresa
```

**Detalle de cada JOIN:**

| JOIN | Tipo | Condición | Motivo del LEFT |
|------|------|-----------|-----------------|
| `departments d` | INNER | `cfg.department_id = d.id` | Obligatorio: todo departamento debe existir |
| `companies co` | INNER | `cfg.company_id = co.company_id` | Obligatorio: toda empresa debe existir |
| `staff_agg sa` | LEFT | `(department_id, company_id, fiscal_year)` | Puede no haber personal cargado aún |
| `asset_agg aa` | LEFT | `(department_id, company_id)` | Puede no haber activos en el departamento |
| `direct_exp de` | LEFT | `(department_id, company_id, fiscal_year)` | Puede no haber gastos directos |
| `indirect_exp ie` | LEFT | `(company_id, fiscal_year)` | Puede no haber gastos indirectos empresa |
| `dept_count dc` | LEFT | `(company_id, fiscal_year)` | Fallback a 1 si no hay conteo |

**Nota sobre asset_agg:** No tiene `fiscal_year` en el JOIN porque la amortización es una propiedad del activo, no del año. Un activo se amortiza igual cada año de su vida útil.

---

## 6. TRIGGERS ASOCIADOS

### Triggers que alimentan este motor (directamente sobre tablas fuente):

No hay triggers SQL definidos explícitamente sobre las tablas GCT. Los datos se gestionan mediante INSERT/UPDATE/DELETE desde el backend Python (endpoints CRUD):

| Tabla | Endpoint backend | Efecto en MC-03 |
|-------|-----------------|------------------|
| `costing.gct_config` | POST/PUT `/costing/gct/config` | Modifica horas facturables y beneficio objetivo |
| `costing.gct_staff_costs` | POST/PUT `/costing/gct/staff` | Modifica coste de personal directo/indirecto |
| `costing.gct_assets` | POST/PUT `/costing/gct/assets` | Modifica amortización |
| `costing.gct_expenses` | POST/PUT `/costing/gct/expenses` | Modifica gastos directos/indirectos |

### Triggers que consumen este motor:

Ninguno directamente. Consumido por:
- MC-02 (`v_gct_company_hourly_rate`) -- agrega a nivel empresa
- MC-01 (`v_gct_group_hourly_rate`) -- vía MC-02, agrega a nivel grupo
- Backend: endpoint `/costing/gct/department-rate`
- Frontend: componente CostingDashboard

---

## 7. DEPENDENCIAS

```
MC-01 (grupo) ← MC-02 (empresa) ← MC-03 (departamento)
                                        │
                                        ├── costing.gct_config          (configuración horas/eficiencia)
                                        ├── costing.gct_staff_costs     (personal directo/indirecto)
                                        ├── costing.gct_assets          (activos + amortización)
                                        ├── costing.gct_expenses        (gastos directos + indirectos empresa)
                                        ├── box00_adn.departments       (código y nombre departamento)
                                        └── box00_adn.companies         (nombre empresa)
```

**MC-03 es la base de la pirámide GCT. No depende de ningún otro motor.**

**Es consumido por:**
- MC-02 (agregación a nivel empresa)
- MC-01 (transitivamente, a nivel grupo)

---

## 8. EJEMPLO NUMERICO

### Escenario: Departamento Mecanizado (MEC) de Paver (10), año fiscal 2026

**Configuración (gct_config):**
```
working_days       = 218.80
hours_per_day      = 8.0
efficiency_factor  = 0.8800
direct_staff_count = 10
profit_target_eur  = 25.000,00
```

**Personal (gct_staff_costs):**

| Empleado | is_direct | bruto_anual | SS 33% | total_cost |
|----------|:---------:|------------:|-------:|-----------:|
| Operario 1 | 1 | 28.000 | 9.240 | 37.240 |
| Operario 2 | 1 | 27.500 | 9.075 | 36.575 |
| ... (8 más) | 1 | ~28.000 | ~9.240 | ~37.240 |
| Encargado | 0 | 35.000 | 11.550 | 46.550 |
| Jefe Taller | 0 | 42.000 | 13.860 | 55.860 |

```
direct_staff_cost_eur   = 10 × 37.240 (media) = 372.400,00
indirect_staff_cost_eur = 46.550 + 55.860       = 102.410,00
```

**Activos (gct_assets):**

| Activo | precio_compra | vida_util | amortización_anual |
|--------|-------------:|----------:|-------------------:|
| CNC Mazak | 180.000 | 10 | 18.000 |
| CNC Haas | 120.000 | 10 | 12.000 |
| Rectificadora | 85.000 | 8 | 10.625 |

```
depreciation_eur = 18.000 + 12.000 + 10.625 = 40.625,00
asset_count      = 3
```

**Gastos directos (gct_expenses, is_direct=1):**

| Gasto | tipo | importe |
|-------|------|--------:|
| Herramientas corte | herramientas | 12.000 |
| Consumibles mecanizado | consumibles | 8.500 |
| EPIs taller | otro | 3.200 |

```
direct_expenses_eur = 12.000 + 8.500 + 3.200 = 23.700,00
```

**Gastos indirectos empresa (gct_expenses, is_direct=0, department_id IS NULL):**
```
total_indirect_expenses_eur = 60.000,00 (alquiler + luz + seguros + informatica)
num_departments (de gct_config activos con department_id) = 4
```

```
prorated_indirect_expenses_eur = 60.000 / 4 = 15.000,00
```

**Cálculo final:**

```
billable_hours = 10 × 218.80 × 8.0 × 0.88 = 15.403,52 horas

total_cost_eur = 372.400,00     (personal directo)
               + 40.625,00      (amortización)
               + 23.700,00      (gastos directos)
               + 102.410,00     (personal indirecto)
               + 15.000,00      (gastos indirectos prorrateados)
               + 25.000,00      (beneficio objetivo)
               = 579.135,00 EUR

hourly_rate_eur = 579.135,00 / 15.403,52 = 37,5965 EUR/hora
```

---

## 9. INDICES CRITICOS

| Índice | Tabla | Columnas | Tipo | Impacto |
|--------|-------|----------|------|---------|
| `pk_gct_config` | `costing.gct_config` | `(id)` | PK Clustered | Acceso driver |
| `uq_gctcfg_dept_company_year` | `costing.gct_config` | `(department_id, company_id, fiscal_year)` | Unique | Garantiza unicidad configuración |
| `ix_gctcfg_company_year` | `costing.gct_config` | `(company_id, fiscal_year) WHERE is_active=1` | Filtrado | Acelera el WHERE + filtro activo |
| `pk_gct_staff_costs` | `costing.gct_staff_costs` | `(id)` | PK Clustered | - |
| `ix_gctstaff_dept_year` | `costing.gct_staff_costs` | `(department_id, fiscal_year) WHERE is_active=1` | Filtrado | **Crítico para CTE staff_agg** |
| `ix_gctstaff_company_year` | `costing.gct_staff_costs` | `(company_id, fiscal_year) WHERE is_active=1` | Filtrado | Alternativo por empresa |
| `pk_gct_assets` | `costing.gct_assets` | `(id)` | PK Clustered | - |
| `ix_gctasset_dept` | `costing.gct_assets` | `(department_id) WHERE is_active=1` | Filtrado | **Crítico para CTE asset_agg** |
| `ix_gctasset_company` | `costing.gct_assets` | `(company_id) WHERE is_active=1` | Filtrado | Alternativo por empresa |
| `fk_gctasset_machine` | `costing.gct_assets` | `(machine_id)` | FK | Trazabilidad con master.machines |
| `pk_gct_expenses` | `costing.gct_expenses` | `(id)` | PK Clustered | - |
| `ix_gctexp_company_year` | `costing.gct_expenses` | `(company_id, fiscal_year) WHERE is_active=1` | Filtrado | **Crítico para CTEs direct_exp e indirect_exp** |
| `ix_gctexp_dept_year` | `costing.gct_expenses` | `(department_id, fiscal_year) WHERE is_active=1` | Filtrado | Acelera gastos directos por depto |

**Índice más importante:** `ix_gctstaff_dept_year` porque el CTE staff_agg es el que más filas procesa (un registro por empleado).

---

## 10. EXPERTO RESPONSABLE

| Campo | Valor |
|-------|-------|
| **Experto principal** | #21 Director Financiero |
| **Misión** | "Saber donde esta cada euro" |
| **Validación** | Confirma que la fórmula refleja exactamente la estructura de costes real de cada departamento, incluyendo el prorrateo equitativo de indirectos |
| **Experto secundario** | #06 Responsable Producción |
| **Misión secundaria** | "Coste real por golpe" -- valida que los datos de personal directo, eficiencia y días sean correctos |
| **Experto terciario** | #16 Business Analyst |
| **Misión terciaria** | "Solo datos que ayuden a decidir" -- valida que el desglose sea suficientemente granular para tomar decisiones |
