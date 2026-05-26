# MC-24: Coste Efectivo Total por Empleado (CET)

**Motor de Calculo:** MC-24
**Tribunal:** 4 — RRHH y Factor Humano
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Coste Efectivo Total por Empleado |
| **Vista SQL** | `rrhh.v_cet_por_empleado` |
| **Schema** | `rrhh` |
| **Proposito** | Calcular el coste efectivo total anual de cada empleado, incluyendo salario bruto, seguridad social empresa (30.46%), prorrateo de seguros, amortizacion EPIs y formacion. Derivar el CHR individual (Coste Hora Real) dividiendo CET entre horas facturables. |

---

## 2. TABLAS FUENTE

### 2.1 rrhh.gct_personal (Datos economicos de personal)

| Columna | Tipo | Nullable | Uso en MC-24 |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, salida como gct_personal_id |
| staff_id | uniqueidentifier | SI | FK a staff |
| nombre | nvarchar(300) | NO | No usado (se toma de staff) |
| es_directo | bit | SI | Salida: si es personal directo |
| es_indirecto | bit | SI | Salida: si es personal indirecto |
| sueldo_bruto_anual | decimal(9,?) | SI | **Componente principal CET** |
| coste_formacion_anual | decimal(9,?) | NO | **Componente formacion** |
| is_active | bit | NO | Filtro: solo activos |

### 2.2 rrhh.gct_gastos_indirectos (Gastos indirectos compartidos)

| Columna | Tipo | Nullable | Uso en MC-24 |
|---|---|---|---|
| id | int | NO | PK |
| concepto | nvarchar(400) | NO | Filtro: `LIKE '%segur%'` |
| importe_anual | decimal(9,?) | SI | **SUM para prorrateo seguros** |
| is_active | bit | NO | Filtro: solo activos |

### 2.3 rrhh.gct_parametros (Parametros de calculo)

| Columna | Tipo | Nullable | Uso en MC-24 |
|---|---|---|---|
| id | int | NO | PK |
| dias_trabajados | decimal(5,?) | SI | **Para horas facturables** |
| horas_diarias | decimal(5,?) | SI | **Para horas facturables** |
| porcentaje_eficiencia | decimal(5,?) | SI | **Factor de eficiencia** |

### 2.4 box00_adn.staff

| Columna | Tipo | Nullable | Uso en MC-24 |
|---|---|---|---|
| id | uniqueidentifier | NO | JOIN con gct_personal.staff_id |
| employee_code | varchar(20) | NO | Salida |
| first_name, last_name | nvarchar(200) | NO | Salida: nombre completo |
| company_id | tinyint | NO | Salida |

---

## 3. FORMULA MOLECULAR — Paso a paso

### CTE 1: `seguros` — Total anual de seguros

```sql
WITH seguros AS (
    SELECT CAST(ISNULL(SUM(importe_anual), 0) AS DECIMAL(18,6)) AS total_anual
    FROM rrhh.gct_gastos_indirectos
    WHERE concepto LIKE '%segur%' AND is_active = 1
)
```

### CTE 2: `headcount` — Total empleados activos

```sql
headcount AS (
    SELECT COUNT(*) AS total FROM rrhh.gct_personal WHERE is_active = 1
)
```

### SELECT principal:

```sql
SELECT
    gp.id AS gct_personal_id,
    gp.staff_id, s.employee_code,
    s.first_name + N' ' + s.last_name AS nombre_completo,
    s.company_id,

    -- Componente 1: Salario bruto anual
    CAST(gp.sueldo_bruto_anual AS DECIMAL(18,6)) AS salario_bruto_anual,

    -- Componente 2: Seguridad Social empresa (30.46%)
    CAST(gp.sueldo_bruto_anual * 0.304600 AS DECIMAL(18,6)) AS seguridad_social_empresa,

    -- Componente 3: Prorrateo seguros (total / headcount)
    CAST(
        CASE WHEN h.total > 0
             THEN seg.total_anual / CAST(h.total AS DECIMAL(18,6))
             ELSE 0
        END
    AS DECIMAL(18,6)) AS prorrateo_seguros,

    -- Componente 4: Amortizacion EPIs (reservado, actualmente 0)
    CAST(0 AS DECIMAL(18,6)) AS amortizacion_epis,

    -- Componente 5: Coste formacion
    CAST(gp.coste_formacion_anual AS DECIMAL(18,6)) AS coste_formacion_anual,

    -- CET TOTAL
    CAST(
        gp.sueldo_bruto_anual
      + (gp.sueldo_bruto_anual * 0.304600)
      + CASE WHEN h.total > 0 THEN seg.total_anual / CAST(h.total AS DECIMAL(18,6)) ELSE 0 END
      + 0  -- amortizacion_epis
      + gp.coste_formacion_anual
    AS DECIMAL(18,6)) AS cet_anual,

    -- CHR individual
    CAST(
        CASE WHEN (par.dias_trabajados * par.horas_diarias * par.porcentaje_eficiencia) > 0
        THEN cet_anual / (par.dias_trabajados * par.horas_diarias * par.porcentaje_eficiencia)
        ELSE 0
        END
    AS DECIMAL(18,6)) AS chr_individual,

    gp.es_directo, gp.es_indirecto

FROM rrhh.gct_personal gp
INNER JOIN box00_adn.staff s ON gp.staff_id = s.id
CROSS JOIN seguros seg
CROSS JOIN headcount h
CROSS JOIN (SELECT TOP 1 dias_trabajados, horas_diarias, porcentaje_eficiencia
            FROM rrhh.gct_parametros ORDER BY id) par
WHERE gp.is_active = 1;
```

