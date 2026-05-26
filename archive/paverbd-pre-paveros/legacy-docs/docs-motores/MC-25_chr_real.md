# MC-25: Coste Hora Real (CHR Real)

**Motor de Calculo:** MC-25
**Tribunal:** 4 — RRHH y Factor Humano
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Coste Hora Real por Empleado |
| **Vista SQL** | `rrhh.v_chr_real` |
| **Schema** | `rrhh` |
| **Proposito** | Calcular el Coste Hora Real (CHR) de cada empleado considerando absentismo real, no solo horas de convenio. El CHR real sube cuando hay ausencias porque el coste fijo se reparte entre menos horas efectivas. Incluye calculo de porcentaje de absentismo. |

---

## 2. TABLAS FUENTE

### 2.1 rrhh.gct_personal

| Columna | Tipo | Nullable | Uso en MC-25 |
|---|---|---|---|
| staff_id | uniqueidentifier | SI | FK, JOIN principal |
| es_directo | bit | SI | Salida: tipo personal |
| sueldo_bruto_anual | decimal(9,?) | SI | **Numerador CHR** |
| coste_formacion_anual | decimal(9,?) | NO | **Sumado al coste** |
| is_active | bit | NO | Filtro |

### 2.2 rrhh.work_calendars (Calendarios laborales)

| Columna | Tipo | Nullable | Uso en MC-25 |
|---|---|---|---|
| company_id | tinyint | ? | JOIN con staff.company_id |
| calendar_year | int | ? | Ano del calendario, salida |
| total_hours | int/decimal | ? | **Horas convenio anuales** |
| is_active | bit | NO | Filtro |

### 2.3 rrhh.employee_absences (Ausencias)

| Columna | Tipo | Nullable | Uso en MC-25 |
|---|---|---|---|
| staff_id | uniqueidentifier | NO | JOIN con personal |
| absence_date | date | NO | Para agrupar por ano |
| hours_absent | decimal(5,?) | NO | **SUM horas ausencia** |
| is_active | bit | NO | Filtro |

### 2.4 box00_adn.staff

| Columna | Tipo | Nullable | Uso en MC-25 |
|---|---|---|---|
| id | uniqueidentifier | NO | JOIN |
| employee_code | varchar(20) | NO | Salida |
| first_name, last_name | nvarchar(200) | NO | Salida: nombre |
| company_id | tinyint | NO | JOIN con work_calendars |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    gp.staff_id, s.employee_code,
    s.first_name + ' ' + s.last_name AS nombre,
    gp.es_directo,
    gp.sueldo_bruto_anual,
    ISNULL(gp.coste_formacion_anual, 0) AS coste_formacion,
    wc.calendar_year,
    wc.total_hours AS horas_convenio,

    -- Horas ausencia (subquery agrupada)
    ISNULL(abs_sum.horas_ausencia, 0) AS horas_ausencia,
    ISNULL(abs_sum.dias_ausencia, 0) AS dias_ausencia,

    -- Horas reales = convenio - ausencia
    wc.total_hours - ISNULL(abs_sum.horas_ausencia, 0) AS horas_reales,

    -- CHR convenio (sin descontar ausencias)
    CAST(gp.sueldo_bruto_anual / NULLIF(wc.total_hours, 0)
         AS DECIMAL(8,2)) AS chr_convenio_eur_h,

    -- CHR REAL (descontando ausencias, incluyendo formacion)
    CASE
        WHEN (wc.total_hours - ISNULL(abs_sum.horas_ausencia, 0)) > 0
        THEN CAST(
            (gp.sueldo_bruto_anual + ISNULL(gp.coste_formacion_anual, 0))
            / (wc.total_hours - ISNULL(abs_sum.horas_ausencia, 0))
            AS DECIMAL(8,2))
        ELSE 0
    END AS chr_real_eur_h,

    -- Porcentaje absentismo
    CAST(ISNULL(abs_sum.horas_ausencia, 0) * 100.0 / NULLIF(wc.total_hours, 0)
         AS DECIMAL(5,2)) AS absentismo_pct

FROM rrhh.gct_personal gp
JOIN box00_adn.staff s ON s.id = gp.staff_id
JOIN rrhh.work_calendars wc
    ON wc.company_id = s.company_id AND wc.is_active = 1
LEFT JOIN (
    SELECT staff_id, YEAR(absence_date) AS yr,
           SUM(hours_absent) AS horas_ausencia,
           COUNT(*) AS dias_ausencia
    FROM rrhh.employee_absences WHERE is_active = 1
    GROUP BY staff_id, YEAR(absence_date)
) abs_sum
    ON abs_sum.staff_id = gp.staff_id AND abs_sum.yr = wc.calendar_year
