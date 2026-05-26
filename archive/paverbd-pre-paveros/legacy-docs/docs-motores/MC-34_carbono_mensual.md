# MC-34: Huella de Carbono Mensual

**Motor de Calculo:** MC-34
**Tribunal:** 6 — Sostenibilidad y Finanzas
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Resumen Mensual de Huella de Carbono |
| **Vista SQL** | `sustainability.v_monthly_carbon_summary` |
| **Schema** | `sustainability` |
| **Proposito** | Agregar consumo energetico y emisiones CO2 por empresa/mes a partir de datos OEE de turnos. Calcula energia total (kWh), CO2 total (kg), CO2 por pieza buena, y maquinas activas. Factor de emision: 0.25 kg CO2/kWh (mix electrico Espana). |

---

## 2. TABLAS FUENTE

### 2.1 telemetry.oee_shifts (Turnos OEE)

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK |
| company_id | tinyint | NO | Agrupacion por empresa |
| machine_id | uniqueidentifier | NO | FK a maquina |
| shift_date | date | NO | **Agrupacion**: YEAR + MONTH |
| uptime_minutes | decimal | NO | **Minutos activo** para calculo energia |
| good_parts | int | SI | **Piezas buenas** para CO2/pieza |
| is_active | bit | NO | Filtro |

### 2.2 master.machines

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| id | uniqueidentifier | NO | PK, JOIN |
| avg_power_kw | decimal(9,?) | SI | **Potencia media** (preferente) |
| rated_power_kw | decimal(9,?) | SI | **Potencia nominal** x 0.7 (fallback) |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    os.company_id,
    YEAR(os.shift_date)   AS year,
    MONTH(os.shift_date)  AS month,
    COUNT(*)              AS total_shifts,

    -- Energia total (kWh)
    SUM(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7)
        * (os.uptime_minutes / 60.0)
    ) AS total_energy_kwh,

    -- CO2 total (kg) = energia x factor emision
    SUM(
        ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7)
        * (os.uptime_minutes / 60.0)
        * 0.25
    ) AS total_co2_kg,

    SUM(ISNULL(os.good_parts, 0)) AS total_good_parts,

    -- CO2 por pieza buena
    CASE WHEN SUM(ISNULL(os.good_parts, 0)) > 0
         THEN SUM(
             ISNULL(m.avg_power_kw, m.rated_power_kw * 0.7)
             * (os.uptime_minutes / 60.0) * 0.25
         ) / SUM(ISNULL(os.good_parts, 0))
         ELSE NULL
    END AS avg_co2_per_piece_kg,

    COUNT(DISTINCT os.machine_id) AS machines_active

FROM telemetry.oee_shifts os
JOIN master.machines m ON os.machine_id = m.id
WHERE os.is_active = 1
GROUP BY os.company_id, YEAR(os.shift_date), MONTH(os.shift_date);
```

### Formulas clave:

```
Potencia_efectiva (kW) = ISNULL(avg_power_kw, rated_power_kw * 0.70)
    -- Si hay medicion real (avg_power_kw), se usa.
    -- Si no, se estima al 70% de la nominal.

Energia_turno (kWh) = Potencia_efectiva * (uptime_minutes / 60)

CO2_turno (kg) = Energia_turno * 0.25
    -- Factor emision: 0.25 kg CO2/kWh (mix electrico Espana)

CO2_por_pieza (kg) = CO2_total / piezas_buenas
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| company_id | tinyint | - | 1-9 | Empresa |
| year | int | ano | 2024-2030 | Ano |
| month | int | mes | 1-12 | Mes |
| total_shifts | int | unidades | 0-N | Turnos del mes |
| **total_energy_kwh** | decimal | kWh | 0-1M | Energia total mes |
| **total_co2_kg** | decimal | kg CO2 | 0-250K | Emisiones CO2 mes |
| total_good_parts | int | piezas | 0-N | Piezas buenas mes |
| **avg_co2_per_piece_kg** | decimal | kg CO2/pieza | 0.0001-1.0 | Huella por pieza |
| machines_active | int | unidades | 0-100 | Maquinas activas en el mes |

---

## 5. JOINS Y RELACIONES

```
telemetry.oee_shifts os
    |
    |-- JOIN master.machines m ON os.machine_id = m.id

GROUP BY os.company_id, YEAR(os.shift_date), MONTH(os.shift_date)
```

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Efecto |
|---|---|---|
| `trg_oee_shifts_append_only` | telemetry.oee_shifts | Solo permite INSERT, no UPDATE |
| `trg_oee_shifts_no_tamper` | telemetry.oee_shifts | Impide manipulacion de datos OEE |

**Importancia:** Los triggers de inmutabilidad garantizan que los datos de huella de carbono no pueden ser falsificados retroactivamente. Esto es critico para certificaciones ISO 14067.

---

## 7. DEPENDENCIAS

```
MC-34 (Carbono Mensual)
  |
  |-- depende de --> telemetry.oee_shifts (datos de turnos)
  |-- depende de --> master.machines (potencia electrica)
  |
  |-- alimenta a --> MC-36 (ESG Scorecard) — indicadores carbon
  |-- alimenta a --> Sustainability Dashboard
  |-- alimenta a --> Reportes ISO 14067
  |-- complementa --> MC-35 (Carbono Turno) — granularidad mensual vs turno
```

---

## 8. EJEMPLO NUMERICO

**Empresa 1, Marzo 2026:**

| Maquina | Turnos | Potencia kW | Uptime/turno (min) | Energia (kWh) | CO2 (kg) | Piezas |
|---|---|---|---|---|---|---|
| PRENSA-001 | 45 | 75.0 | 420 | 75*420/60*45 = 23,625 | 5,906 | 180,000 |
| PRENSA-002 | 42 | 110.0 | 400 | 110*400/60*42 = 30,800 | 7,700 | 210,000 |
| CNC-003 | 20 | 18.0 (est: 25*0.7) | 360 | 18*360/60*20 = 2,160 | 540 | - |

**Totales mes:**
- total_energy_kwh = 56,585 kWh
- total_co2_kg = 14,146 kg
- total_good_parts = 390,000
- **avg_co2_per_piece_kg = 14,146 / 390,000 = 0.0363 kg CO2/pieza**
- machines_active = 3

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `IX_oee_shifts_date` | oee_shifts | NONCLUSTERED | GROUP BY fecha |
| `IX_oee_shifts_machine` | oee_shifts | NONCLUSTERED | JOIN maquinas |
| `UQ_oee_shift_unique` | oee_shifts | UNIQUE | Unicidad turno |
| `pk_machines` | machines | CLUSTERED | JOIN |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Experto en Sostenibilidad Industrial** | **#17** | Propietario: huella de carbono |
| Ingeniero de Sistemas PLC/SCADA | #6 | Datos de potencia |
| Analista de Negocio | #16 | KPIs sostenibilidad |

**Justificacion:** El Experto #17 integra consumo energetico y huella de carbono en la BD. Su obsesion: generosidad intergeneracional — dejar un mundo mejor para los companeros de 2075.
