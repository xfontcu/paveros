# MC-15: Coste por Fase

> Motor Molecular del desglose de costes (mano de obra, máquina, consumibles, subcontratación) por fase de fabricación.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Coste por Fase |
| **Objeto SQL** | `maintenance.v_phase_cost_summary` (Vista) |
| **Schema** | `maintenance` |
| **Propósito** | Proporcionar una vista completa del coste desglosado de cada fase de fabricación de componentes de troquel: mano de obra, máquina, consumibles, subcontratación, con comparativa estimado vs real y tarifa efectiva de máquina. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `maintenance.of_component_phases` | id, of_component_id, phase_type_id, sequence_order, status, estimated_minutes, actual_minutes, machine_id, labor_cost_eur, machine_cost_eur, consumables_cost_eur, total_cost_eur, estimated_cost_eur, is_subcontracted, subcontract_cost, started_at, completed_at, is_active | Fase de fabricación |
| `maintenance.of_components` | id, of_id, component_def_id, company_id, is_active | Componente de la OF |
| `engineering.die_components` | id, position_code, revision_code, component_category | Definición del componente |
| `master.manufacturing_phase_types` | id, code, name, can_overlap, machine_time_pct, machine_rate_eur_hour | Tipo de fase y tarifa por defecto |
| `master.machines` | id, asset_code, name, machine_category, machine_rate_eur_hour, is_active | Máquina y tarifa |
| `maintenance.phase_time_logs` | of_component_phase_id, operator_id, labor_cost_eur, is_active | Coste mano de obra por sesión |
| `maintenance.phase_consumables` | of_component_phase_id, total_cost_eur, is_active | Coste de consumibles |
| `box00_adn.staff` | id, first_name, last_name | Nombre del operario |

---

## 3. FÓRMULA MOLECULAR

### Tarifa efectiva de máquina (cascada de prioridad)
```
machine_rate_effective = COALESCE(
    NULLIF(m.machine_rate_eur_hour, 0),    ← 1. Tarifa de la máquina específica
    pt.machine_rate_eur_hour                ← 2. Tarifa por defecto del tipo de fase
)
```

### Coste mano de obra registrado (suma de logs)
```
labor_cost_logged_eur = SUM(ptl.labor_cost_eur)
    WHERE ptl.of_component_phase_id = ocp.id AND ptl.is_active = 1
```

### Coste consumibles registrado
```
consumables_logged_eur = SUM(pc.total_cost_eur)
    WHERE pc.of_component_phase_id = ocp.id AND pc.is_active = 1
```

### Sesiones activas (operarios trabajando ahora)
```
sesiones_activas = COUNT(*)
    WHERE ptl.of_component_phase_id = ocp.id
      AND ptl.ended_at IS NULL AND ptl.is_active = 1
```

### Operadores (lista de nombres únicos)
```
operadores = STRING_AGG(DISTINCT first_name + ' ' + last_name, ', ')
    -- Implementado con STUFF + FOR XML PATH para compatibilidad
```

### Campos directos de la fase
- `labor_cost_eur`: Coste MO acumulado en la fase
- `machine_cost_eur`: Coste máquina acumulado
- `consumables_cost_eur`: Coste consumibles acumulado
- `total_cost_eur`: Suma de los tres anteriores
- `subcontract_cost`: Coste si la fase está subcontratada

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripción |
|-------|----------|--------|-------|-------------|
| `machine_rate_effective` | DECIMAL(18,4) | EUR/h | 0 – ∞ | Tarifa hora máquina (cascada) |
| `machine_rate_from_machine` | DECIMAL(18,4) | EUR/h | 0 – ∞ | Tarifa directa de la máquina |
| `machine_rate_from_phase_type` | DECIMAL(18,4) | EUR/h | 0 – ∞ | Tarifa por defecto del tipo de fase |
| `labor_cost_logged_eur` | DECIMAL(18,4) | EUR | 0 – ∞ | MO registrada en time_logs |
| `consumables_logged_eur` | DECIMAL(18,4) | EUR | 0 – ∞ | Consumibles registrados |
| `sesiones_activas` | INT | sesiones | 0 – ∞ | Operarios trabajando ahora |
| `operadores` | NVARCHAR(MAX) | texto | — | Lista de nombres |
| `total_cost_eur` | DECIMAL(18,4) | EUR | 0 – ∞ | Coste total acumulado |
| `estimated_cost_eur` | DECIMAL(18,4) | EUR | 0 – ∞ | Coste estimado MTM |

---

## 5. JOINS Y RELACIONES

