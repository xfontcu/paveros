# MC-22: Fatiga Operario en Tiempo Real

**Motor de Calculo:** MC-22
**Tribunal:** 4 — RRHH y Factor Humano
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Indice de Fatiga Automatico en Tiempo Real |
| **Vista SQL** | `rrhh.v_operator_fatigue_realtime` |
| **Schema** | `rrhh` |
| **Proposito** | Calcular automaticamente un score de fatiga (0-100) para cada operario activo, basado exclusivamente en datos objetivos extraidos de los registros de tiempo de fases y flags de calidad. No requiere input manual. El sistema detecta riesgo de fatiga cognitiva/fisica a partir de patrones de trabajo de los ultimos 7-14 dias. |

---

## 2. TABLAS FUENTE

### 2.1 maintenance.phase_time_logs (Registros de tiempo por fase)

| Columna | Tipo | Nullable | Uso en MC-22 |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| of_component_phase_id | uniqueidentifier | NO | FK a fase |
| operator_id | uniqueidentifier | NO | **JOIN principal** con staff.id |
| started_at | datetime2(6) | NO | **Ventana 7d/14d**: filtro `>= DATEADD(DAY, -7, SYSDATETIME())` |
| ended_at | datetime2(6) | SI | Marca de ultima actividad |
| duration_minutes | decimal(9,?) | SI | **Sumatorio horas**: `SUM(duration_minutes)/60.0` |
| checkout_reason | nvarchar(60) | NO | **Pausas anomalas**: conteo donde `<> 'normal'` |
| is_active | bit | NO | Filtro: solo registros activos |
| is_training_session | bit | NO | No filtrado (se incluye formacion) |

### 2.2 maintenance.quality_flags (Flags de calidad)

| Columna | Tipo | Nullable | Uso en MC-22 |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| flag_type | varchar(30) | NO | Filtro: `flag_type = 'time_underrun'` |
| created_by | uniqueidentifier | SI | **JOIN** como operator_id |
| created_at | datetime2(7) | NO | **Ventana 7d**: `>= DATEADD(DAY, -7, SYSDATETIME())` |
| is_active | bit | NO | Filtro: solo flags activos |
| severity | varchar(10) | NO | No usado directamente |
| metric_value | decimal(9,?) | SI | No usado directamente |
| metric_threshold | decimal(9,?) | SI | No usado directamente |

### 2.3 box00_adn.staff (Maestro de personal)

| Columna | Tipo | Nullable | Uso en MC-22 |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, **JOIN** con operator_id |
| company_id | tinyint | NO | Salida: empresa del operario |
| employee_code | varchar(20) | NO | Salida: codigo empleado |
| first_name | nvarchar(200) | NO | Salida: nombre completo |
| last_name | nvarchar(200) | NO | Salida: nombre completo |
| is_active | bit | NO | Filtro: solo personal activo |

---

## 3. FORMULA MOLECULAR — Paso a paso

### CTE 1: `work_7d` — Metricas de trabajo ultimos 7 dias

```sql
WITH work_7d AS (
    SELECT
        ptl.operator_id,
        SUM(ptl.duration_minutes) / 60.0           AS hours_7d,
        COUNT(DISTINCT CAST(ptl.started_at AS DATE)) AS days_worked_7d,
        SUM(CASE
            WHEN ptl.checkout_reason IS NOT NULL
             AND ptl.checkout_reason <> 'normal'
            THEN 1 ELSE 0
        END)                                        AS pause_count_7d,
        MAX(ptl.ended_at)                           AS last_activity
    FROM maintenance.phase_time_logs ptl
    WHERE ptl.is_active = 1
      AND ptl.started_at >= DATEADD(DAY, -7, SYSDATETIME())
      AND ptl.duration_minutes IS NOT NULL
    GROUP BY ptl.operator_id
)
```

**Logica:**
- `hours_7d`: Total de horas trabajadas en los ultimos 7 dias naturales (suma minutos / 60).
- `days_worked_7d`: Dias distintos con actividad registrada.
- `pause_count_7d`: Numero de checkout con razon anormal (no 'normal'). Indica interrupciones no planificadas.
- `last_activity`: Timestamp de la ultima actividad registrada.

### CTE 2: `underruns_7d` — Underruns de calidad ultimos 7 dias

```sql
underruns_7d AS (
    SELECT
        qf.created_by AS operator_id,
        COUNT(*)       AS underrun_count_7d
    FROM maintenance.quality_flags qf
    WHERE qf.flag_type = 'time_underrun'
      AND qf.is_active = 1
      AND qf.created_at >= DATEADD(DAY, -7, SYSDATETIME())
    GROUP BY qf.created_by
)
```

