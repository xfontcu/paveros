# MC-31: Quality Flags Activos

**Motor de Calculo:** MC-31
**Tribunal:** 5 — Calidad y Normativa
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Quality Flags Activos con Contexto Completo |
| **Vista SQL** | `maintenance.v_quality_flags_active` |
| **Schema** | `maintenance` |
| **Proposito** | Vista enriquecida de todos los quality flags activos con contexto completo: fase de fabricacion, componente, OF, maquina y tiempo MTM estandar para comparacion. Es el panel central de anomalias de calidad en tiempo real. |

---

## 2. TABLAS FUENTE

### 2.1 maintenance.quality_flags (Flags de calidad)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, salida como flag_id |
| flag_type | varchar(30) | NO | Tipo: time_overrun, time_underrun, cost_overrun, worker_fatigue_warning, iluo_gate |
| severity | varchar(10) | NO | warning / critical |
| title | nvarchar(400) | NO | Titulo descriptivo |
| detail | nvarchar(2000) | SI | Detalle del flag |
| metric_value | decimal(9,?) | SI | Valor medido |
| metric_threshold | decimal(9,?) | SI | Umbral que se supero |
| is_acknowledged | bit | NO | Si ha sido reconocido |
| acknowledged_by | uniqueidentifier | SI | Quien lo reconocio |
| acknowledged_at | datetime2 | SI | Cuando |
| of_component_phase_id | uniqueidentifier | SI | FK a fase |
| machine_id | uniqueidentifier | SI | FK a maquina |
| company_id | tinyint | NO | Empresa |
| is_active | bit | NO | Filtro: solo activos |
| created_at | datetime2 | NO | Fecha creacion |

### 2.2 maintenance.of_component_phases

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| phase_type_id | uniqueidentifier | NO | FK tipo fase |
| status | varchar(20) | NO | Estado fase |
| actual_minutes | int | SI | Minutos reales |
| of_component_id | uniqueidentifier | NO | FK componente |

### 2.3 master.manufacturing_phase_types

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| code | varchar(30) | NO | Codigo fase |
| name | nvarchar(200) | NO | Nombre fase |

### 2.4 maintenance.of_components

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| of_id | uniqueidentifier | NO | FK a OF |
| component_def_id | uniqueidentifier | NO | FK definicion componente |

### 2.5 maintenance.manufacturing_orders

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| of_number | varchar(20) | NO | Numero OF |

### 2.6 master.machines

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| asset_code | nvarchar(40) | NO | Codigo activo |
| name | nvarchar(300) | NO | Nombre maquina |

### 2.7 master.mtm_standard_times

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| phase_type_id | uniqueidentifier | NO | FK tipo fase |
| complexity_level | varchar(10) | NO | Filtro: 'medium' |
| material_category | nvarchar(100) | SI | Filtro: IS NULL |
| standard_minutes | decimal(9,?) | NO | Minutos estandar MTM |
| tolerance_pct | decimal(5,?) | NO | Tolerancia porcentual |
| is_active | bit | NO | Filtro |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    qf.id AS flag_id,
    qf.flag_type, qf.severity, qf.title, qf.detail,
    qf.metric_value, qf.metric_threshold,
    qf.is_acknowledged, qf.acknowledged_by, qf.acknowledged_at,
    qf.created_at AS flag_created_at,

    -- Contexto fase
    qf.of_component_phase_id,
    ocp.phase_type_id,
    pt.code AS phase_code, pt.name AS phase_name,
    ocp.status AS phase_status,
    ocp.actual_minutes,

    -- Contexto componente/OF
    oc.id AS of_component_id, oc.of_id,
    mo.of_number, oc.component_def_id,

    -- Contexto maquina
    qf.machine_id, m.asset_code AS machine_asset_code,
    m.name AS machine_name,

    -- MTM para comparacion
    mtm.standard_minutes AS mtm_standard_minutes,
    mtm.tolerance_pct AS mtm_tolerance_pct,

    qf.company_id

FROM maintenance.quality_flags qf
LEFT JOIN maintenance.of_component_phases ocp ON ocp.id = qf.of_component_phase_id
LEFT JOIN master.manufacturing_phase_types pt ON pt.id = ocp.phase_type_id
LEFT JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
LEFT JOIN maintenance.manufacturing_orders mo ON mo.id = oc.of_id
LEFT JOIN master.machines m ON m.id = qf.machine_id
LEFT JOIN master.mtm_standard_times mtm
    ON mtm.phase_type_id = ocp.phase_type_id
    AND mtm.complexity_level = 'medium'
    AND mtm.material_category IS NULL
    AND mtm.is_active = 1
