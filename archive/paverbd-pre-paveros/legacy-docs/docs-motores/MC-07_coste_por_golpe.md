# MC-07: Coste por Golpe de Prensa

**Tribunal:** 1 - Costes y Rentabilidad
**Fecha:** 2026-03-25
**Migración origen:** V089 (089_migration_blindaje_45_expertos.sql) -- tabla energy_per_cycle; vista en __raw_definitions

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Coste por Golpe de Prensa |
| **Vista/SP** | `telemetry.v_cost_per_stroke` |
| **Schema** | `telemetry` |
| **Tipo objeto** | VIEW |
| **Propósito** | Calcular el coste unitario por golpe de prensa y por pieza buena, así como el consumo energético por golpe. Cruza datos OEE de turno con la tarifa hora de máquina y la telemetría energética. Es el motor que traduce el coste-máquina en coste-unitario real de producción. |

---

## 2. TABLAS FUENTE

### 2.1 telemetry.oee_shifts (tabla base -- turnos OEE)

| Columna | Tipo SQL | Descripción | Uso en MC-07 |
|---------|----------|-------------|--------------|
| `id` | UNIQUEIDENTIFIER | PK del turno | Expuesto como `shift_id`; JOIN con energy_per_cycle |
| `machine_id` | UNIQUEIDENTIFIER | FK a master.machines | JOIN con machines |
| `shift_date` | DATE | Fecha del turno | Expuesto directamente |
| `shift_number` | INT | Número de turno (1, 2, 3) | Expuesto directamente |
| `total_strokes` | INT | Golpes totales del turno | **Divisor principal** |
| `good_parts` | INT | Piezas buenas producidas | Divisor para cost_per_good_part |
| `scrap_parts` | INT | Piezas rechazadas | Informativo |
| `uptime_minutes` | DECIMAL | Minutos de funcionamiento | Informativo |
| `downtime_minutes` | DECIMAL | Minutos de parada | Informativo |
| `oee_pct` | DECIMAL | OEE del turno en % | Informativo |
| `machine_cost_eur` | DECIMAL | **Coste total de máquina del turno** | **Dividendo principal** |

### 2.2 master.machines (tabla maestra -- máquinas)

| Columna | Tipo SQL | Descripción | Uso en MC-07 |
|---------|----------|-------------|--------------|
| `id` | UNIQUEIDENTIFIER | PK de la máquina | JOIN con oee_shifts |
| `asset_code` | VARCHAR | Código de activo | Expuesto directamente |
| `name` | NVARCHAR | Nombre de la máquina | Expuesto como `machine_name` |
| `machine_rate_eur_hour` | DECIMAL | Tarifa hora de la máquina | Expuesto directamente (informativo) |

### 2.3 telemetry.energy_per_cycle (tabla telemetría -- energía por ciclo)

| Columna | Tipo SQL | Descripción | Uso en OUTER APPLY |
|---------|----------|-------------|-------------------|
| `machine_id` | UNIQUEIDENTIFIER | FK a machines | WHERE = os.machine_id |
| `shift_id` | UNIQUEIDENTIFIER | FK a oee_shifts | WHERE = os.id |
| `energy_kwh` | DECIMAL | Energía consumida por ciclo (kWh) | SUM para total_energy_kwh |
| `active_power_kw` | DECIMAL(8,2) | Potencia activa | No usado en vista (disponible para análisis) |
| `reactive_power_kvar` | DECIMAL(8,2) | Potencia reactiva | No usado en vista |
| `cycle_duration_ms` | INT | Duración del ciclo en ms | No usado en vista |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: JOIN base -- Turno OEE con máquina

```sql
FROM telemetry.oee_shifts os
JOIN master.machines m ON m.id = os.machine_id
```

### Paso 2: OUTER APPLY -- Energía total del turno

```sql
OUTER APPLY (
    SELECT SUM(energy_kwh) AS total_energy_kwh
    FROM telemetry.energy_per_cycle e
    WHERE e.machine_id = os.machine_id
      AND e.shift_id = os.id
) epc
```

**Nota:** Se usa `OUTER APPLY` (no LEFT JOIN) porque la subquery es correlacionada con 2 columnas del turno. Si no hay registros de energía, `total_energy_kwh` será NULL.

### Paso 3: Fórmula -- Coste por golpe

```
                         machine_cost_eur
cost_per_stroke_eur = ─────────────────────
                        total_strokes
```

```sql
CASE WHEN os.total_strokes > 0
    THEN CAST(os.machine_cost_eur / os.total_strokes AS DECIMAL(10,6))
    ELSE NULL
END AS cost_per_stroke_eur
```