**Logica:**
- Cuenta quality flags de tipo `time_underrun` generados por el operario. Un underrun indica que la fase se completo en tiempo sospechosamente bajo, posible indicador de fatiga (saltarse pasos, prisa por acabar).

### CTE 3: `consecutive` — Dias consecutivos trabajados (ventana 14 dias)

```sql
consecutive AS (
    SELECT ptl.operator_id,
        COUNT(DISTINCT CAST(ptl.started_at AS DATE)) AS consecutive_days
    FROM maintenance.phase_time_logs ptl
    WHERE ptl.is_active = 1
      AND ptl.duration_minutes IS NOT NULL
      AND ptl.started_at >= DATEADD(DAY, -14, SYSDATETIME())
      AND CAST(ptl.started_at AS DATE) >= (
          SELECT ISNULL(DATEADD(DAY, 1,
              (SELECT TOP 1 d.dt FROM (
                  SELECT DATEADD(DAY, -n.n, CAST(SYSDATETIME() AS DATE)) AS dt
                  FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),(13)) n(n)
              ) d WHERE d.dt NOT IN (
                  SELECT DISTINCT CAST(p2.started_at AS DATE)
                  FROM maintenance.phase_time_logs p2
                  WHERE p2.operator_id = ptl.operator_id
                    AND p2.is_active = 1
                    AND p2.duration_minutes IS NOT NULL
              ) AND d.dt < CAST(SYSDATETIME() AS DATE)
              ORDER BY d.dt DESC)
          ), DATEADD(DAY, -14, CAST(SYSDATETIME() AS DATE)))
      )
    GROUP BY ptl.operator_id
)
```

**Logica detallada:**
1. Genera una tabla de 14 fechas hacia atras desde hoy: (hoy, hoy-1, ..., hoy-13).
2. Para cada operario, busca el **primer gap** (dia sin actividad) mas reciente contando hacia atras.
3. Si encuentra gap el dia X, la racha consecutiva empieza en X+1.
4. Si no hay gap en 14 dias, la racha completa abarca los 14 dias.
5. Cuenta dias distintos trabajados desde el inicio de la racha.

**Este es el algoritmo mas complejo del motor**: detecta rachas consecutivas sin dias de descanso usando generacion de calendario inline y deteccion de huecos (gap detection).

### SELECT final: Calculo auto_ifc_score

```sql
SELECT
    s.id AS staff_id,
    s.employee_code,
    s.first_name + N' ' + s.last_name AS staff_name,
    s.company_id,
    ISNULL(w.hours_7d, 0)           AS hours_7d,
    ISNULL(w.days_worked_7d, 0)     AS days_worked_7d,
    ISNULL(c.consecutive_days, 0)   AS consecutive_days,
    ISNULL(w.pause_count_7d, 0)     AS pause_count_7d,
    ISNULL(u.underrun_count_7d, 0)  AS underrun_count_7d,
    w.last_activity,

    -- FORMULA IFC AUTO (5 componentes aditivos)
    CAST(
        LEAST(
          CASE WHEN ISNULL(w.hours_7d, 0) > 40
               THEN (ISNULL(w.hours_7d, 0) - 40) * 2.0
               ELSE 0 END,
          30)                                          -- C1: Horas excesivas (max 30)
      + LEAST(
          CASE WHEN ISNULL(c.consecutive_days, 0) > 5
               THEN (ISNULL(c.consecutive_days, 0) - 5) * 5.0
               ELSE 0 END,
          25)                                          -- C2: Dias consecutivos (max 25)
      + LEAST(ISNULL(w.pause_count_7d, 0) * 4.0, 20)  -- C3: Pausas anomalas (max 20)
      + LEAST(ISNULL(u.underrun_count_7d, 0) * 5.0, 15) -- C4: Underruns (max 15)
      + LEAST(
          CASE WHEN ISNULL(w.days_worked_7d, 0) > 0
                AND (ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) > 8
               THEN ((ISNULL(w.hours_7d, 0) / ISNULL(w.days_worked_7d, 1)) - 8) * 3.0
               ELSE 0 END,
          10)                                          -- C5: Jornada excesiva (max 10)
    AS DECIMAL(5,2)) AS auto_ifc_score,

    -- NIVEL DE RIESGO
    CASE
        WHEN auto_ifc_score >= 70 THEN 'critical'
        WHEN auto_ifc_score >= 50 THEN 'high'
        WHEN auto_ifc_score >= 30 THEN 'elevated'
        ELSE 'normal'
    END AS auto_risk_level

FROM box00_adn.staff s
LEFT JOIN work_7d w ON w.operator_id = s.id
LEFT JOIN underruns_7d u ON u.operator_id = s.id
LEFT JOIN consecutive c ON c.operator_id = s.id
WHERE s.is_active = 1;
```