### Formula CET:

```
CET_anual = Salario_bruto
          + (Salario_bruto x 0.3046)          -- SS empresa
          + (Total_seguros / Headcount)        -- Prorrateo
          + 0                                   -- EPIs (reservado)
          + Coste_formacion
```

### Formula CHR individual:

```
CHR_individual = CET_anual / (dias_trabajados x horas_diarias x porcentaje_eficiencia)
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| gct_personal_id | uniqueidentifier | - | - | PK registro personal |
| staff_id | uniqueidentifier | - | - | FK empleado |
| salario_bruto_anual | decimal(18,6) | EUR | 15000-150000 | Salario bruto |
| seguridad_social_empresa | decimal(18,6) | EUR | 4500-45000 | 30.46% del bruto |
| prorrateo_seguros | decimal(18,6) | EUR | 0-5000 | Seguros / headcount |
| amortizacion_epis | decimal(18,6) | EUR | 0 (reservado) | Futuro: EPIs |
| coste_formacion_anual | decimal(18,6) | EUR | 0-10000 | Formacion |
| **cet_anual** | decimal(18,6) | EUR | 20000-200000 | **Coste total empleado** |
| **chr_individual** | decimal(18,6) | EUR/hora | 10-150 | **Coste hora real** |
| es_directo | bit | bool | 0/1 | Personal directo |
| es_indirecto | bit | bool | 0/1 | Personal indirecto |

---

## 5. JOINS Y RELACIONES

```
rrhh.gct_personal gp (base)
    |
    |-- INNER JOIN box00_adn.staff s ON gp.staff_id = s.id
    |-- CROSS JOIN seguros (CTE: suma seguros)
    |-- CROSS JOIN headcount (CTE: total empleados)
    |-- CROSS JOIN rrhh.gct_parametros (TOP 1: dias, horas, eficiencia)
```

**CROSS JOIN** con CTEs escalares: cada fila de personal se multiplica por los valores globales de seguros, headcount y parametros.

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directos sobre las tablas fuente de este motor.

---

## 7. DEPENDENCIAS

```
MC-24 (CET por Empleado)
  |
  |-- depende de --> rrhh.gct_personal (salarios)
  |-- depende de --> rrhh.gct_gastos_indirectos (seguros)
  |-- depende de --> rrhh.gct_parametros (dias/horas/eficiencia)
  |-- depende de --> box00_adn.staff (maestro personal)
  |
  |-- alimenta a --> MC-25 (CHR Real) — chr_individual como base
  |-- alimenta a --> MC-38 (Controller Summary) — total_labor_cost
  |-- alimenta a --> Escandallo de costes de fabricacion
```

---

## 8. EJEMPLO NUMERICO

### Operario directo, salario medio:

**Datos globales:**
- Total seguros activos: 18,000.00 EUR/ano
- Headcount activo: 30 empleados
- Parametros: 220 dias, 8 h/dia, 0.85 eficiencia

**Datos empleado "Pedro Martinez":**
- Sueldo bruto anual: 28,000.00 EUR
- Coste formacion: 800.00 EUR

| Componente | Calculo | Resultado EUR |
|---|---|---|
| Salario bruto | 28,000.00 | **28,000.00** |
| SS empresa (30.46%) | 28,000 x 0.3046 | **8,528.80** |
| Prorrateo seguros | 18,000 / 30 | **600.00** |
| Amortizacion EPIs | 0 | **0.00** |
| Formacion | 800.00 | **800.00** |
| **CET anual** | | **37,928.80** |

**CHR individual:**
- Horas facturables = 220 x 8 x 0.85 = 1,496 horas
- CHR = 37,928.80 / 1,496 = **25.35 EUR/hora**

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso en MC-24 |
|---|---|---|---|
| `PK__gct_pers__3213E83F75A5B5A4` | gct_personal | CLUSTERED | Scan base |
| `IX_gct_personal_staff_id` | gct_personal | NONCLUSTERED | JOIN con staff |
| `pk_staff` | staff | CLUSTERED | JOIN |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Analista Financiero (ROI y Viabilidad)** | **#21** | Propietario: calculo coste real |
| Experto en RRHH | #31 | Datos salariales y headcount |
| Experto Organizador Industrial | #30 | Parametros dias/horas/eficiencia |

**Justificacion:** El Experto #21 monitoriza que la inversion en RRHH se traduzca en costes reales conocidos. El CET es la base de toda decision financiera sobre personal.
