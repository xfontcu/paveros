# MC-17: Ciclo de Vida del Componente

> Motor Molecular de la trazabilidad completa del ciclo de vida de cada instancia de componente de troquel.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Ciclo de Vida del Componente |
| **Objeto SQL** | `engineering.v_component_lifecycle` (Vista) |
| **Schema** | `engineering` |
| **Propósito** | Ofrecer una vista cronológica completa de cada instancia de componente: desde su fabricación, pasando por instalaciones, afilados, reemplazos, reparaciones, hasta su baja. Incluye golpes, longitud, operario, máquina y OT asociada a cada evento. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `engineering.component_instances` | id, component_def_id, barcode_id, manufacturing_batch, status, current_length_mm, regrind_count, total_strokes, is_active | Instancia física del componente |
| `engineering.die_components` | id, die_id, position_code, revision_code, smart_code_base, component_category, nominal_length_mm, minimum_safe_length_mm, max_regrind_cycles | Definición genómica del componente |
| `engineering.dies` | id, die_number, company_id | Troquel padre |
| `maintenance.component_lifecycle_log` | id, component_instance_id, event_type, die_id, work_order_id, strokes_at_event, strokes_since_last_event, length_at_event_mm, length_loss_mm, performed_by, event_notes, created_at | Eventos del ciclo de vida |
| `maintenance.work_orders` | id, wo_number, maintenance_type, machine_id | OT vinculada al evento |
| `box00_adn.staff` | id, first_name, last_name | Operario que ejecutó |
| `master.machines` | id, name | Máquina utilizada |
| `box00_adn.companies` | company_id, name | Empresa |

---

## 3. FÓRMULA MOLECULAR

Esta vista no calcula fórmulas complejas sino que **desnormaliza** y **enriquece** los eventos del ciclo de vida con contexto dimensional.

### Campos del genoma (die_components → instancia)
```
genoma_length      = dc.nominal_length_mm       ← Longitud nominal de diseño
genoma_min_length  = dc.minimum_safe_length_mm   ← Longitud mínima de seguridad
genoma_max_regrinds = dc.max_regrind_cycles      ← Ciclos máximos de reafilado
```

### Nombre del operario
```
operario = s.first_name + ' ' + s.last_name
```

### Desgaste implícito entre eventos
```
strokes_since_last_event = Golpes acumulados entre este evento y el anterior
length_loss_mm           = Pérdida de longitud en este evento (ej: por reafilado)
```

### Tipos de evento posibles
| event_type | Significado |
|------------|-------------|
| `manufactured` | Componente fabricado |
| `installed` | Instalado en troquel |
| `removed` | Retirado del troquel |
| `regrind` | Reafilado |
| `replaced` | Reemplazado por nueva instancia |
| `inspected` | Inspección dimensional |
| `repaired` | Reparación |
| `scrapped` | Dado de baja |

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripción |
|-------|----------|--------|-------|-------------|
| `instance_barcode` | VARCHAR | código | — | Código de barras único de la instancia |
| `instance_status` | VARCHAR | enum | active, inactive, scrapped | Estado actual |
| `instance_total_strokes` | BIGINT | golpes | 0 – ∞ | Golpes totales de esta instancia |
| `genoma_length` | DECIMAL | mm | > 0 | Longitud nominal de diseño |
| `genoma_min_length` | DECIMAL | mm | > 0 | Longitud mínima segura |
| `genoma_max_regrinds` | INT | ciclos | 0 – ∞ | Ciclos máximos de reafilado |
| `event_date` | DATETIME2 | timestamp | — | Fecha del evento |
| `strokes_at_event` | BIGINT | golpes | 0 – ∞ | Golpes acumulados al momento del evento |
| `strokes_since_last_event` | BIGINT | golpes | 0 – ∞ | Golpes entre eventos consecutivos |
| `length_at_event_mm` | DECIMAL | mm | > 0 | Longitud medida en el evento |
| `length_loss_mm` | DECIMAL | mm | ≥ 0 | Pérdida de longitud |
| `operario` | NVARCHAR | texto | — | Nombre completo del ejecutor |
| `ot_number` | VARCHAR | código | — | Número de OT asociada |
| `ot_type` | VARCHAR | enum | — | Tipo de mantenimiento de la OT |
| `machine_name` | NVARCHAR | texto | — | Máquina donde se ejecutó |

---

## 5. JOINS Y RELACIONES

```
engineering.component_instances ci
    ├── JOIN engineering.die_components dc
    │       ON dc.id = ci.component_def_id
    ├── JOIN engineering.dies d
    │       ON d.id = dc.die_id
    ├── JOIN box00_adn.companies comp
    │       ON comp.company_id = d.company_id
    ├── LEFT JOIN maintenance.component_lifecycle_log cl
    │       ON cl.component_instance_id = ci.id
    ├── LEFT JOIN maintenance.work_orders wo
    │       ON wo.id = cl.work_order_id
    ├── LEFT JOIN box00_adn.staff s
    │       ON s.id = cl.performed_by
    └── LEFT JOIN master.machines mach
            ON mach.id = wo.machine_id

Filtro: ci.is_active = 1
```

