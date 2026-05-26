# MC-02: GCT Precio Hora Empresa

**Tribunal:** 1 - Costes y Rentabilidad
**Fecha:** 2026-03-25
**Migración origen:** V022 (022_motor_gct_precio_hora.sql)

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | GCT Precio Hora Empresa |
| **Vista/SP** | `costing.v_gct_company_hourly_rate` |
| **Schema** | `costing` |
| **Tipo objeto** | VIEW |
| **Propósito** | Calcular el precio hora medio ponderado por empresa, agregando todos los departamentos de una empresa para un ejercicio fiscal dado. Nivel intermedio de la pirámide GCT: departamento → **empresa** → grupo. |

---

## 2. TABLAS FUENTE

Este motor consume exclusivamente la vista de nivel departamento:

### 2.1 costing.v_gct_department_hourly_rate (vista MC-03)

| Columna consumida | Tipo | Uso en MC-02 |
|-------------------|------|--------------|
| `company_id` | TINYINT | Clave de agrupación: identifica la empresa |
| `company_name` | NVARCHAR(100) | Clave de agrupación: nombre legible de la empresa |
| `fiscal_year` | INT | Clave de agrupación: ejercicio fiscal |
| `department_id` | UNIQUEIDENTIFIER | COUNT(DISTINCT) para contar departamentos |
| `direct_staff_cost_eur` | DECIMAL(12,2) | SUM para coste personal directo |
| `indirect_staff_cost_eur` | DECIMAL(12,2) | SUM para coste personal indirecto |
| `depreciation_eur` | DECIMAL(12,2) | SUM para amortización de activos |
| `direct_expenses_eur` | DECIMAL(12,2) | SUM para gastos directos |
| `prorated_indirect_expenses_eur` | DECIMAL(12,2) | SUM para gastos indirectos prorrateados |
| `profit_target_eur` | DECIMAL(12,2) | SUM para objetivo de beneficio |
| `billable_hours` | DECIMAL(12,2) | SUM para horas facturables |
| `total_cost_eur` | DECIMAL(14,2) | SUM para coste total |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: Agrupación por empresa y año fiscal

```sql
GROUP BY dhr.company_id, dhr.company_name, dhr.fiscal_year
```

### Paso 2: Campos agregados desde todos los departamentos de la empresa

```
department_count               = COUNT(DISTINCT dhr.department_id)

total_direct_staff_cost_eur    = SUM(dhr.direct_staff_cost_eur)
total_indirect_staff_cost_eur  = SUM(dhr.indirect_staff_cost_eur)
total_depreciation_eur         = SUM(dhr.depreciation_eur)
total_direct_expenses_eur      = SUM(dhr.direct_expenses_eur)
total_indirect_expenses_eur    = SUM(dhr.prorated_indirect_expenses_eur)
total_profit_target_eur        = SUM(dhr.profit_target_eur)
total_billable_hours           = SUM(dhr.billable_hours)
total_cost_eur                 = SUM(dhr.total_cost_eur)
```

### Paso 3: Fórmula central -- Precio hora empresa (media ponderada)

```
                         SUM(total_cost_eur)
hourly_rate_eur = ──────────────────────────────────
                   NULLIF(SUM(billable_hours), 0)
```

Notación matemática:

```
                  Σ (Coste_Total_Depto_j)
R_empresa_i = ─────────────────────────────────
                  Σ (Horas_Facturables_Depto_j)

donde j = departamentos de la empresa i
```

**Protección division-by-zero:** `NULLIF(..., 0)` devuelve NULL si no hay horas facturables.

**CAST final:** `DECIMAL(10,4)` -- 4 decimales de precisión.

**Importante:** Es una media ponderada por horas facturables, no una media aritmética de las tasas departamentales. Un departamento con 20 operarios directos pesa más que uno con 3.

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango esperado | Descripción |
|-------|----------|--------|----------------|-------------|
| `company_id` | TINYINT | - | 10, 20, 30 | ID de la empresa (Paver=10, Relem=20, Fontime=30) |
| `company_name` | NVARCHAR(100) | - | - | Nombre de la empresa |
| `fiscal_year` | INT | Año | 2020-2050 | Ejercicio fiscal |
| `department_count` | INT | Unidades | 1-20 | Departamentos con configuración GCT activa |
| `total_direct_staff_cost_eur` | DECIMAL | EUR | 50.000-3.000.000 | Coste bruto+SS de personal directo |
| `total_indirect_staff_cost_eur` | DECIMAL | EUR | 20.000-1.000.000 | Coste bruto+SS de personal indirecto |
| `total_depreciation_eur` | DECIMAL | EUR | 5.000-300.000 | Amortización anual de activos |
| `total_direct_expenses_eur` | DECIMAL | EUR | 10.000-500.000 | Gastos asignados directamente a departamentos |
| `total_indirect_expenses_eur` | DECIMAL | EUR | 5.000-200.000 | Gastos de empresa prorrateados entre departamentos |
| `total_profit_target_eur` | DECIMAL | EUR | 0-300.000 | Objetivo de beneficio |
| `total_billable_hours` | DECIMAL | Horas | 2.000-50.000 | Total horas facturables empresa |
| `total_cost_eur` | DECIMAL(14,2) | EUR | 100.000-5.000.000 | Suma de todos los componentes de coste |
| `hourly_rate_eur` | DECIMAL(10,4) | EUR/hora | 25,00-80,00 | **Precio hora medio ponderado de la empresa** |

---

## 5. JOINS Y RELACIONES

```
costing.v_gct_company_hourly_rate
    └── FROM costing.v_gct_department_hourly_rate dhr   (sin filtro WHERE adicional)
        └── GROUP BY dhr.company_id, dhr.company_name, dhr.fiscal_year
```

