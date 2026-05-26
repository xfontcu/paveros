# MC-13: Pre-Production Gate (GO / NO-GO)

> Motor Molecular de la validación pre-producción de órdenes de fabricación.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Pre-Production Gate |
| **Objeto SQL** | `maintenance.v_preproduction_readiness` (Vista) |
| **Schema** | `maintenance` |
| **Propósito** | Evaluar automáticamente si una orden de fabricación (OF) tiene las condiciones necesarias para iniciar producción: troquel operativo, máquina disponible, calibración vigente, mantenimiento al día. Resultado binario: GO o NO-GO. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `maintenance.manufacturing_orders` | id, of_number, company_id, status, die_id, is_active | Orden de fabricación a evaluar |
| `engineering.dies` | id, die_number, status, current_strokes, strokes_since_sharpen, sharpen_limit_strokes, next_maintenance_due, is_active | Estado del troquel |
| `maintenance.of_component_phases` | of_component_id, machine_id, is_active | Fases con máquina asignada |
| `maintenance.of_components` | id, of_id, is_active | Componentes de la OF |
| `master.machines` | id, asset_code, name, status, total_hours_operated, maintenance_interval_hours, next_maintenance_date, calibration_required, next_calibration_date | Estado de la máquina |

---

## 3. FÓRMULA MOLECULAR

### Checks del troquel (3 verificaciones)

#### Check 1: Troquel no operativo (BLOCKER)
```sql
die_not_operative = CASE
    WHEN d.id IS NULL THEN NULL
    WHEN d.status NOT IN ('production', 'commissioning') THEN 1
    ELSE 0
END
```

#### Check 2: Afilado necesario (WARNING)
```sql
die_sharpen_needed = CASE
    WHEN sharpen_limit_strokes IS NOT NULL
     AND strokes_since_sharpen >= sharpen_limit_strokes
    THEN 1 ELSE 0
END
```

#### Check 3: Mantenimiento vencido del troquel (WARNING)
```sql
die_maintenance_overdue = CASE
    WHEN next_maintenance_due IS NOT NULL
     AND next_maintenance_due < CAST(SYSDATETIME() AS DATE)
    THEN 1 ELSE 0
END
```

### Checks de la máquina (4 verificaciones)

#### Check 4: Máquina no disponible (BLOCKER)
```sql
machine_not_available = CASE
    WHEN m.id IS NULL THEN NULL
    WHEN m.status <> 'available' THEN 1
    ELSE 0
END
```

#### Check 5: Calibración expirada (BLOCKER)
```sql
machine_calibration_expired = CASE
    WHEN calibration_required = 1
     AND next_calibration_date IS NOT NULL
     AND next_calibration_date < CAST(SYSDATETIME() AS DATE)
    THEN 1 ELSE 0
END
```

#### Check 6: MTBF excedido (WARNING)
```sql
machine_mtbf_exceeded = CASE
    WHEN maintenance_interval_hours IS NOT NULL
     AND total_hours_operated >= maintenance_interval_hours
    THEN 1 ELSE 0
END
```

#### Check 7: Mantenimiento vencido de máquina (WARNING)
```sql
machine_maintenance_overdue = CASE
    WHEN next_maintenance_date IS NOT NULL
     AND next_maintenance_date < CAST(SYSDATETIME() AS DATE)
    THEN 1 ELSE 0
END
```

### Decisión final: gate_result
```
gate_result = CASE
    WHEN die_not_operative = 1
      OR machine_not_available = 1
      OR machine_calibration_expired = 1
    THEN 'NO-GO'
    ELSE 'GO'
END
```

**Regla:** Cualquier BLOCKER = NO-GO. Los WARNINGs no bloquean pero se muestran.

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo | Unidad | Rango | Severidad |
|-------|------|--------|-------|-----------|
| `die_not_operative` | INT | flag | 0, 1, NULL | BLOCKER |
| `die_sharpen_needed` | INT | flag | 0, 1 | WARNING |
| `die_maintenance_overdue` | INT | flag | 0, 1 | WARNING |
| `machine_not_available` | INT | flag | 0, 1, NULL | BLOCKER |
| `machine_calibration_expired` | INT | flag | 0, 1 | BLOCKER |
| `machine_mtbf_exceeded` | INT | flag | 0, 1 | WARNING |
| `machine_maintenance_overdue` | INT | flag | 0, 1 | WARNING |
| `gate_result` | VARCHAR(5) | enum | 'GO', 'NO-GO' | DECISIÓN |