### Descomposicion de la formula IFC Auto (5 componentes):

| # | Componente | Umbral inicio | Factor | Techo | Logica |
|---|---|---|---|---|---|
| C1 | Horas excesivas 7d | > 40h | x 2.0 pts/h | 30 pts | Si trabaja 55h: (55-40)*2 = 30 (tope) |
| C2 | Dias consecutivos | > 5 dias | x 5.0 pts/dia | 25 pts | Si 8 dias seguidos: (8-5)*5 = 15 |
| C3 | Pausas anomalas 7d | >= 1 | x 4.0 pts/pausa | 20 pts | Si 3 pausas: 3*4 = 12 |
| C4 | Underruns calidad 7d | >= 1 | x 5.0 pts/underrun | 15 pts | Si 2 underruns: 2*5 = 10 |
| C5 | Jornada excesiva (h/dia) | > 8h/dia | x 3.0 pts/(h/dia) | 10 pts | Si 10h/dia: (10-8)*3 = 6 |

**Score total teorico maximo: 30 + 25 + 20 + 15 + 10 = 100 puntos.**

### Tabla de niveles de riesgo:

| Nivel | Rango | Accion recomendada |
|---|---|---|
| `critical` | >= 70 | Retirada inmediata. Notificacion a encargado. |
| `high` | 50 - 69 | Rotacion de puesto. Supervision reforzada. |
| `elevated` | 30 - 49 | Monitorizacion. Proponer descanso extra. |
| `normal` | 0 - 29 | Operativa normal. |

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| staff_id | uniqueidentifier | - | - | ID del empleado |
| employee_code | varchar(20) | - | - | Codigo de empleado |
| staff_name | nvarchar(400) | - | - | Nombre completo (first + last) |
| company_id | tinyint | - | 1-9 | Empresa del grupo |
| hours_7d | decimal | horas | 0-168 | Horas totales trabajadas ultimos 7 dias |
| days_worked_7d | int | dias | 0-7 | Dias distintos con actividad en 7d |
| consecutive_days | int | dias | 0-14 | Racha maxima de dias consecutivos sin descanso |
| pause_count_7d | int | unidades | 0-N | Pausas con checkout_reason anormal en 7d |
| underrun_count_7d | int | unidades | 0-N | Quality flags tipo time_underrun en 7d |
| last_activity | datetime2 | timestamp | - | Ultimo registro de actividad |
| auto_ifc_score | decimal(5,2) | puntos | 0.00-100.00 | **Score IFC automatico** |
| auto_risk_level | varchar(10) | enum | normal/elevated/high/critical | **Nivel de riesgo derivado** |

---

## 5. JOINS Y RELACIONES

```
box00_adn.staff s (base)
    |
    |-- LEFT JOIN work_7d w
    |       ON w.operator_id = s.id
    |       (CTE desde maintenance.phase_time_logs)
    |
    |-- LEFT JOIN underruns_7d u
    |       ON u.operator_id = s.id
    |       (CTE desde maintenance.quality_flags)
    |
    |-- LEFT JOIN consecutive c
            ON c.operator_id = s.id
            (CTE desde maintenance.phase_time_logs, ventana 14d)
```

**Tipo de join:** LEFT JOIN en las 3 CTEs para incluir empleados sin actividad reciente (score = 0).

**Filtro base:** `s.is_active = 1` — solo personal activo.

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directamente sobre la vista. Los triggers relevantes en tablas fuente:

| Trigger | Tabla | Efecto en MC-22 |
|---|---|---|
| `TR_staff_object_index` | box00_adn.staff | Mantiene object_index al insertar/modificar staff |
| `TR_staff_offboarding_check` | box00_adn.staff | Valida baja de personal |

Los datos de `phase_time_logs` y `quality_flags` se alimentan en tiempo real desde el kiosco de planta (checkout de fases). No hay triggers intermedios que transformen datos — la vista calcula en tiempo real sobre datos crudos.

---

## 7. DEPENDENCIAS