WHERE gp.is_active = 1;
```

### Formulas clave:

```
CHR_convenio = Sueldo_bruto / Horas_convenio

CHR_real = (Sueldo_bruto + Coste_formacion) / (Horas_convenio - Horas_ausencia)

Absentismo_pct = (Horas_ausencia / Horas_convenio) x 100
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| staff_id | uniqueidentifier | - | - | FK empleado |
| employee_code | varchar(20) | - | - | Codigo |
| nombre | nvarchar | - | - | Nombre completo |
| es_directo | bit | bool | 0/1 | Directo/indirecto |
| sueldo_bruto_anual | decimal | EUR | 15000-150000 | Bruto anual |
| coste_formacion | decimal | EUR | 0-10000 | Formacion anual |
| calendar_year | int | ano | 2024-2030 | Ano calendario |
| horas_convenio | decimal | horas | 1600-1900 | Horas segun convenio |
| horas_ausencia | decimal | horas | 0-500 | Horas de ausencia |
| dias_ausencia | int | dias | 0-N | Dias de ausencia |
| **horas_reales** | decimal | horas | 1100-1900 | Horas efectivas |
| **chr_convenio_eur_h** | decimal(8,2) | EUR/h | 8-100 | CHR teorico |
| **chr_real_eur_h** | decimal(8,2) | EUR/h | 10-150 | **CHR real** |
| **absentismo_pct** | decimal(5,2) | % | 0-100 | Tasa absentismo |

---

## 5. JOINS Y RELACIONES

```
rrhh.gct_personal gp
    |
    |-- JOIN box00_adn.staff s ON s.id = gp.staff_id
    |-- JOIN rrhh.work_calendars wc ON wc.company_id = s.company_id AND wc.is_active = 1
    |-- LEFT JOIN (subquery rrhh.employee_absences agrupada por staff_id, ano)
            ON abs_sum.staff_id = gp.staff_id AND abs_sum.yr = wc.calendar_year
```

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Efecto |
|---|---|---|
| `TR_chr_snapshots_immutable` | rrhh.chr_snapshots | Protege snapshots historicos del CHR (inmutabilidad) |

---

## 7. DEPENDENCIAS

```
MC-25 (CHR Real)
  |
  |-- depende de --> MC-24 (CET) — datos salariales
  |-- depende de --> rrhh.work_calendars (horas convenio)
  |-- depende de --> rrhh.employee_absences (ausencias reales)
  |
  |-- alimenta a --> maintenance.phase_time_logs.chr_snapshot_eur_hour (snapshot en checkout)
  |-- alimenta a --> Escandallo de costes por OF
  |-- alimenta a --> MC-38 (Controller Summary) — coste laboral real
```

---

## 8. EJEMPLO NUMERICO

**Datos:**
- Sueldo bruto: 30,000 EUR, Formacion: 600 EUR
- Horas convenio: 1,760 h
- Ausencias: 120 horas (15 dias x 8h)

| Metrica | Calculo | Resultado |
|---|---|---|
| CHR convenio | 30,000 / 1,760 | **17.05 EUR/h** |
| CHR real | (30,000 + 600) / (1,760 - 120) | 30,600 / 1,640 = **18.66 EUR/h** |
| Absentismo | 120 / 1,760 x 100 | **6.82%** |

**Interpretacion:** El absentismo del 6.82% incrementa el CHR real un 9.4% respecto al teorico. Cada hora de ausencia tiene un impacto directo en el coste real de produccion.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso en MC-25 |
|---|---|---|---|
| `IX_gct_personal_staff_id` | gct_personal | NONCLUSTERED | JOIN con staff |
| `uq_work_cal_company_year` | work_calendars | UNIQUE | JOIN empresa + ano |
| `PK__employee__3213E83FE25DE44F` | employee_absences | CLUSTERED | Agregacion ausencias |
| `pk_staff` | staff | CLUSTERED | JOIN |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Analista Financiero (ROI y Viabilidad)** | **#21** | Propietario: coste real |
| Experto en RRHH | #31 | Datos ausencias y calendarios |
| Experto Organizador Industrial | #30 | Horas convenio y eficiencia |

**Justificacion:** El CHR real es la metrica financiera mas critica para el escandallo de costes. El Experto #21 necesita que cada hora de trabajo tenga un coste real asignado, no teorico.