**Nota:** La vista devuelve una fila por evento. Un componente con 15 eventos de ciclo de vida generará 15 filas. Si no tiene eventos (LEFT JOIN), genera 1 fila con los campos de evento en NULL.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `TR_lifecycle_append_only_update` | `maintenance.component_lifecycle_log` | Solo permite INSERT y actualizaciones limitadas. No DELETE. |
| `TR_lifecycle_hash_on_insert` | `maintenance.component_lifecycle_log` | Calcula `integrity_hash` para cadena de bloques interna |
| `TR_lifecycle_no_delete` | `maintenance.component_lifecycle_log` | Prohíbe DELETE absoluto |
| `TR_instances_immutable_barcode` | `engineering.component_instances` | Protege inmutabilidad del barcode_id |
| `TR_instances_no_delete` | `engineering.component_instances` | Prohíbe DELETE de instancias |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-17 ← MC-16 | Relaciona | Los golpes del troquel impactan en strokes de cada componente |
| MC-17 → MC-20 | Alimenta | La trazabilidad del componente es parte de la trazabilidad del troquel |
| MC-17 ← work_orders | Requiere | Las OTs registran los eventos de mantenimiento |
| MC-17 → Frontend | Alimenta | Tab "Ciclo de Vida" en el detalle de componente |
| MC-17 → Auditoría IATF | Alimenta | Trazabilidad completa para auditorías de automoción |

---

## 8. EJEMPLO NUMÉRICO

**Componente: Punzón P01-A del troquel M-2024-045**
```
barcode_id          = PVR-P01A-2024045-001
manufacturing_batch = LOTE-2024-Q1-007
genoma_length       = 125.000 mm
genoma_min_length   = 118.000 mm
genoma_max_regrinds = 12
current_length_mm   = 121.850 mm
regrind_count       = 4
instance_total_strokes = 4,800,000
```

**Eventos cronológicos:**

| # | event_type | event_date | strokes_at | length_mm | loss_mm | operario | OT |
|---|-----------|------------|------------|-----------|---------|----------|-----|
| 1 | manufactured | 2024-01-15 | 0 | 125.000 | 0 | A. García | OT-FAB-0001 |
| 2 | installed | 2024-01-20 | 0 | 125.000 | 0 | J. López | — |
| 3 | regrind | 2024-04-10 | 1,200,000 | 124.200 | 0.800 | M. Ruiz | OT-MTO-0034 |
| 4 | regrind | 2024-07-15 | 2,400,000 | 123.450 | 0.750 | M. Ruiz | OT-MTO-0067 |
| 5 | regrind | 2024-10-20 | 3,600,000 | 122.650 | 0.800 | A. Sánchez | OT-MTO-0102 |
| 6 | regrind | 2025-01-25 | 4,800,000 | 121.850 | 0.800 | M. Ruiz | OT-MTO-0138 |

**Análisis:**
```
Vida restante en longitud = 121.850 - 118.000 = 3.850 mm
Pérdida media por afilado = (125.000 - 121.850) / 4 = 0.788 mm
Afilados restantes estimados = 3.850 / 0.788 ≈ 4.9 → 4 afilados más seguros
Afilados por genoma = 12 - 4 = 8 restantes → limitante = longitud (4 restantes)
```

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `pk_component_instances` | `engineering.component_instances` | id | CLUSTERED |
| `uq_component_instances_barcode` | `engineering.component_instances` | barcode_id | UNIQUE NONCLUSTERED |
| `ix_component_instances_def_id` | `engineering.component_instances` | component_def_id | NONCLUSTERED |
| `pk_component_lifecycle_log` | `maintenance.component_lifecycle_log` | id | CLUSTERED |
| `ix_lifecycle_instance_id` | `maintenance.component_lifecycle_log` | component_instance_id | NONCLUSTERED |
| `ix_lifecycle_event_type` | `maintenance.component_lifecycle_log` | event_type | NONCLUSTERED |
| `ix_lifecycle_temporal` | `maintenance.component_lifecycle_log` | event_type, die_id, created_at, component_instance_id | NONCLUSTERED |
| `NCSI_lifecycle_log_analytics` | `maintenance.component_lifecycle_log` | (7 columnas) | COLUMNSTORE |
| `ix_lifecycle_wo_id` | `maintenance.component_lifecycle_log` | work_order_id | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **25** | **Experto en Diseño de Troqueles** | Cada decisión de diseño queda documentada en el ciclo de vida. Obsesión: estandarización inteligente. |
| 8 | Consultor de Calidad IATF | Trazabilidad completa para auditorías de automoción |
| 7 | Especialista en Mantenimiento Predictivo | Los patrones de desgaste alimentan predicciones |
| 23 | Arquitecto de Continuidad Digital | Garantiza legibilidad del histórico en 50 años |
