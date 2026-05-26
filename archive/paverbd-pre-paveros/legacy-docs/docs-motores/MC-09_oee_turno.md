# MC-09: OEE por Turno

> Motor Molecular del cálculo OEE (Overall Equipment Effectiveness) por turno individual de prensa.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | OEE por Turno |
| **Objeto SQL** | `telemetry.sp_record_oee_shift` (Stored Procedure) |
| **Schema** | `telemetry` |
| **Propósito** | Calcular y registrar el OEE desglosado (Disponibilidad, Rendimiento, Calidad) para cada turno de cada prensa. Actualizar golpes en troquel, emitir alertas vía Cúpula y detectar necesidad de afilado. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `telemetry.oee_shifts` | id, machine_id, company_id, die_id, manufacturing_order_id, shift_date, shift_number, shift_start, total_strokes, target_strokes, shift_duration_minutes, uptime_minutes, downtime_minutes, setup_minutes, availability_pct, performance_pct, quality_pct, oee_pct, total_parts_produced, good_parts, scrap_parts, machine_cost_eur, die_strokes_synced, data_input_type, source_file_path, source_file_hash, recorded_by, recorded_at, is_active | Tabla destino (UPSERT) |
| `telemetry.press_configurations` | machine_id, nominal_strokes_per_minute, shift_1_start, shift_2_start, shift_3_start, oee_warning_pct, oee_critical_pct, oee_emergency_pct, is_active | Configuración nominal de la prensa |
| `master.machines` | id, machine_rate_eur_hour | Tarifa horaria máquina |
| `maintenance.manufacturing_orders` | id, die_id, press_line_id, status, is_active, created_at | OF activa para vincular troquel |
| `engineering.dies` | id, current_strokes, strokes_since_sharpen, total_strokes_lifetime, sharpen_limit_strokes, modified_at | Contadores de golpes del troquel |
| `nexus.event_bus` | id, event_type, event_category, source_scope_type, source_scope_id, source_entity_type, source_entity_id, payload_json, status, emitted_at, data_source_type, data_source_priority, routed_via_cupula | Bus de eventos para alertas |
| `dome_core.cupula_scopes` | scope_type, scope_id, scope_name, company_id, is_active | Resolución de scope para eventos |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: Tiempo efectivo
```
effective_time = shift_duration_minutes - setup_minutes
```

### Paso 2: Golpes objetivo
```
target_strokes = nominal_strokes_per_minute × uptime_minutes
```

### Paso 3: Disponibilidad (Availability)
```
                    uptime_minutes
Availability % = ───────────────── × 100
                   effective_time
```

### Paso 4: Rendimiento (Performance)
```
                    total_strokes
Performance % = ───────────────── × 100      (cap máximo: 200%)
                   target_strokes
```

### Paso 5: Calidad (Quality)
```
                  good_parts
Quality % = ───────────────────── × 100
              total_parts_produced
```

### Paso 6: OEE compuesto
```
            Availability     Performance     Quality
OEE % = ─────────────── × ─────────────── × ─────────── × 100
               100              100             100
```

### Paso 7: Coste máquina del turno
```
                       uptime_minutes
machine_cost_eur = ────────────────── × machine_rate_eur_hour
                          60
```

### Paso 8: Delta de golpes (idempotencia)
```
delta_strokes = total_strokes - already_synced
```
Se aplica como incremento a `engineering.dies`:
- `current_strokes += delta_strokes`
- `strokes_since_sharpen += delta_strokes`
- `total_strokes_lifetime += delta_strokes`

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango |
|-------|----------|--------|-------|
| `availability_pct` | DECIMAL(5,2) | % | 0.00 – 100.00 |
| `performance_pct` | DECIMAL(5,2) | % | 0.00 – 200.00 |
| `quality_pct` | DECIMAL(5,2) | % | 0.00 – 100.00 |
| `oee_pct` | DECIMAL(5,2) | % | 0.00 – 200.00 |
| `target_strokes` | BIGINT | golpes | 0 – ∞ |
| `machine_cost_eur` | DECIMAL(18,4) | EUR | 0.00 – ∞ |
| `delta_strokes` | BIGINT | golpes | 0 – ∞ |
| `effective_time` | SMALLINT | minutos | 0 – 480 |

---

## 5. JOINS Y RELACIONES

