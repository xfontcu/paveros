# MC-04 — Cálculo Tarifa Horaria Taller

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Motor** | MC-04 |
| **Nombre** | Cálculo Tarifa Horaria Taller |
| **Vista SQL** | `costing.v_hourly_rate_calculation` |
| **Schema** | `costing` |
| **Propósito** | Calcular el precio/hora real del taller basado en salarios, gastos y horas efectivas |
| **Consumidores** | Presupuestos, cotizaciones, ISOs internas, estimación de coste de mecanizado |

---

## 2. TABLAS FUENTE

### 2.1 `costing.hourly_rate_config`
| Columna | Tipo | Descripción |
|---------|------|-------------|
| `company_id` | TINYINT | ID de empresa |
| `fiscal_year` | INT | Año fiscal (2026, 2027...) |
| `working_days` | INT | Días laborables/año (típico: 220-230) |
| `hours_per_day` | DECIMAL | Horas efectivas por jornada (típico: 7.5-8.0) |
| `efficiency_factor` | DECIMAL | Factor de eficiencia real (típico: 0.80-0.92) |
| `total_direct_staff` | INT | Nº operarios directos (producen horas facturables) |
| `total_indirect_staff` | INT | Nº personal indirecto (no facturable) |
| `target_profit_eur` | DECIMAL | Beneficio objetivo anual en EUR |
| `is_active` | BIT | Solo config activas |

### 2.2 `costing.salary_components`
| Columna | Tipo | Descripción |
|---------|------|-------------|
| `fiscal_year` | INT | Año fiscal |
| `base_salary_eur` | DECIMAL | Salario bruto anual |
| `social_security_eur` | DECIMAL | Coste Seguridad Social empresa |
| `is_direct_labor` | BIT | 1=operario directo, 0=indirecto |
| `is_active` | BIT | Filtro activos |

### 2.3 `costing.annual_expenses`
| Columna | Tipo | Descripción |
|---------|------|-------------|
| `fiscal_year` | INT | Año fiscal |
| `amount_eur` | DECIMAL | Importe gasto anual |
| `is_active` | BIT | Filtro activos |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: Horas Efectivas Anuales
```
total_effective_hours = working_days × hours_per_day × efficiency_factor × total_direct_staff
```

**Ejemplo**: 225 días × 7.5 h × 0.85 × 12 operarios = **17,212.50 horas/año**

### Paso 2: Coste Salarial Directo
```
total_direct_salary_eur = Σ(base_salary_eur) WHERE is_direct_labor = 1
total_direct_ss_eur     = Σ(social_security_eur) WHERE is_direct_labor = 1
```

### Paso 3: Coste Salarial Indirecto
```
total_indirect_salary_eur = Σ(base_salary_eur) WHERE is_direct_labor = 0
total_indirect_ss_eur     = Σ(social_security_eur) WHERE is_direct_labor = 0
```

### Paso 4: Gastos Generales
```
total_expenses_eur = Σ(amount_eur) FROM annual_expenses WHERE is_active = 1
```

### Paso 5: Coste Total Estructura
```
total_cost_eur = total_direct_salary + total_direct_ss
               + total_indirect_salary + total_indirect_ss
               + total_expenses
               + target_profit
```

### Paso 6: PRECIO HORA TALLER (fórmula final)
```
                    total_cost_eur
calculated_hourly_rate_eur = ─────────────────────
                    total_effective_hours
```

