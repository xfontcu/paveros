# MC-28: SPC Status (Control Estadistico de Procesos)

**Motor de Calculo:** MC-28
**Tribunal:** 5 — Calidad y Normativa
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Estado SPC por Grafico de Control |
| **Vista SQL** | `quality.v_spc_status` |
| **Schema** | `quality` |
| **Proposito** | Consolidar el estado de cada grafico de control SPC: ultimo Cpk, Ppk, nivel sigma, estado de capacidad y conteo de lecturas fuera de control en los ultimos 30 dias. Es el panel de control de calidad estadistica de la planta. |

---

## 2. TABLAS FUENTE

### 2.1 quality.spc_charts (Graficos de control)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| chart_id | int | NO | PK |
| chart_code | nvarchar(60) | NO | Codigo del grafico |
| characteristic_name | nvarchar(600) | NO | Caracteristica controlada |
| chart_type | nvarchar(40) | NO | Tipo (X-bar R, X-bar S, I-MR) |
| machine_id | int | SI | Maquina asociada |
| usl | decimal(9,?) | SI | Upper Specification Limit |
| lsl | decimal(9,?) | SI | Lower Specification Limit |
| ucl | decimal(9,?) | SI | Upper Control Limit |
| lcl | decimal(9,?) | SI | Lower Control Limit |
| center_line | decimal(9,?) | SI | Linea central |
| subgroup_size | int | NO | Tamano de subgrupo |
| is_active | bit | NO | Filtro |

### 2.2 quality.spc_capability (Estudios de capacidad)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| capability_id | int | NO | PK |
| chart_id | int | NO | FK al grafico |
| period_end | date | NO | **ORDER BY DESC** para ultimo estudio |
| cpk | decimal(5,?) | SI | **Cpk mas reciente** |
| ppk | decimal(5,?) | SI | **Ppk mas reciente** |
| capability_status | nvarchar(40) | NO | **Estado** (capable/marginal/not_capable) |
| sigma_level | decimal(5,?) | SI | **Nivel sigma** |

### 2.3 quality.spc_readings (Lecturas individuales)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| reading_id | bigint | NO | PK |
| chart_id | int | NO | FK al grafico |
| is_out_of_control | bit | NO | **Filtro OOC** |
| measured_at | datetime2(8) | NO | **Ventana 30d** |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    c.chart_id, c.chart_code, c.characteristic_name,
    c.chart_type, c.machine_id, c.is_active,

    -- Ultimo estudio de capacidad (OUTER APPLY TOP 1)
    cap.cpk           AS latest_cpk,
    cap.ppk           AS latest_ppk,
    cap.capability_status,
    cap.sigma_level,

    -- Lecturas OOC ultimos 30 dias
    (SELECT COUNT(*) FROM quality.spc_readings r
     WHERE r.chart_id = c.chart_id
       AND r.is_out_of_control = 1
       AND r.measured_at >= DATEADD(DAY, -30, GETUTCDATE())) AS ooc_last_30d,

    -- Total lecturas ultimos 30 dias
    (SELECT COUNT(*) FROM quality.spc_readings r
     WHERE r.chart_id = c.chart_id
       AND r.measured_at >= DATEADD(DAY, -30, GETUTCDATE())) AS readings_last_30d

FROM quality.spc_charts c
OUTER APPLY (
    SELECT TOP 1 cpk, ppk, capability_status, sigma_level
    FROM quality.spc_capability cap
    WHERE cap.chart_id = c.chart_id
    ORDER BY cap.period_end DESC
) cap;
```

### Formulas SPC subyacentes (calculadas en spc_capability):

```
Cpk = MIN( (USL - X_bar) / (3 * sigma_within),
           (X_bar - LSL) / (3 * sigma_within) )

Ppk = MIN( (USL - X_bar) / (3 * sigma_overall),
           (X_bar - LSL) / (3 * sigma_overall) )

sigma_within = R_bar / d2  (para X-bar R)
sigma_overall = S de todas las lecturas individuales