**Protección division-by-zero:** Devuelve NULL si total_strokes = 0 (turno sin producción).
**Precisión:** 6 decimales porque el coste por golpe puede ser fracciones de céntimo (0,001234 EUR).

### Paso 4: Fórmula -- Coste por pieza buena

```
                              machine_cost_eur
cost_per_good_part_eur = ─────────────────────────
                              good_parts
```

```sql
CASE WHEN os.good_parts > 0
    THEN CAST(os.machine_cost_eur / os.good_parts AS DECIMAL(10,4))
    ELSE NULL
END AS cost_per_good_part_eur
```

**Diferencia con cost_per_stroke:** `good_parts` excluye el scrap. Si un troquel progresivo hace 2 piezas por golpe, good_parts < total_strokes. Si hay scrap, good_parts < total_strokes aún más. Esta métrica refleja el coste real por pieza vendible.

### Paso 5: Fórmula -- Energía por golpe

```
                       total_energy_kwh
kwh_per_stroke = ─────────────────────────
                    total_strokes
```

```sql
CASE WHEN os.total_strokes > 0 AND epc.total_energy_kwh IS NOT NULL
    THEN CAST(epc.total_energy_kwh / os.total_strokes AS DECIMAL(10,6))
    ELSE NULL
END AS kwh_per_stroke
```

**Doble protección:** Solo calcula si hay golpes Y hay datos de energía. NULL si falta cualquiera de los dos.

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango esperado | Descripción |
|-------|----------|--------|----------------|-------------|
| `shift_id` | UNIQUEIDENTIFIER | - | - | PK del turno OEE |
| `machine_id` | UNIQUEIDENTIFIER | - | - | FK de la máquina |
| `asset_code` | VARCHAR | - | PRE-001... | Código de activo |
| `machine_name` | NVARCHAR | - | - | Nombre legible |
| `machine_rate_eur_hour` | DECIMAL | EUR/hora | 30-120 | Tarifa hora de la máquina |
| `shift_date` | DATE | Fecha | - | Fecha del turno |
| `shift_number` | INT | - | 1, 2, 3 | Turno (mañana, tarde, noche) |
| `total_strokes` | INT | Golpes | 0-50.000 | Golpes totales del turno |
| `good_parts` | INT | Piezas | 0-50.000 | Piezas buenas |
| `scrap_parts` | INT | Piezas | 0-5.000 | Piezas rechazadas |
| `uptime_minutes` | DECIMAL | Minutos | 0-480 | Tiempo productivo |
| `downtime_minutes` | DECIMAL | Minutos | 0-480 | Tiempo de parada |
| `oee_pct` | DECIMAL | % | 0-100 | OEE del turno |
| `machine_cost_eur` | DECIMAL | EUR | 0-5.000 | Coste total de máquina del turno |
| `cost_per_stroke_eur` | DECIMAL(10,6) | EUR/golpe | 0,0005-0,05 | **Coste por golpe de prensa** |
| `cost_per_good_part_eur` | DECIMAL(10,4) | EUR/pieza | 0,01-1,00 | **Coste por pieza buena** |
| `total_energy_kwh` | DECIMAL | kWh | 0-500 | Energía total consumida en el turno |
| `kwh_per_stroke` | DECIMAL(10,6) | kWh/golpe | 0,001-0,05 | **Energía por golpe** |

---

## 5. JOINS Y RELACIONES

```sql
FROM telemetry.oee_shifts os
    JOIN master.machines m         ON m.id = os.machine_id          -- INNER: toda fila OEE tiene máquina
    OUTER APPLY (                                                    -- Energía del turno (puede no existir)
        SELECT SUM(energy_kwh) AS total_energy_kwh
        FROM telemetry.energy_per_cycle e
        WHERE e.machine_id = os.machine_id
          AND e.shift_id = os.id
    ) epc
```

**Detalle de relaciones:**

| Relación | Tipo | Cardinalidad | Condición |
|----------|------|-------------|-----------|
| `oee_shifts → machines` | INNER JOIN | N:1 | `m.id = os.machine_id` |
| `oee_shifts → energy_per_cycle` | OUTER APPLY | 1:N (agregado a 1:1) | `e.machine_id = os.machine_id AND e.shift_id = os.id` |

**No hay WHERE en la vista.** Todos los turnos OEE se incluyen (activos o no). El filtrado se hace en las queries que consumen esta vista.

---

## 6. TRIGGERS ASOCIADOS

### Triggers que alimentan este motor:

| Trigger/SP | Tabla afectada | Efecto |
|------------|---------------|--------|
| `telemetry.sp_record_oee_shift` (MC-09) | `telemetry.oee_shifts` | Inserta/actualiza turnos OEE con machine_cost_eur calculado |
| Inserción directa de telemetría | `telemetry.energy_per_cycle` | Carga de datos energéticos por ciclo |