```
maintenance.of_component_phases ocp
    ├── JOIN maintenance.of_components oc
    │       ON oc.id = ocp.of_component_id
    ├── JOIN engineering.die_components dc
    │       ON dc.id = oc.component_def_id
    ├── JOIN master.manufacturing_phase_types pt
    │       ON pt.id = ocp.phase_type_id
    ├── LEFT JOIN master.machines m
    │       ON m.id = ocp.machine_id AND m.is_active = 1
    ├── (Subconsulta correlacionada) maintenance.phase_time_logs ptl
    │       ON ptl.of_component_phase_id = ocp.id → labor_cost_logged_eur
    ├── (Subconsulta correlacionada) maintenance.phase_time_logs ptl
    │       ON ptl.of_component_phase_id = ocp.id → sesiones_activas
    ├── (Subconsulta correlacionada) maintenance.phase_consumables pc
    │       ON pc.of_component_phase_id = ocp.id → consumables_logged_eur
    └── (STUFF + FOR XML PATH) maintenance.phase_time_logs + box00_adn.staff
            → operadores (nombres)

Filtro: ocp.is_active = 1 AND oc.is_active = 1
```

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| (ninguno directo en la vista) | — | — |

Triggers que protegen datos fuente:
| Trigger | Tabla | Función |
|---------|-------|---------|
| `TR_manufacturing_orders_auto_number` | `maintenance.manufacturing_orders` | Auto-numeración OF |
| `TR_sharpening_reset_strokes` | `maintenance.sharpening_records` | Resetea contadores al afilar |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-15 ← MC-14 | Consume | Los tiempos reales vs estimados alimentan el cálculo de costes |
| MC-15 ← MC-21 | Indirecta | Las medias históricas informan estimated_minutes |
| MC-15 → MC-18 | Alimenta | Los costes por fase se agregan en inversión total del troquel |
| MC-15 → Frontend | Alimenta | Tabla de costes en ManufacturingOrderDetail |
| MC-15 → Controlling | Alimenta | Datos de contabilidad analítica por centro de coste |

---

## 8. EJEMPLO NUMÉRICO

**Fase: Electroerosión por hilo (WEDM) del componente P03-B del troquel M-2024-045**
```
phase_code           = WEDM
phase_name           = Electroerosión por hilo
estimated_minutes    = 420 min (7h)
actual_minutes       = 485 min (8h 5min)
machine_id           = Máquina WEDM-02 (Sodick VL600QH)
machine_rate_machine = 65.00 EUR/h
machine_rate_phase   = 55.00 EUR/h
machine_rate_effective = 65.00 EUR/h (prioridad: máquina)
is_subcontracted     = 0
```

**Costes registrados:**
```
labor_cost_eur       = 156.00 EUR (2 operarios × 4h × 19.50 EUR/h)
machine_cost_eur     = 485/60 × 65.00 = 525.42 EUR
consumables_cost_eur = 28.50 EUR (hilo + dieléctrico)
total_cost_eur       = 156.00 + 525.42 + 28.50 = 709.92 EUR
estimated_cost_eur   = 420/60 × 65.00 + 420/60 × 19.50 = 455.00 + 136.50 = 591.50 EUR

Sobrecoste           = 709.92 - 591.50 = 118.42 EUR (+20.0%)
```

**Ejemplo subcontratación:**
```
phase_code           = NITRU
is_subcontracted     = 1
subcontract_cost     = 1,250.00 EUR
labor_cost_eur       = 0.00
machine_cost_eur     = 0.00
total_cost_eur       = 1,250.00 EUR
```

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `IX_ocp_component_sequence` | `maintenance.of_component_phases` | phase_type_id, machine_id, status, actual_minutes, total_cost_eur, of_component_id, sequence_order | NONCLUSTERED |
| `NCSI_of_phases_cost` | `maintenance.of_component_phases` | labor_cost_eur, machine_cost_eur, consumables_cost_eur, total_cost_eur, estimated_cost_eur, estimated_minutes, actual_minutes (+ más) | COLUMNSTORE |
| `IX_ptl_active_operator` | `maintenance.phase_time_logs` | of_component_phase_id, started_at, duration_minutes, operator_id, ended_at | NONCLUSTERED |
| `NCSI_phase_time_logs_analytics` | `maintenance.phase_time_logs` | (7 columnas) | COLUMNSTORE |
| `IX_ocp_machine_id` | `maintenance.of_component_phases` | machine_id | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **21** | **Analista Financiero (ROI y Viabilidad)** | Monitoriza que la inversión se traduzca en reducción real de costes. Obsesión: desperdicio de recursos. |
| 35 | Experto MTM | Provee los tiempos estándar para el coste estimado |
| 26 | Experto en Mecanización | Valida las tarifas de máquina por tipo de operación |
| 30 | Experto Organizador Industrial | Optimiza la asignación de recursos para minimizar costes |
