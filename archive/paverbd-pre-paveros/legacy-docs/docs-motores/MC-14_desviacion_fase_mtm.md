# MC-14: Desviación Fase vs MTM

> Motor Molecular del análisis de desviación entre tiempos reales y estimados (MTM) por fase de fabricación.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Desviación Fase vs MTM |
| **Objeto SQL** | Lógica aplicada en `maintenance.of_component_phases` + `maintenance.phase_time_logs` |
| **Schema** | `maintenance` |
| **Propósito** | Comparar el tiempo real de ejecución de cada fase con el tiempo estimado MTM, clasificar la desviación (BAJO/OK/RETRASO/CRITICO) y calcular el coste estimado basado en el CHR (Coste Hora Real) del operario. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `maintenance.of_component_phases` | id, of_component_id, phase_type_id, sequence_order, status, estimated_minutes, actual_minutes, machine_id, started_at, completed_at, estimated_cost_eur, is_active | Fase de fabricación |
| `maintenance.of_components` | id, of_id, component_def_id, is_active | Componente de la OF |
| `engineering.die_components` | id, die_id, position_code, revision_code, component_category | Definición del componente |
| `engineering.dies` | id, die_number | Troquel padre |
| `master.manufacturing_phase_types` | id, code, name | Tipo de fase (fresado, rectificado, etc.) |
| `maintenance.phase_time_logs` | id, of_component_phase_id, operator_id, started_at, ended_at, duration_minutes, chr_snapshot_eur_hour, labor_cost_eur, is_active | Registro de tiempos por operario |
| `box00_adn.staff` | id, first_name, last_name | Operario ejecutor |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: Desviación absoluta (minutos)
```
deviation_min = actual_minutes - estimated_minutes
```

### Paso 2: Desviación porcentual
```
                     (actual_minutes - estimated_minutes)
deviation_pct = ────────────────────────────────────────── × 100
                          estimated_minutes

Condición: estimated_minutes > 0
```

### Paso 3: Clasificación de estado
```
status = CASE
    WHEN deviation_pct < -5    THEN 'BAJO'       ← Terminó mucho antes (investigar)
    WHEN deviation_pct <= 15   THEN 'OK'          ← Dentro de tolerancia MTM
    WHEN deviation_pct <= 35   THEN 'RETRASO'     ← Retraso moderado
    WHEN deviation_pct > 35    THEN 'CRITICO'     ← Retraso severo (alarma)
END
```

### Paso 4: Coste estimado de la fase
```
                       estimated_minutes
estimated_cost_eur = ──────────────────── × chr_snapshot_eur_hour
                            60
```

### Paso 5: Coste real acumulado
```
labor_cost_real = SUM(phase_time_logs.labor_cost_eur)
    WHERE of_component_phase_id = fase.id AND is_active = 1

Donde cada log calcula:
    labor_cost_eur = duration_minutes / 60 × chr_snapshot_eur_hour
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo | Unidad | Rango | Descripción |
|-------|------|--------|-------|-------------|
| `deviation_min` | INT | minutos | -∞ a +∞ | Desviación absoluta real-estimado |
| `deviation_pct` | DECIMAL | % | -100 a +∞ | Desviación porcentual |
| `status` | VARCHAR | enum | BAJO, OK, RETRASO, CRITICO | Clasificación semáforo |
| `estimated_cost_eur` | DECIMAL(18,4) | EUR | 0 – ∞ | Coste basado en tiempo MTM |
| `labor_cost_real` | DECIMAL(18,4) | EUR | 0 – ∞ | Coste real acumulado de mano de obra |

---

## 5. JOINS Y RELACIONES

```
maintenance.of_component_phases ocp
    ├── JOIN maintenance.of_components oc
    │       ON oc.id = ocp.of_component_id
    ├── JOIN engineering.die_components dc
    │       ON dc.id = oc.component_def_id
    ├── JOIN engineering.dies d
    │       ON d.id = dc.die_id
    ├── JOIN master.manufacturing_phase_types pt
    │       ON pt.id = ocp.phase_type_id
    └── LEFT JOIN maintenance.phase_time_logs ptl
            ON ptl.of_component_phase_id = ocp.id
            AND ptl.is_active = 1
        └── LEFT JOIN box00_adn.staff s
                ON s.id = ptl.operator_id
```

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| (ninguno directo) | — | La desviación se calcula on-read, no hay trigger específico |

Los triggers que protegen los datos fuente:
| Trigger | Tabla | Función |
|---------|-------|---------|
| `TR_lifecycle_append_only_update` | `maintenance.component_lifecycle_log` | Protección de trazabilidad |
| `TR_lifecycle_hash_on_insert` | `maintenance.component_lifecycle_log` | Integridad hash |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-14 ← MC-21 | Consume | La media de tiempos históricos define el `estimated_minutes` |
| MC-14 → MC-15 | Alimenta | La desviación impacta en el análisis de coste por fase |
| MC-14 ← MTM seeds | Requiere | Las 54 fases MTM (migración 23) definen los tiempos estándar |
| MC-14 → Frontend | Alimenta | ManufacturingOrderDetail > sección Quality Flags |
| MC-14 → quality_flags | Emite | `cost_overrun` flag si desviación > 15% warning, > 30% critical |

---

## 8. EJEMPLO NUMÉRICO

**Fase: Rectificado plano del componente P01-A del troquel M-2024-045**
```
phase_code       = RECT_PLANO
estimated_minutes = 180 min (MTM estándar)
actual_minutes    = 225 min (real medido)
chr_snapshot      = 32.50 EUR/h (operario: Juan Pérez)
```

**Cálculo:**
```
deviation_min = 225 - 180 = +45 min
deviation_pct = (225 - 180) / 180 × 100 = 25.00%
status        = 'RETRASO' (25% está entre 15% y 35%)

estimated_cost = 180 / 60 × 32.50 = 97.50 EUR
labor_cost_real = 225 / 60 × 32.50 = 121.88 EUR

Sobrecoste = 121.88 - 97.50 = 24.38 EUR (+25%)
```

**Otro ejemplo — fase rápida:**
```
estimated_minutes = 60 min
actual_minutes    = 50 min
deviation_pct     = (50 - 60) / 60 × 100 = -16.67%
status            = 'BAJO' (< -5%, investigar si se saltó un paso)
```

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `IX_ocp_component_sequence` | `maintenance.of_component_phases` | phase_type_id, machine_id, status, actual_minutes, total_cost_eur, of_component_id, sequence_order | NONCLUSTERED |
| `NCSI_of_phases_cost` | `maintenance.of_component_phases` | (11 columnas incluidas estimated_minutes, actual_minutes) | COLUMNSTORE |
| `IX_ptl_active_operator` | `maintenance.phase_time_logs` | of_component_phase_id, started_at, duration_minutes, operator_id, ended_at | NONCLUSTERED |
| `NCSI_phase_time_logs_analytics` | `maintenance.phase_time_logs` | (7 columnas analytics) | COLUMNSTORE |
| `ix_die_components_die_id` | `engineering.die_components` | die_id | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **35** | **Experto en Mejora Continua y MTM** | Optimiza cada movimiento con medición científica de tiempos. Obsesión: economía de movimientos. |
| 30 | Experto Organizador Industrial | Detecta cuellos de botella por desviaciones MTM |
| 21 | Analista Financiero | Monitoriza sobrecostes por fase para ROI |
| 13 | Ingeniero de Procesos | Valida que los estándares MTM reflejen realidad del taller |