```
MC-22 (Fatiga Operario Tiempo Real)
  |
  |-- depende de --> maintenance.phase_time_logs (alimentado por kiosco)
  |-- depende de --> maintenance.quality_flags (alimentado por MC-31 quality_flags)
  |-- depende de --> box00_adn.staff (maestro personal)
  |
  |-- alimenta a --> MC-23 (IFC Completo) — complementa con datos manuales
  |-- alimenta a --> MC-25 (CHR Real) — contexto de absentismo
  |-- alimenta a --> Dashboard RRHH (banner fatiga en KioskPhasePanel)
  |-- alimenta a --> quality_flags tipo 'worker_fatigue_warning'
```

---

## 8. EJEMPLO NUMERICO

### Escenario: Operario "Juan Garcia" (EMP-042), semana intensa

**Datos de entrada (ultimos 7 dias):**
- Horas trabajadas: 52h (lun 10h, mar 10h, mie 10h, jue 10h, vie 10h, sab 2h)
- Dias trabajados: 6 dias
- Dias consecutivos (sin descanso en 14d): 8 dias
- Pausas anomalas: 2 (una salida por dolor de espalda, otra sin justificar)
- Underruns de calidad: 1 (fase completada en 40% del tiempo MTM)

**Calculo paso a paso:**

| Componente | Calculo | Resultado |
|---|---|---|
| C1 Horas excesivas | LEAST((52 - 40) * 2.0, 30) = LEAST(24.0, 30) | **24.00** |
| C2 Dias consecutivos | LEAST((8 - 5) * 5.0, 25) = LEAST(15.0, 25) | **15.00** |
| C3 Pausas anomalas | LEAST(2 * 4.0, 20) = LEAST(8.0, 20) | **8.00** |
| C4 Underruns | LEAST(1 * 5.0, 15) = LEAST(5.0, 15) | **5.00** |
| C5 Jornada excesiva | h/dia = 52/6 = 8.67; LEAST((8.67 - 8) * 3.0, 10) = LEAST(2.0, 10) | **2.00** |
| **TOTAL** | 24 + 15 + 8 + 5 + 2 | **54.00** |

**Resultado:** `auto_ifc_score = 54.00`, `auto_risk_level = 'high'`

**Interpretacion:** Juan tiene riesgo alto. Principales contribuyentes: horas excesivas (24 pts) y racha sin descanso (15 pts). Se recomienda rotacion de puesto y dia de descanso compensatorio.

### Contra-ejemplo: Operaria "Maria Lopez" (EMP-015), semana normal

- Horas: 38h, Dias: 5, Consecutivos: 5, Pausas: 0, Underruns: 0
- C1: (38-40) negativo = 0, C2: (5-5) = 0, C3: 0, C4: 0, C5: 38/5=7.6 < 8 = 0
- **Total: 0.00, nivel: normal**

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Columnas | Uso en MC-22 |
|---|---|---|---|---|
| `ix_ptl_operator_7d` | phase_time_logs | NONCLUSTERED | operator_id, started_at | **Critico**: filtro ventana 7d por operario |
| `IX_ptl_active_operator` | phase_time_logs | NONCLUSTERED | is_active, operator_id | Filtro activos |
| `ix_ptl_checkout_reason` | phase_time_logs | NONCLUSTERED | checkout_reason | Conteo pausas anomalas |
| `NCSI_phase_time_logs_analytics` | phase_time_logs | COLUMNSTORE | (todas) | Agregaciones masivas (SUM, COUNT) |
| `ix_qf_active_unack` | quality_flags | NONCLUSTERED | is_active, flag_type | Filtro underruns activos |
| `IX_quality_flags_created_at_desc` | quality_flags | NONCLUSTERED | created_at DESC | Ventana temporal 7d |
| `pk_staff` | staff | CLUSTERED | id | JOIN principal |
| `uq_staff_employee_code` | staff | NONCLUSTERED UNIQUE | employee_code | Unicidad empleado |

**Nota rendimiento:** La CTE `consecutive` ejecuta una subconsulta correlacionada por operario con generacion de calendario inline (14 filas x N operarios). El indice `ix_ptl_operator_7d` es critico para evitar table scans.

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Experto en RRHH (Capital Humano y Talento)** | **#31** | Propietario principal del motor |
| Experto en Psicologia Positiva Industrial | #36 | Co-diseno de umbrales y pesos |
| Especialista en Mantenimiento Predictivo | #7 | Validacion de patrones de pausas |
| Consultor de Calidad (IATF 16949) | #8 | Relacion underruns-fatiga |

**Justificacion:** El Experto #31 (RRHH) es responsable del ciclo de vida de las personas y la transmision de conocimiento. La deteccion de fatiga es central a su mision de proteger el bienestar del trabajador. El Experto #36 (Psicologia Positiva) co-diseno los umbrales para que reflejen estados reales de fatiga, no solo metricas arbitrarias.