**Origen de `machine_cost_eur`:** Este campo se calcula en el SP `sp_record_oee_shift` como:
```
machine_cost_eur = (uptime_minutes / 60.0) × machine_rate_eur_hour
```
Es decir, el coste de máquina se basa en el tiempo productivo multiplicado por la tarifa hora de la máquina.

### Triggers que consumen este motor:

Ninguno directamente. Consumido por:
- Backend: endpoint `/telemetry/cost-per-stroke`
- Frontend: componente OeeDashboard (sección coste unitario)
- Reportes de producción

---

## 7. DEPENDENCIAS

```
MC-07 (v_cost_per_stroke)
  ├── telemetry.oee_shifts            ← alimentada por MC-09 (sp_record_oee_shift)
  │   └── machine_cost_eur            ← calculada como uptime × machine_rate
  ├── master.machines                  (tarifa hora, código activo)
  └── telemetry.energy_per_cycle       (telemetría energética, opcional)
```

**Dependencias indirectas:**
- MC-09 (`sp_record_oee_shift`) -- genera los registros de turno que MC-07 consume
- `master.machines.machine_rate_eur_hour` -- la tarifa hora debe reflejar el coste real de operación (amortización + energía base + mantenimiento)

**Es consumido por:**
- Reportes de coste unitario
- Análisis de rentabilidad por máquina

---

## 8. EJEMPLO NUMERICO

### Escenario: Prensa PRE-003 "Schuler 250T", turno 1, fecha 2026-03-20

**Datos del turno (oee_shifts):**
```
total_strokes       = 18.500
good_parts          = 17.760      (scrap_parts = 740, ~ 4% scrap)
uptime_minutes      = 420
downtime_minutes    = 60
oee_pct             = 78.5
machine_cost_eur    = 420 / 60 × 65.00 = 455,00 EUR
```
*(machine_rate_eur_hour = 65,00 EUR/hora)*

**Datos de energía (energy_per_cycle, sumados):**
```
total_energy_kwh = 245,80 kWh  (18.500 ciclos × ~0,0133 kWh/ciclo medio)
```

**Cálculos:**

```
cost_per_stroke_eur    = 455,00 / 18.500      = 0,024595 EUR/golpe
cost_per_good_part_eur = 455,00 / 17.760      = 0,0256 EUR/pieza buena
kwh_per_stroke         = 245,80 / 18.500      = 0,013286 kWh/golpe
```

**Interpretación:**
- Cada golpe de prensa cuesta 2,46 céntimos de euro en coste de máquina
- Cada pieza buena cuesta 2,56 céntimos (un 4% más por el scrap)
- Cada golpe consume 13,3 Wh de energía eléctrica

---

## 9. INDICES CRITICOS

| Índice | Tabla | Columnas | Tipo | Impacto |
|--------|-------|----------|------|---------|
| PK `telemetry.oee_shifts` | `telemetry.oee_shifts` | `(id)` | PK Clustered | Tabla driver |
| Índice machine_id+date | `telemetry.oee_shifts` | `(machine_id, shift_date)` | Compuesto | Filtro por máquina y fecha |
| PK `master.machines` | `master.machines` | `(id)` | PK Clustered | JOIN |
| `ix_epc_machine_time` | `telemetry.energy_per_cycle` | `(machine_id, recorded_at DESC)` | Compuesto | **Crítico para OUTER APPLY** |

**Índice más crítico:** `ix_epc_machine_time` en `energy_per_cycle` porque el OUTER APPLY necesita localizar rápidamente todos los ciclos de energía de una máquina en un turno específico. Con 2,7M golpes/día teóricos, esta tabla puede crecer muy rápido.

**Sugerencia de mejora:** Un índice adicional `(machine_id, shift_id) INCLUDE (energy_kwh)` sería óptimo para esta vista, ya que la query filtra por `machine_id + shift_id` y solo necesita `energy_kwh`.

---

## 10. EXPERTO RESPONSABLE

| Campo | Valor |
|-------|-------|
| **Experto principal** | #06 Responsable de Producción |
| **Misión** | "Coste real por golpe" -- esta es literalmente su obsesión: conocer cuánto cuesta cada golpe de prensa |
| **Validación** | Confirma que machine_rate_eur_hour refleja el coste real de operación de cada prensa |
| **Experto secundario** | #17 Responsable de Sostenibilidad |
| **Misión secundaria** | Valida que los datos de energía por ciclo (kWh/golpe) son correctos y sirven para el cálculo de huella de carbono (MC-34, MC-35) |
| **Experto terciario** | #21 Director Financiero |
| **Misión terciaria** | Consume el coste por golpe para valorar la rentabilidad real de la producción |