**SQL exacto:**
```sql
CAST((
    ISNULL(sal_d.total_direct_salary_eur, 0) + ISNULL(sal_d.total_direct_ss_eur, 0)
    + ISNULL(sal_i.total_indirect_salary_eur, 0) + ISNULL(sal_i.total_indirect_ss_eur, 0)
    + ISNULL(exp.total_expenses_eur, 0)
    + hrc.target_profit_eur
) / (hrc.working_days * hrc.hours_per_day * hrc.efficiency_factor * hrc.total_direct_staff)
AS DECIMAL(10,4))
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango esperado |
|-------|----------|--------|----------------|
| `total_effective_hours` | DECIMAL(12,2) | horas/año | 10.000 - 50.000 |
| `total_direct_salary_eur` | DECIMAL | EUR/año | 200.000 - 800.000 |
| `total_direct_ss_eur` | DECIMAL | EUR/año | 60.000 - 250.000 |
| `total_indirect_salary_eur` | DECIMAL | EUR/año | 100.000 - 400.000 |
| `total_indirect_ss_eur` | DECIMAL | EUR/año | 30.000 - 120.000 |
| `total_expenses_eur` | DECIMAL | EUR/año | 50.000 - 500.000 |
| `total_cost_eur` | DECIMAL | EUR/año | 500.000 - 3.000.000 |
| **`calculated_hourly_rate_eur`** | **DECIMAL(10,4)** | **EUR/hora** | **25 - 80** |

---

## 5. JOINS Y RELACIONES

```
hourly_rate_config ←LEFT JOIN→ salary_components (via fiscal_year, is_direct_labor)
                   ←LEFT JOIN→ annual_expenses (via fiscal_year)
```

- **No hay FK explícitas** — la relación es por `fiscal_year`
- LEFT JOIN asegura que si faltan datos, se usan 0 (ISNULL)

---

## 6. TRIGGERS ASOCIADOS

Ningún trigger directo. La vista se recalcula en cada consulta.

---

## 7. DEPENDENCIAS

| Motor | Dirección | Relación |
|-------|-----------|----------|
| **MC-03** → MC-04 | MC-03 es la versión departamental (GCT), MC-04 es la versión simplificada (empresa) |
| MC-04 → **MC-05** | MC-05 usa la tarifa horaria para estimar costes de mecanizado |
| MC-04 → **MC-06** | MC-06 (coste troquel) usa chr_rate de ISOs que se basa en esta tarifa |
| MC-04 → **MC-14** | MC-14 calcula estimated_cost usando chr_snapshot_eur_hour |

---

## 8. EJEMPLO NUMÉRICO

```
Empresa: Paver (company_id=20), Año fiscal 2026

Configuración:
  working_days      = 225
  hours_per_day     = 7.5
  efficiency_factor = 0.85
  total_direct_staff = 12
  target_profit_eur = 150,000

Salarios directos:   12 operarios × 32,000 avg = 384,000 EUR
SS directa (33%):    384,000 × 0.33            = 126,720 EUR
Salarios indirectos: 5 personas × 38,000 avg   = 190,000 EUR
SS indirecta (33%):  190,000 × 0.33            = 62,700 EUR
Gastos generales:    alquiler+suministros+etc   = 280,000 EUR

total_effective_hours = 225 × 7.5 × 0.85 × 12 = 17,212.50 horas

total_cost = 384,000 + 126,720 + 190,000 + 62,700 + 280,000 + 150,000
           = 1,193,420 EUR

calculated_hourly_rate = 1,193,420 / 17,212.50 = 69.33 EUR/hora
```

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Propósito |
|--------|-------|----------|-----------|
| PK | `hourly_rate_config` | `id` | Acceso directo |
| `ix_hrc_company_year` | `hourly_rate_config` | `company_id, fiscal_year` | Filtro config activa |
| `ix_sc_fiscal_direct` | `salary_components` | `fiscal_year, is_direct_labor` | Agregación por tipo |
| `ix_ae_fiscal` | `annual_expenses` | `fiscal_year` | Suma gastos anuales |

---

## 10. EXPERTO RESPONSABLE

| Experto | Rol | Validación |
|---------|-----|------------|
| **#16 — Business Analyst** | Analista rentabilidad | Verifica que la tarifa cubre todos los costes |
| **#17 — Sostenibilidad** | Energía | Valida que gastos energéticos están incluidos |
| **#36 — Psicología Positiva** | Factor humano | Asegura que efficiency_factor es realista |
