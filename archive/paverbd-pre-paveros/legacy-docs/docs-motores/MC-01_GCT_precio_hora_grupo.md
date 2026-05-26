# MC-01: GCT Precio Hora Grupo

**Tribunal:** 1 - Costes y Rentabilidad
**Fecha:** 2026-03-25
**Migración origen:** V022 (022_motor_gct_precio_hora.sql)

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | GCT Precio Hora Grupo |
| **Vista/SP** | `costing.v_gct_group_hourly_rate` |
| **Schema** | `costing` |
| **Tipo objeto** | VIEW |
| **Propósito** | Calcular el precio hora medio ponderado del Grupo Paver completo (todas las empresas), agregando los costes de todos los departamentos de todas las empresas del grupo para obtener una tasa hora consolidada. Es la cúspide de la pirámide GCT. |

---

## 2. TABLAS FUENTE

Este motor **no accede directamente a tablas base**. Consume exclusivamente la vista de nivel empresa:

### 2.1 costing.v_gct_company_hourly_rate (vista intermedia, MC-02)

| Columna consumida | Tipo | Uso en MC-01 |
|-------------------|------|--------------|
| `fiscal_year` | INT | Clave de agrupación por ejercicio fiscal |
| `company_id` | TINYINT | COUNT(DISTINCT) para contar empresas del grupo |
| `department_count` | INT | SUM para total de departamentos en el grupo |
| `total_direct_staff_cost_eur` | DECIMAL | SUM para coste personal directo del grupo |
| `total_indirect_staff_cost_eur` | DECIMAL | SUM para coste personal indirecto del grupo |
| `total_depreciation_eur` | DECIMAL | SUM para amortización total del grupo |
| `total_direct_expenses_eur` | DECIMAL | SUM para gastos directos del grupo |
| `total_indirect_expenses_eur` | DECIMAL | SUM para gastos indirectos prorrateados del grupo |
| `total_profit_target_eur` | DECIMAL | SUM para objetivo de beneficio del grupo |
| `total_billable_hours` | DECIMAL | SUM para horas facturables totales del grupo |
| `total_cost_eur` | DECIMAL | SUM para coste total del grupo |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: Agregación por grupo (todas las empresas del mismo fiscal_year)

```
GROUP BY chr.fiscal_year
```

### Paso 2: Campos agregados

```
company_count          = COUNT(DISTINCT chr.company_id)
total_department_count = SUM(chr.department_count)

group_direct_staff_cost_eur    = SUM(chr.total_direct_staff_cost_eur)
group_indirect_staff_cost_eur  = SUM(chr.total_indirect_staff_cost_eur)
group_depreciation_eur         = SUM(chr.total_depreciation_eur)
group_direct_expenses_eur      = SUM(chr.total_direct_expenses_eur)
group_indirect_expenses_eur    = SUM(chr.total_indirect_expenses_eur)
group_profit_target_eur        = SUM(chr.total_profit_target_eur)
group_billable_hours           = SUM(chr.total_billable_hours)
group_total_cost_eur           = SUM(chr.total_cost_eur)
```

### Paso 3: Fórmula central -- Precio hora grupo (media ponderada)

```
                         SUM(total_cost_eur)
hourly_rate_eur = ──────────────────────────────────
                   NULLIF(SUM(total_billable_hours), 0)
```

Notación matemática:

```
              Σ (Coste_Total_Empresa_i)
R_grupo = ─────────────────────────────────
              Σ (Horas_Facturables_Empresa_i)
```

**Protección division-by-zero:** `NULLIF(..., 0)` devuelve NULL si la suma de horas es 0.

**CAST final:** `DECIMAL(10,4)` -- 4 decimales para precisión de centésimas de euro.

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango esperado | Descripción |
|-------|----------|--------|----------------|-------------|
| `fiscal_year` | INT | Año | 2020-2050 | Ejercicio fiscal |
| `company_count` | INT | Unidades | 1-10 | Número de empresas del grupo con datos |
| `total_department_count` | INT | Unidades | 1-50 | Suma de departamentos de todas las empresas |
| `group_direct_staff_cost_eur` | DECIMAL | EUR | 100.000-5.000.000 | Coste total personal directo del grupo |
| `group_indirect_staff_cost_eur` | DECIMAL | EUR | 50.000-2.000.000 | Coste total personal indirecto del grupo |
| `group_depreciation_eur` | DECIMAL | EUR | 10.000-500.000 | Amortización total de activos del grupo |
| `group_direct_expenses_eur` | DECIMAL | EUR | 20.000-1.000.000 | Gastos directos totales del grupo |
| `group_indirect_expenses_eur` | DECIMAL | EUR | 10.000-500.000 | Gastos indirectos prorrateados totales |
| `group_profit_target_eur` | DECIMAL | EUR | 0-500.000 | Objetivo de beneficio total del grupo |
| `group_billable_hours` | DECIMAL | Horas | 5.000-100.000 | Horas facturables totales del grupo |
| `group_total_cost_eur` | DECIMAL(14,2) | EUR | 200.000-8.000.000 | Suma de todos los costes |
| `hourly_rate_eur` | DECIMAL(10,4) | EUR/hora | 25,00-80,00 | **Precio hora medio ponderado del grupo** |