WHERE qf.is_active = 1;
```

**Logica MTM:** Se une al tiempo estandar de complejidad 'medium' sin categoria de material especifica, proporcionando la referencia base para comparar `actual_minutes` vs `standard_minutes`.

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| flag_id | uniqueidentifier | - | - | PK flag |
| flag_type | varchar(30) | enum | time_overrun/time_underrun/cost_overrun/worker_fatigue_warning/iluo_gate | Tipo anomalia |
| severity | varchar(10) | enum | warning/critical | Gravedad |
| title | nvarchar(400) | - | - | Titulo |
| metric_value | decimal | variable | - | Valor que disparo el flag |
| metric_threshold | decimal | variable | - | Umbral superado |
| is_acknowledged | bit | bool | 0/1 | Reconocido? |
| phase_code | varchar(30) | - | - | Codigo fase afectada |
| phase_name | nvarchar(200) | - | - | Nombre fase |
| actual_minutes | int | minutos | 0-N | Minutos reales de la fase |
| of_number | varchar(20) | - | - | Numero OF |
| machine_asset_code | nvarchar(40) | - | - | Codigo maquina |
| mtm_standard_minutes | decimal | minutos | 0-N | Referencia MTM |
| mtm_tolerance_pct | decimal | % | 0-100 | Tolerancia MTM |

---

## 5. JOINS Y RELACIONES

```
maintenance.quality_flags qf (base, WHERE is_active = 1)
    |
    |-- LEFT JOIN maintenance.of_component_phases ocp
    |       ON ocp.id = qf.of_component_phase_id
    |       |
    |       |-- LEFT JOIN master.manufacturing_phase_types pt
    |       |       ON pt.id = ocp.phase_type_id
    |       |
    |       |-- LEFT JOIN master.mtm_standard_times mtm
    |               ON mtm.phase_type_id = ocp.phase_type_id
    |               AND mtm.complexity_level = 'medium'
    |               AND mtm.material_category IS NULL
    |               AND mtm.is_active = 1
    |
    |-- LEFT JOIN maintenance.of_components oc
    |       ON oc.id = ocp.of_component_id
    |       |
    |       |-- LEFT JOIN maintenance.manufacturing_orders mo
    |               ON mo.id = oc.of_id
    |
    |-- LEFT JOIN master.machines m
            ON m.id = qf.machine_id
```

**Todo LEFT JOIN:** Un flag puede existir sin fase asociada (ej: flag de fatiga) o sin maquina.

---

## 6. TRIGGERS ASOCIADOS

Los quality flags se crean via:
- Checkout automatico (time_overrun, time_underrun, cost_overrun)
- Motor MC-22 (worker_fatigue_warning)
- Gate ILUO (iluo_gate)

No hay triggers directos sobre quality_flags que modifiquen esta vista.

---

## 7. DEPENDENCIAS

```
MC-31 (Quality Flags)
  |
  |-- depende de --> maintenance.quality_flags (flags)
  |-- depende de --> maintenance.of_component_phases (fases)
  |-- depende de --> maintenance.of_components + manufacturing_orders (OFs)
  |-- depende de --> master.machines (maquinas)
  |-- depende de --> master.mtm_standard_times (referencia MTM)
  |-- depende de --> master.manufacturing_phase_types (tipos fase)
  |
  |-- alimentado por --> MC-22 (Fatiga) — genera worker_fatigue_warning
  |-- alimenta a --> Dashboard Calidad (flags activos)
  |-- alimenta a --> Kiosco (alertas en panel de fase)
  |-- alimenta a --> MC-29 (FMEA) — flags como evidencia de modos de fallo
```

---

## 8. EJEMPLO NUMERICO

### Flag tipo time_overrun:

| Campo | Valor |
|---|---|
| flag_type | time_overrun |
| severity | warning |
| title | Fase CNC_MILLING excede tiempo MTM |
| metric_value | 185.00 (minutos reales) |
| metric_threshold | 150.00 (MTM + tolerancia) |
| phase_code | CNC_MILLING |
| of_number | OF-2026-0342 |
| machine_asset_code | CNC-003 |
| mtm_standard_minutes | 120.00 |
| mtm_tolerance_pct | 25.00 |

**Logica:** Umbral = 120 x (1 + 0.25) = 150 min. Real = 185 min. Exceso = 23.3%. Flag generado.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `ix_qf_active_unack` | quality_flags | NONCLUSTERED | Filtro is_active + no acknowledged |
| `ix_qf_phase` | quality_flags | NONCLUSTERED | JOIN con fases |
| `ix_qf_machine` | quality_flags | NONCLUSTERED | JOIN con maquinas |
| `IX_qf_unresolved` | quality_flags | NONCLUSTERED | Flags sin cerrar |
| `IX_quality_flags_severity` | quality_flags | NONCLUSTERED | Filtro por severidad |
| `IX_quality_flags_created_at_desc` | quality_flags | NONCLUSTERED | Orden cronologico |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Consultor de Calidad (IATF 16949)** | **#8** | Propietario: trazabilidad de anomalias |
| Experto en Mejora Continua y MTM | #35 | Tiempos estandar y tolerancias |
| Especialista en Mantenimiento Predictivo | #7 | Flags de maquina |
| Experto en RRHH | #31 | Flags de fatiga |

**Justificacion:** El Experto #8 necesita evidencia inmediata de anomalias para trazabilidad en auditorias. Un quality flag no reconocido es una pieza potencialmente defectuosa en circulacion.
