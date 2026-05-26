# MC-21: Media de Tiempos por Fase

> Motor Molecular de las estadísticas históricas de tiempos de ejecución por tipo de fase y componente.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Media de Tiempos por Fase |
| **Objeto SQL** | `engineering.vw_component_phase_averages` (Vista) |
| **Schema** | `engineering` |
| **Propósito** | Calcular la media, mínimo y máximo de tiempos reales de ejecución para cada combinación de componente + tipo de fase, basándose únicamente en fases completadas con datos reales. Alimenta la estimación de tiempos MTM y la detección de desviaciones. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `maintenance.of_component_phases` | of_component_id, phase_type_id, status, actual_minutes, is_active | Fases completadas con tiempo real |
| `maintenance.of_components` | id, component_def_id | Vínculo fase → componente definido |
| `master.manufacturing_phase_types` | id, code, name | Identificación del tipo de fase |

---

## 3. FÓRMULA MOLECULAR

### Media de tiempo real
```
avg_minutes = AVG(ocp.actual_minutes)
    WHERE ocp.status = 'completed'
      AND ocp.actual_minutes IS NOT NULL
      AND ocp.is_active = 1
    GROUP BY oc.component_def_id, ocp.phase_type_id
```

### Mínimo de tiempo real
```
min_minutes = MIN(ocp.actual_minutes)
    (mismos filtros)
```

### Máximo de tiempo real
```
max_minutes = MAX(ocp.actual_minutes)
    (mismos filtros)
```

### Conteo de observaciones
```
completed_count = COUNT(*)
    (mismas condiciones — solo fases completadas con actual_minutes)
```

### Agrupación clave
```
GROUP BY oc.component_def_id, ocp.phase_type_id, pt.code, pt.name
```

Esto significa: para cada **definición de componente** (no instancia) y cada **tipo de fase**, se calcula la estadística agregada de todos los históricos.

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripción |
|-------|----------|--------|-------|-------------|
| `component_def_id` | UNIQUEIDENTIFIER | FK | — | Componente definido en el genoma |
| `phase_type_id` | UNIQUEIDENTIFIER | FK | — | Tipo de fase de fabricación |
| `phase_code` | VARCHAR | código | — | Código corto (ej: RECT_PLANO, WEDM) |
| `phase_name` | NVARCHAR | texto | — | Nombre legible de la fase |
| `completed_count` | INT | observaciones | 1 – ∞ | Número de fases completadas |
| `avg_minutes` | INT | minutos | 0 – ∞ | Media aritmética del tiempo real |
| `min_minutes` | INT | minutos | 0 – ∞ | Mínimo registrado |
| `max_minutes` | INT | minutos | 0 – ∞ | Máximo registrado |

---

## 5. JOINS Y RELACIONES

```
maintenance.of_component_phases ocp
    ├── JOIN maintenance.of_components oc
    │       ON oc.id = ocp.of_component_id
    └── JOIN master.manufacturing_phase_types pt
            ON pt.id = ocp.phase_type_id

Filtros:
    ocp.status = 'completed'
    AND ocp.actual_minutes IS NOT NULL
    AND ocp.is_active = 1

Agrupación:
    GROUP BY oc.component_def_id, ocp.phase_type_id, pt.code, pt.name
```

**Nota:** La vista NO hace JOIN con `engineering.die_components` ni `engineering.dies`. La relación con el troquel se hace en las vistas consumidoras usando `component_def_id`.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| (ninguno directo) | — | Esta vista es de solo lectura sobre datos ya consolidados |

Triggers que protegen datos fuente:
| Trigger | Tabla | Función |
|---------|-------|---------|
| `TR_lifecycle_append_only_update` | `maintenance.component_lifecycle_log` | Protege integridad del ciclo de vida |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-21 → MC-14 | Alimenta | La media histórica informa el `estimated_minutes` para análisis de desviación |
| MC-21 → MC-15 | Alimenta | Los tiempos medios impactan en el `estimated_cost_eur` |
| MC-21 → Templates | Alimenta | Las plantillas de fabricación (migración 34) usan medias históricas |
| MC-21 ← of_component_phases | Requiere | Solo consume fases completadas con datos reales |
| MC-21 → Frontend | Alimenta | Indicadores de referencia en la planificación de fabricación |

---

## 8. EJEMPLO NUMÉRICO

**Componente: Punzón tipo P01 (component_def_id: xxx)**

**Histórico de 8 fabricaciones completadas del mismo tipo de componente:**

| OF | Fase RECT_PLANO (min) | Fase WEDM (min) | Fase NITRU (min) |
|----|-----------------------|------------------|------------------|
| OF-001 | 175 | 410 | 1440 |
| OF-002 | 180 | 425 | 1440 |
| OF-003 | 165 | 395 | 1440 |
| OF-004 | 190 | 440 | 1440 |
| OF-005 | 170 | 420 | 1440 |
| OF-006 | 185 | 430 | 1440 |
| OF-007 | 160 | 400 | 1440 |
| OF-008 | 195 | 415 | 1440 |

**Resultado para component_def = P01, phase_type = RECT_PLANO:**
```
completed_count = 8
avg_minutes     = (175+180+165+190+170+185+160+195) / 8 = 177.5 → 177 (INT)
min_minutes     = 160
max_minutes     = 195
```

**Resultado para component_def = P01, phase_type = WEDM:**
```
completed_count = 8
avg_minutes     = (410+425+395+440+420+430+400+415) / 8 = 416.9 → 416 (INT)
min_minutes     = 395
max_minutes     = 440
```

**Resultado para component_def = P01, phase_type = NITRU:**
```
completed_count = 8
avg_minutes     = 1440 (todas iguales — subcontratación con tiempo estándar)
min_minutes     = 1440
max_minutes     = 1440
```

**Uso:** Cuando se crea una nueva OF para un componente P01, el sistema sugiere:
- RECT_PLANO: 177 min estimados (rango 160-195)
- WEDM: 416 min estimados (rango 395-440)
- NITRU: 1440 min estimados (sin variación)

La desviación (MC-14) comparará el tiempo real contra estos 177, 416, 1440 minutos.

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `IX_ocp_component_sequence` | `maintenance.of_component_phases` | phase_type_id, machine_id, status, actual_minutes, total_cost_eur, of_component_id, sequence_order | NONCLUSTERED |
| `NCSI_of_phases_cost` | `maintenance.of_component_phases` | (11 columnas incluidas actual_minutes, estimated_minutes) | COLUMNSTORE |
| `IX_of_phases_component` | `maintenance.of_component_phases` | of_component_id | NONCLUSTERED |
| `IX_of_component_phases_phase_type_id` | `maintenance.of_component_phases` | phase_type_id | NONCLUSTERED |
| `IX_of_components_component_def_id` | `maintenance.of_components` | component_def_id | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **35** | **Experto en Mejora Continua y MTM** | La media de tiempos es la base del estándar MTM. Obsesión: economía de movimientos. |
| 30 | Experto Organizador Industrial | Usa las medias para planificación de capacidad |
| 2 | Científico de Datos | Detecta tendencias y anomalías en las series temporales |
| 13 | Ingeniero de Procesos | Valida que las medias reflejen condiciones reales del taller |