---

## 5. JOINS Y RELACIONES

```
costing.v_gct_group_hourly_rate
    └── FROM costing.v_gct_company_hourly_rate chr   (sin filtro WHERE)
        └── GROUP BY chr.fiscal_year
```

**No hay JOINs explícitos.** Esta vista es una agregación pura sobre MC-02.

La relación implícita es:
- MC-01 agrega MC-02 por `fiscal_year`
- MC-02 agrega MC-03 por `company_id, company_name, fiscal_year`
- MC-03 une las 4 tablas GCT + 2 tablas ADN

---

## 6. TRIGGERS ASOCIADOS

**Triggers que alimentan este motor (indirectamente via MC-02 → MC-03):**

No hay triggers directos sobre esta vista. Los datos se alimentan por INSERT/UPDATE en:

- `costing.gct_config` -- Configuración de horas y eficiencia
- `costing.gct_staff_costs` -- Costes de personal
- `costing.gct_assets` -- Activos con amortización
- `costing.gct_expenses` -- Gastos directos e indirectos

**Triggers que consumen este motor:**

Ninguno. Esta vista es de solo lectura y se consulta desde el backend (endpoint `/costing/gct/group-rate`) y desde dashboards Cúpula.

---

## 7. DEPENDENCIAS

```
MC-01 (v_gct_group_hourly_rate)
  └── MC-02 (v_gct_company_hourly_rate)
       └── MC-03 (v_gct_department_hourly_rate)
            ├── costing.gct_config
            ├── costing.gct_staff_costs
            ├── costing.gct_assets
            ├── costing.gct_expenses
            ├── box00_adn.departments
            └── box00_adn.companies
```

**Dependencia directa:** MC-02
**Dependencia transitiva:** MC-03

---

## 8. EJEMPLO NUMERICO

### Escenario: Grupo Paver, año fiscal 2026, 3 empresas

| Empresa | total_cost_eur | total_billable_hours |
|---------|---------------|---------------------|
| Paver (10) | 1.245.000,00 | 30.780,00 |
| Relem (20) | 425.000,00 | 11.560,00 |
| Fontime (30) | 310.000,00 | 7.710,00 |

**Cálculo:**

```
company_count          = 3
total_department_count = 4 + 2 + 2 = 8

group_total_cost_eur   = 1.245.000 + 425.000 + 310.000 = 1.980.000,00 EUR
group_billable_hours   = 30.780 + 11.560 + 7.710       = 50.050,00 horas

hourly_rate_eur        = 1.980.000,00 / 50.050,00       = 39,5604 EUR/hora
```

**Nota:** Es una media ponderada por horas, no una media aritmética de las tasas de empresa. Una empresa con más horas tiene más peso en la tasa grupo.

---

## 9. INDICES CRITICOS

Este motor no accede a tablas base, pero su rendimiento depende de los índices de MC-02 y MC-03:

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `ix_gctcfg_company_year` | `costing.gct_config` | `(company_id, fiscal_year) WHERE is_active=1` | Filtrado |
| `ix_gctstaff_dept_year` | `costing.gct_staff_costs` | `(department_id, fiscal_year) WHERE is_active=1` | Filtrado |
| `ix_gctstaff_company_year` | `costing.gct_staff_costs` | `(company_id, fiscal_year) WHERE is_active=1` | Filtrado |
| `ix_gctasset_dept` | `costing.gct_assets` | `(department_id) WHERE is_active=1` | Filtrado |
| `ix_gctasset_company` | `costing.gct_assets` | `(company_id) WHERE is_active=1` | Filtrado |
| `ix_gctexp_company_year` | `costing.gct_expenses` | `(company_id, fiscal_year) WHERE is_active=1` | Filtrado |
| `ix_gctexp_dept_year` | `costing.gct_expenses` | `(department_id, fiscal_year) WHERE is_active=1` | Filtrado |

---

## 10. EXPERTO RESPONSABLE

| Campo | Valor |
|-------|-------|
| **Experto principal** | #21 Director Financiero |
| **Misión** | "Saber donde esta cada euro" |
| **Validación** | Confirma que la tasa grupo refleja la realidad consolidada multi-empresa |
| **Experto secundario** | #16 Business Analyst |
| **Misión secundaria** | "Solo datos que ayuden a decidir" |