```
telemetry.press_configurations
    JOIN master.machines            ON m.id = pc.machine_id
    WHERE pc.machine_id = @machine_id AND pc.is_active = 1

maintenance.manufacturing_orders
    WHERE mo.press_line_id = @machine_id
      AND mo.status IN ('active','in_progress')
      AND mo.is_active = 1
    ORDER BY mo.created_at DESC    → TOP 1 para @die_id, @mo_id

telemetry.oee_shifts (UPSERT)
    WHERE machine_id = @machine_id
      AND shift_date = @shift_date
      AND shift_number = @shift_number

engineering.dies (UPDATE golpes)
    WHERE id = @die_id

dome_core.cupula_scopes (evento)
    WHERE scope_type = 'department'
      AND company_id = @company_id
      AND scope_name LIKE N'%Producción%'
```

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `trg_oee_shifts_append_only` | `telemetry.oee_shifts` | Impide DELETE de registros OEE (append-only) |
| `trg_oee_shifts_no_tamper` | `telemetry.oee_shifts` | Impide modificación de campos críticos ya consolidados |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-09 → MC-10 | Alimenta | Los registros de `oee_shifts` alimentan `v_oee_dashboard` |
| MC-09 → MC-11 | Alimenta | Los turnos se agregan en `sp_generate_daily_summary` |
| MC-09 → MC-16 | Alimenta | El delta de golpes actualiza contadores del troquel para MTBF |
| MC-09 ← press_configurations | Requiere | Necesita configuración nominal activa para calcular target |
| MC-09 → nexus.event_bus | Emite | Eventos `die.sharpen_needed` y `telemetry.oee_alert` |

---

## 8. EJEMPLO NUMÉRICO

**Datos de entrada:**
- Turno: 1 (06:00–14:00), duración 480 min, setup 30 min
- Uptime: 400 min, downtime: 50 min
- Nominal SPM: 70 golpes/min
- Golpes reales: 25,200
- Piezas producidas: 12,500 | Buenas: 12,100 | Scrap: 400
- Tarifa máquina: 45.00 EUR/h
- Golpes previos sincronizados: 0

**Cálculo:**
```
effective_time   = 480 - 30 = 450 min
target_strokes   = 70 × 400 = 28,000
Availability     = 400 / 450 × 100 = 88.89%
Performance      = 25,200 / 28,000 × 100 = 90.00%
Quality          = 12,100 / 12,500 × 100 = 96.80%

OEE = (88.89/100) × (90.00/100) × (96.80/100) × 100
OEE = 0.8889 × 0.9000 × 0.9680 × 100 = 77.42%

machine_cost     = 400 / 60 × 45.00 = 300.00 EUR
delta_strokes    = 25,200 - 0 = 25,200
```

**Resultado:** OEE 77.42% (status "warning" si umbral warning = 80%). Se actualizan 25,200 golpes en el troquel. Si `strokes_since_sharpen` >= `sharpen_limit_strokes`, se emite evento `die.sharpen_needed`.

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `UQ_oee_shift_unique` | `telemetry.oee_shifts` | machine_id, shift_date, shift_number | UNIQUE NONCLUSTERED |
| `IX_oee_shifts_date` | `telemetry.oee_shifts` | machine_id, oee_pct, shift_date, company_id | NONCLUSTERED |
| `IX_oee_shifts_machine` | `telemetry.oee_shifts` | availability_pct, performance_pct, quality_pct, machine_id, shift_date | NONCLUSTERED |
| `PK_oee_shifts` | `telemetry.oee_shifts` | id | CLUSTERED |
| `IX_press_config_active` | `telemetry.press_configurations` | machine_id | NONCLUSTERED |
| `uq_dies_die_number` | `engineering.dies` | die_number | UNIQUE NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **13** | **Ingeniero de Procesos de Estampación** | Traduce la realidad física del golpe de prensa a parámetro digital OEE. Obsesión: trazabilidad de causa raíz. |
| 6 | Ingeniero PLC/SCADA | Provee los datos de golpes y tiempos en tiempo real |
| 7 | Especialista en Mantenimiento Predictivo | Consume las alertas de OEE bajo para activar mantenimiento |
| 20 | Especialista en IoT | Garantiza que los datos del aggregator lleguen sin pérdida |