**No hay JOINs explícitos.** La vista agrega filas de MC-03.

Cadena completa de resolución:
```
MC-02 (empresa)
  └── MC-03 (departamento)
       ├── INNER JOIN box00_adn.departments d       ON cfg.department_id = d.id
       ├── INNER JOIN box00_adn.companies co         ON cfg.company_id = co.company_id
       ├── LEFT JOIN staff_agg sa                    ON (department_id, company_id, fiscal_year)
       ├── LEFT JOIN asset_agg aa                    ON (department_id, company_id)
       ├── LEFT JOIN direct_exp de                   ON (department_id, company_id, fiscal_year)
       ├── LEFT JOIN indirect_exp ie                 ON (company_id, fiscal_year)
       └── LEFT JOIN dept_count dc                   ON (company_id, fiscal_year)
```

---

## 6. TRIGGERS ASOCIADOS

**Triggers que alimentan este motor (indirectamente via MC-03):**

No hay triggers directos. Los datos fluyen por INSERT/UPDATE en las 4 tablas GCT:

| Tabla | Acción que afecta MC-02 |
|-------|------------------------|
| `costing.gct_config` | Cambiar working_days, hours_per_day, efficiency_factor, direct_staff_count, profit_target_eur |
| `costing.gct_staff_costs` | Añadir/modificar empleados y sus salarios |
| `costing.gct_assets` | Añadir/modificar activos y precios de compra |
| `costing.gct_expenses` | Añadir/modificar gastos directos o indirectos |

**Triggers que consumen este motor:**

Ninguno directo. Consumido por:
- MC-01 (`v_gct_group_hourly_rate`) -- agregación a nivel grupo
- Backend: endpoint `/costing/gct/company-rate`

---

## 7. DEPENDENCIAS

```
MC-01 (grupo) ← depende de MC-02
MC-02 (empresa)
  └── MC-03 (departamento)
       ├── costing.gct_config
       ├── costing.gct_staff_costs
       ├── costing.gct_assets
       ├── costing.gct_expenses
       ├── box00_adn.departments
       └── box00_adn.companies
```

**Dependencia directa:** MC-03
**Es consumido por:** MC-01

---

## 8. EJEMPLO NUMERICO

### Escenario: Empresa Paver (company_id=10), año fiscal 2026, 2 departamentos

| Departamento | direct_staff_cost | indirect_staff_cost | depreciation | direct_expenses | prorated_indirect | profit_target | billable_hours | total_cost |
|-------------|-------------------|--------------------:|-------------:|----------------:|------------------:|--------------:|---------------:|-----------:|
| Mecanizado (MEC) | 420.000 | 85.000 | 48.000 | 32.000 | 15.000 | 25.000 | 15.390 | 625.000 |
| Montaje (MNT) | 390.000 | 78.000 | 42.000 | 28.000 | 15.000 | 22.000 | 15.390 | 575.000 |

**Cálculo:**

```
department_count               = 2

total_direct_staff_cost_eur    = 420.000 + 390.000 = 810.000,00
total_indirect_staff_cost_eur  = 85.000 + 78.000   = 163.000,00
total_depreciation_eur         = 48.000 + 42.000   = 90.000,00
total_direct_expenses_eur      = 32.000 + 28.000   = 60.000,00
total_indirect_expenses_eur    = 15.000 + 15.000   = 30.000,00
total_profit_target_eur        = 25.000 + 22.000   = 47.000,00
total_billable_hours           = 15.390 + 15.390   = 30.780,00
total_cost_eur                 = 625.000 + 575.000 = 1.200.000,00

hourly_rate_eur = 1.200.000,00 / 30.780,00 = 38,9864 EUR/hora
```

**Verificación:** Si MEC tiene tasa 40,61 y MNT tiene tasa 37,36, la media ponderada (ambos con mismas horas) es (40,61+37,36)/2 = 38,985 ~ 38,9864. Cuadra.

---

## 9. INDICES CRITICOS

Este motor no accede a tablas base directamente. Su rendimiento depende de MC-03 y sus índices subyacentes:

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `ix_gctcfg_company_year` | `costing.gct_config` | `(company_id, fiscal_year) WHERE is_active=1` | Filtrado |
| `ix_gctstaff_dept_year` | `costing.gct_staff_costs` | `(department_id, fiscal_year) WHERE is_active=1` | Filtrado |
| `ix_gctstaff_company_year` | `costing.gct_staff_costs` | `(company_id, fiscal_year) WHERE is_active=1` | Filtrado |
| `ix_gctasset_dept` | `costing.gct_assets` | `(department_id) WHERE is_active=1` | Filtrado |
| `ix_gctasset_company` | `costing.gct_assets` | `(company_id) WHERE is_active=1` | Filtrado |
| `ix_gctexp_company_year` | `costing.gct_expenses` | `(company_id, fiscal_year) WHERE is_active=1` | Filtrado |
| `ix_gctexp_dept_year` | `costing.gct_expenses` | `(department_id, fiscal_year) WHERE is_active=1` | Filtrado |

El índice más importante para MC-02 es `ix_gctcfg_company_year` ya que la agrupación es por company_id + fiscal_year.

---

## 10. EXPERTO RESPONSABLE

| Campo | Valor |
|-------|-------|
| **Experto principal** | #21 Director Financiero |
| **Misión** | "Saber donde esta cada euro" |
| **Validación** | Confirma que la tasa empresa refleja la suma ponderada real de todos los departamentos |
| **Experto secundario** | #16 Business Analyst |
| **Misión secundaria** | "Solo datos que ayuden a decidir" |
| **Experto terciario** | #06 Responsable Producción |
| **Misión terciaria** | "Coste real por golpe" -- consume la tasa empresa para calcular costes de producción |
