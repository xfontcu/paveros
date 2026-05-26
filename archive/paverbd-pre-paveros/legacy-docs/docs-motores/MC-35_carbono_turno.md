# MC-35: Huella de Carbono por Turno

**Motor de Calculo:** MC-35
**Tribunal:** 6 — Sostenibilidad y Finanzas
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Huella de Carbono por Turno Individual |
| **Vista SQL** | `sustainability.v_shift_carbon_footprint` |
| **Schema** | `sustainability` |
| **Proposito** | Calcular energia consumida (kWh) y emisiones CO2 (kg) para cada turno individual de cada maquina. Granularidad maxima: un registro por turno/maquina. Incluye CO2 por pieza buena cuando hay produccion. Misma formula que MC-34 pero sin agregar. |

---

## 2. TABLAS FUENTE

### 2.1 telemetry.oee_shifts

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, salida como shift_id |
| machine_id | uniqueidentifier | NO | FK maquina |
| company_id | tinyint | NO | Empresa |
| shift_date | date | NO | Fecha turno |
| shift_number | int | NO | Numero turno (1/2/3) |
| uptime_minutes | decimal | NO | **Minutos activo** |
| total_strokes | bigint | ? | Golpes totales turno |
| good_parts | int | SI | Piezas buenas |
| oee_pct | decimal | SI | OEE del turno |
| is_active | bit | NO | Filtro |

### 2.2 master.machines

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, JOIN |
| name | nvarchar(300) | NO | Nombre maquina |
| asset_code | nvarchar(40) | NO | Codigo activo |
| avg_power_kw | decimal(9,?) | SI | Potencia media |
| rated_power_kw | decimal(9,?) | SI | Potencia nominal (fallback) |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    os.id AS shift_id,
    os.machine_id, os.company_id,
    os.shift_date, os.shift_number,
    m.name AS machine_name, m.asset_code AS machine_code,

    -- Energia del turno (kWh)
    CAST(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7)
        * (os.uptime_minutes / 60.0)
    AS DECIMAL(10,2)) AS energy_kwh,

    -- CO2 del turno (kg)
    CAST(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7)
        * (os.uptime_minutes / 60.0) * 0.25
    AS DECIMAL(10,3)) AS co2_kg,

    -- CO2 por pieza buena
    CASE WHEN ISNULL(os.good_parts, 0) > 0
         THEN CAST(
             ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7)
             * (os.uptime_minutes / 60.0) * 0.25 / os.good_parts
         AS DECIMAL(10,6))
         ELSE NULL
    END AS co2_per_piece_kg,

    os.total_strokes, os.good_parts, os.oee_pct, os.is_active

FROM telemetry.oee_shifts os
JOIN master.machines m ON os.machine_id = m.id
WHERE os.is_active = 1;
```

### Formulas (identicas a MC-34, sin agregacion):

```
energy_kwh = ISNULL(avg_power_kw, rated_power_kw * 0.70) * (uptime_minutes / 60)
co2_kg = energy_kwh * 0.25
co2_per_piece_kg = co2_kg / good_parts  (NULL si good_parts = 0)
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| shift_id | uniqueidentifier | - | - | PK turno |
| machine_id | uniqueidentifier | - | - | FK maquina |
| shift_date | date | fecha | - | Fecha |
| shift_number | int | turno | 1-3 | Numero turno |
| machine_name | nvarchar(300) | - | - | Nombre maquina |
| machine_code | nvarchar(40) | - | - | Codigo activo |
| **energy_kwh** | decimal(10,2) | kWh | 0-2000 | Energia consumida |
| **co2_kg** | decimal(10,3) | kg CO2 | 0-500 | Emisiones CO2 |
| **co2_per_piece_kg** | decimal(10,6) | kg CO2/pieza | 0.0001-1.0 | Huella unitaria |
| total_strokes | bigint | golpes | 0-N | Golpes del turno |
| good_parts | int | piezas | 0-N | Piezas buenas |
| oee_pct | decimal | % | 0-100 | OEE turno |

---

## 5. JOINS Y RELACIONES

```
telemetry.oee_shifts os
    |
    |-- JOIN master.machines m ON os.machine_id = m.id
```

Simple JOIN 1:1 turno->maquina. Sin agregacion.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Efecto |
|---|---|---|
| `trg_oee_shifts_append_only` | oee_shifts | Inmutabilidad: solo INSERT |
| `trg_oee_shifts_no_tamper` | oee_shifts | Proteccion anti-manipulacion |

---

## 7. DEPENDENCIAS

```
MC-35 (Carbono Turno)
  |
  |-- depende de --> telemetry.oee_shifts
  |-- depende de --> master.machines
  |
  |-- es base de --> MC-34 (Carbono Mensual) — agregacion de MC-35
  |-- alimenta a --> Analisis de eficiencia energetica por turno/maquina
  |-- alimenta a --> Deteccion de maquinas con alto consumo
```

---

## 8. EJEMPLO NUMERICO

**PRENSA-001, turno manana, 2026-03-25:**

| Dato | Valor |
|---|---|
| avg_power_kw | 75.0 kW |
| uptime_minutes | 420 min (7h activas de 8h turno) |
| good_parts | 4,200 piezas |

| Calculo | Formula | Resultado |
|---|---|---|
| energy_kwh | 75.0 * (420 / 60) | **525.00 kWh** |
| co2_kg | 525.00 * 0.25 | **131.250 kg CO2** |
| co2_per_piece_kg | 131.250 / 4,200 | **0.031250 kg CO2/pieza** |

**Equivalencia:** 31.25 g CO2 por pieza estampada.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `PK_oee_shifts` | oee_shifts | CLUSTERED | Base |
| `IX_oee_shifts_machine` | oee_shifts | NONCLUSTERED | JOIN maquina |
| `IX_oee_shifts_date` | oee_shifts | NONCLUSTERED | Filtro temporal |
| `pk_machines` | machines | CLUSTERED | JOIN |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Experto en Sostenibilidad Industrial** | **#17** | Propietario: huella unitaria |
| Ingeniero de Sistemas PLC/SCADA | #6 | Datos de potencia maquina |
| Especialista en Mantenimiento Predictivo | #7 | Correlacion consumo-desgaste |

**Justificacion:** MC-35 es la granularidad maxima de la huella de carbono. El Experto #17 la usa para identificar turnos/maquinas con consumo anomalo y correlacionar con OEE.