---

## 5. JOINS Y RELACIONES

```
maintenance.manufacturing_orders mo
    ├── LEFT JOIN engineering.dies d
    │       ON d.id = mo.die_id AND d.is_active = 1
    └── OUTER APPLY (
            SELECT TOP 1 m.*
            FROM maintenance.of_component_phases ocp
            JOIN maintenance.of_components oc ON oc.id = ocp.of_component_id
            JOIN master.machines m ON m.id = ocp.machine_id
            WHERE oc.of_id = mo.id
              AND oc.is_active = 1
              AND ocp.is_active = 1
              AND ocp.machine_id IS NOT NULL
        ) m_first

Filtro: mo.is_active = 1
        AND mo.status IN ('draft', 'active', 'paused')
```

**OUTER APPLY:** Busca la primera máquina asignada en las fases de la OF. Se usa OUTER APPLY en lugar de LEFT JOIN porque necesita TOP 1 correlacionado.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `TR_manufacturing_orders_auto_number` | `maintenance.manufacturing_orders` | Auto-genera número OF secuencial |
| `TR_mfg_orders_object_index` | `maintenance.manufacturing_orders` | Registra la OF en el Object Index del Nexus |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-13 → MC-12 | Alimenta | El gate GO permite iniciar la orden de producción |
| MC-13 ← MC-16 | Consume | Estado MTBF del troquel para check de afilado |
| MC-13 ← master.machines | Requiere | Estado actualizado de la máquina |
| MC-13 → Frontend | Alimenta | Modal Pre-Production Gate GO/NO-GO |
| MC-13 → nexus.event_bus | Indirecta | Un NO-GO puede disparar evento de escalación |

---

## 8. EJEMPLO NUMÉRICO

**OF-2026-0412:**
```
die_id       = M-2024-045
die_status   = 'production'          → die_not_operative = 0
strokes_since_sharpen = 980,000
sharpen_limit_strokes = 1,200,000    → die_sharpen_needed = 0
next_maintenance_due  = 2026-04-01   → die_maintenance_overdue = 0

machine_id   = PE-003
machine_status = 'available'         → machine_not_available = 0
calibration_required = 1
next_calibration_date = 2026-02-28   → machine_calibration_expired = 1 (¡BLOCKER!)
total_hours_operated = 8,500
maintenance_interval_hours = 10,000  → machine_mtbf_exceeded = 0
next_maintenance_date = 2026-04-15   → machine_maintenance_overdue = 0
```

**Resultado:**
```
gate_result = 'NO-GO'
Razón: machine_calibration_expired = 1 (calibración vencida el 28/02/2026)
Acción: Calibrar máquina PE-003 antes de producir.
```

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `pk_manufacturing_orders` | `maintenance.manufacturing_orders` | id | CLUSTERED |
| `IX_manufacturing_orders_status` | `maintenance.manufacturing_orders` | of_number, die_id, priority, status, created_at | NONCLUSTERED |
| `ix_mfg_orders_die_id` | `maintenance.manufacturing_orders` | die_id | NONCLUSTERED |
| `ix_mfg_orders_press_line_id` | `maintenance.manufacturing_orders` | press_line_id | NONCLUSTERED |
| `IX_ocp_machine_id` | `maintenance.of_component_phases` | machine_id | NONCLUSTERED |
| `IX_of_phases_component` | `maintenance.of_component_phases` | of_component_id | NONCLUSTERED |
| `ix_dies_status` | `engineering.dies` | status | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **7** | **Especialista en Mantenimiento Predictivo** | Valida que máquina y troquel estén en condiciones reales de producir. Obsesión: integridad de señales. |
| 8 | Consultor de Calidad IATF | Exige calibración vigente como requisito normativo |
| 13 | Ingeniero de Procesos | Define qué estados del troquel son aceptables para producir |
| 25 | Experto en Diseño de Troqueles | Establece los límites de afilado y mantenimiento |