Sigma_level = Cpk * 3 (aproximado)
```

### Criterios de capability_status:

| Estado | Criterio |
|---|---|
| `capable` | Cpk >= 1.33 |
| `marginal` | 1.00 <= Cpk < 1.33 |
| `not_capable` | Cpk < 1.00 |

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| chart_id | int | - | - | PK grafico |
| chart_code | nvarchar(60) | - | - | Codigo |
| characteristic_name | nvarchar(600) | - | - | Caracteristica |
| chart_type | nvarchar(40) | enum | X-bar R/X-bar S/I-MR | Tipo grafico |
| machine_id | int | - | - | FK maquina |
| **latest_cpk** | decimal(5,?) | indice | 0.00-3.00+ | Cpk mas reciente |
| **latest_ppk** | decimal(5,?) | indice | 0.00-3.00+ | Ppk mas reciente |
| **capability_status** | nvarchar(40) | enum | capable/marginal/not_capable | Estado capacidad |
| **sigma_level** | decimal(5,?) | sigma | 1.0-6.0+ | Nivel sigma |
| **ooc_last_30d** | int | unidades | 0-N | Lecturas fuera de control (30d) |
| **readings_last_30d** | int | unidades | 0-N | Total lecturas (30d) |

---

## 5. JOINS Y RELACIONES

```
quality.spc_charts c (base)
    |
    |-- OUTER APPLY (TOP 1 de spc_capability ORDER BY period_end DESC)
    |       -> Ultimo estudio de capacidad
    |
    |-- Subconsultas correlacionadas a spc_readings
            -> OOC y total lecturas (ventana 30d)
```

**OUTER APPLY:** Devuelve graficos sin estudio de capacidad (cap.* = NULL).

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directos sobre las tablas SPC. Los datos se insertan via API de lecturas.

---

## 7. DEPENDENCIAS

```
MC-28 (SPC Status)
  |
  |-- depende de --> quality.spc_charts (definicion graficos)
  |-- depende de --> quality.spc_capability (estudios de capacidad)
  |-- depende de --> quality.spc_readings (lecturas)
  |
  |-- alimenta a --> MC-30 (Automotive Readiness) — estado Capability
  |-- alimenta a --> Quality Dashboard (semaforo SPC)
  |-- alimenta a --> PPAP element e11 (Initial Process Studies)
```

---

## 8. EJEMPLO NUMERICO

### Grafico SPC-001: Diametro exterior pieza A

**Datos:**
- USL = 25.10 mm, LSL = 24.90 mm, Target = 25.00 mm
- Ultimo estudio: X_bar = 25.02, sigma_within = 0.025

**Calculo Cpk:**
```
Cpk = MIN( (25.10 - 25.02) / (3 * 0.025),  (25.02 - 24.90) / (3 * 0.025) )
    = MIN( 0.08 / 0.075,  0.12 / 0.075 )
    = MIN( 1.067,  1.600 )
    = 1.067
```

**Resultado:** Cpk = 1.07, capability_status = 'marginal', sigma_level = 3.2

**Lecturas 30d:** 150 lecturas, 3 OOC (2.0% fuera de control)

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `PK__spc_char__D7FFC8C20177DB91` | spc_charts | CLUSTERED | Base |
| `IX_spc_capability_chart` | spc_capability | NONCLUSTERED | OUTER APPLY por chart_id |
| `IX_spc_readings_chart` | spc_readings | NONCLUSTERED | Subconsulta por chart_id |
| `IX_spc_readings_ooc` | spc_readings | NONCLUSTERED | Filtro is_out_of_control |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Consultor de Calidad (IATF 16949)** | **#8** | Propietario: trazabilidad SPC |
| Experto en Gestion de Calidad Automotriz | #24 | Requisitos Cpk cliente |
| Ingeniero de Procesos de Estampacion | #13 | Parametros de proceso |

**Justificacion:** El Experto #8 garantiza que cada dato de inspeccion sea una promesa cumplida. El SPC es el nucleo de la evidencia de calidad para auditorias IATF 16949 y VDA 6.3.
