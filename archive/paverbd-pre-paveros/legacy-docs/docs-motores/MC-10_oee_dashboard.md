# MC-10: OEE Dashboard

> Motor Molecular de la vista de monitorización OEE en tiempo real para todas las prensas.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | OEE Dashboard |
| **Objeto SQL** | `telemetry.v_oee_dashboard` (Vista) |
| **Schema** | `telemetry` |
| **Propósito** | Proporcionar una vista unificada del estado OEE de cada turno de cada prensa, con semáforo de alertas (ok/warning/critical/emergency), detección de necesidad de afilado del troquel y coste de máquina por turno. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `telemetry.oee_shifts` | machine_id, shift_date, shift_number, total_strokes, uptime_minutes, downtime_minutes, oee_pct, availability_pct, performance_pct, quality_pct, total_parts_produced, scrap_parts, machine_cost_eur, die_id, data_input_type, recorded_at, is_active | Datos OEE por turno |
| `master.machines` | id, asset_code, name, company_id | Identificación de máquina |
| `engineering.dies` | id, die_number, strokes_since_sharpen, sharpen_limit_strokes | Estado desgaste troquel |
| `telemetry.press_configurations` | machine_id, oee_warning_pct, oee_critical_pct, oee_emergency_pct, is_active | Umbrales de alerta OEE |

---

## 3. FÓRMULA MOLECULAR

### Semáforo OEE (oee_status)
```sql
oee_status = CASE
    WHEN oee_pct IS NULL              THEN 'unknown'
    WHEN oee_pct < oee_emergency_pct  THEN 'emergency'
    WHEN oee_pct < oee_critical_pct   THEN 'critical'
    WHEN oee_pct < oee_warning_pct    THEN 'warning'
    ELSE 'ok'
END
```

**Umbrales por defecto:** emergency = 20%, critical = 40%, warning = 60%. Configurables por máquina en `press_configurations`.

### Detección de afilado necesario (die_sharpen_needed)
```sql
die_sharpen_needed = CASE
    WHEN sharpen_limit_strokes IS NOT NULL
     AND strokes_since_sharpen >= sharpen_limit_strokes
    THEN 1
    ELSE 0
END
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripción |
|-------|----------|--------|-------|-------------|
| `oee_status` | VARCHAR(9) | enum | 'unknown', 'emergency', 'critical', 'warning', 'ok' | Semáforo visual OEE |
| `die_sharpen_needed` | INT | flag | 0 o 1 | Indica si el troquel necesita afilado |
| `machine_name` | NVARCHAR | texto | — | Nombre legible de la máquina |
| `asset_code` | VARCHAR | texto | — | Código de activo |
| `die_number` | VARCHAR | texto | — | Número del troquel montado |

---

## 5. JOINS Y RELACIONES

```
telemetry.oee_shifts os
    ├── JOIN master.machines m
    │       ON m.id = os.machine_id
    ├── LEFT JOIN engineering.dies d
    │       ON d.id = os.die_id
    └── LEFT JOIN telemetry.press_configurations pc
            ON pc.machine_id = os.machine_id
            AND pc.is_active = 1

Filtro: os.is_active = 1
```

**Justificación de LEFT JOINs:**
- `engineering.dies`: Un turno puede no tener troquel asignado (prensa en mantenimiento).
- `press_configurations`: Una máquina puede no tener configuración activa (nueva o en setup).

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `trg_oee_shifts_append_only` | `telemetry.oee_shifts` | Impide borrado de registros OEE |
| `trg_oee_shifts_no_tamper` | `telemetry.oee_shifts` | Protege integridad de datos consolidados |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-10 ← MC-09 | Recibe | `sp_record_oee_shift` alimenta `oee_shifts` |
| MC-10 → Frontend | Alimenta | Panel de control OEE en tiempo real |
| MC-10 ← press_configurations | Requiere | Umbrales de alerta por máquina |
| MC-10 → MC-16 | Relaciona | `die_sharpen_needed` conecta con análisis MTBF |

---

## 8. EJEMPLO NUMÉRICO

**Registro en oee_shifts:**
- machine_id: Prensa PE-001 (asset_code: "PE-001", name: "Prensa Bruderer BSTA-510")
- shift_date: 2026-03-24, shift_number: 2
- oee_pct: 38.50%, availability: 85.00%, performance: 55.00%, quality: 82.30%
- die_id: M-2024-045 → strokes_since_sharpen: 1,250,000 / sharpen_limit: 1,200,000
- press_config: warning=60, critical=40, emergency=20

**Resultado:**
```
oee_status        = 'critical'    (38.50 < 40.00)
die_sharpen_needed = 1            (1,250,000 >= 1,200,000)
machine_cost_eur   = (dato directo del turno)
```

El dashboard muestra: prensa PE-001 en rojo (critical), icono de afilado activo.

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `UQ_oee_shift_unique` | `telemetry.oee_shifts` | machine_id, shift_date, shift_number | UNIQUE NONCLUSTERED |
| `IX_oee_shifts_date` | `telemetry.oee_shifts` | machine_id, oee_pct, shift_date, company_id | NONCLUSTERED |
| `IX_press_config_active` | `telemetry.press_configurations` | machine_id | NONCLUSTERED |
| `uq_dies_die_number` | `engineering.dies` | die_number | UNIQUE NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **11** | **Desarrollador Frontend (Visualización de Datos)** | Traduce los datos OEE en panel visual legible a 5 metros en planta. Obsesión: claridad y consistencia. |
| 13 | Ingeniero de Procesos de Estampación | Define los umbrales de alerta con significado físico real |
| 7 | Especialista en Mantenimiento Predictivo | Consume el semáforo para decisiones de intervención |
| 5 | Diseñador UI/UX | Diseña la ergonomía del dashboard para mínima carga cognitiva |
