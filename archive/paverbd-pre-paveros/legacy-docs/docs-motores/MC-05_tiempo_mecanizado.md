# MC-05 — Estimación Tiempo de Mecanizado

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Motor** | MC-05 |
| **Nombre** | Estimación Automática de Tiempo de Mecanizado |
| **Vista SQL** | `costing.v_machining_time_estimate` |
| **Schema** | `costing` |
| **Propósito** | Estimar minutos de mecanizado por operación (desbaste, acabado, EDM hilo, rectificado) usando geometría 3D del componente y tasas por material |
| **Consumidores** | Presupuestos de troqueles, planificación CNC, cotizaciones comerciales |
| **Nivel de sofisticación** | Alto — cruza análisis geométrico 3D con tasas de mecanizado por material/máquina |

---

## 2. TABLAS FUENTE

### 2.1 `engineering.part_analysis` (Análisis Geométrico 3D)
| Columna | Tipo | Unidad | Descripción |
|---------|------|--------|-------------|
| `id` | UNIQUEIDENTIFIER | — | PK |
| `die_id` | UNIQUEIDENTIFIER | — | FK a engineering.dies |
| `component_def_id` | UNIQUEIDENTIFIER | — | FK a engineering.die_components |
| `material_grade` | NVARCHAR | — | Grado de material (1.2379, 1.2344...) |
| `hardness_spec` | NVARCHAR | — | Dureza especificada (58-60 HRC) |
| `surface_treatment` | NVARCHAR | — | Tratamiento superficial |
| `bbox_x_mm` | DECIMAL | mm | Bounding box eje X |
| `bbox_y_mm` | DECIMAL | mm | Bounding box eje Y |
| `bbox_z_mm` | DECIMAL | mm | Bounding box eje Z (espesor) |
| `raw_volume_cm3` | DECIMAL | cm³ | Volumen bruto del bloque |
| `finished_volume_cm3` | DECIMAL | cm³ | Volumen pieza acabada |
| **`material_to_remove_cm3`** | DECIMAL | **cm³** | **Volumen a arrancar = raw - finished** |
| **`total_surface_area_cm2`** | DECIMAL | **cm²** | **Superficie total a acabar** |
| **`grinding_area_cm2`** | DECIMAL | **cm²** | **Superficie a rectificar** |
| **`wire_cut_perimeter_mm`** | DECIMAL | **mm** | **Perímetro de corte por hilo EDM** |
| **`wire_cut_thickness_mm`** | DECIMAL | **mm** | **Espesor de corte EDM** |
| `num_holes` | INT | — | Nº taladros |
| `num_pockets` | INT | — | Nº cajeras |
| `num_slots` | INT | — | Nº ranuras |
| `num_bosses` | INT | — | Nº resaltes |
| `num_complex_features` | INT | — | Nº features complejas |
| `source_type` | VARCHAR | — | Origen: 'geometry_service', 'manual', 'imported' |
| `is_active` | BIT | — | Filtro |

### 2.2 `engineering.die_components`
| Columna | Tipo | Descripción |
|---------|------|-------------|
| `id` | UNIQUEIDENTIFIER | PK |
| `position_code` | VARCHAR | Posición en troquel (D1, P1, M1...) |
| `component_category` | VARCHAR | Categoría: punch, die, stripper, guide... |

### 2.3 `engineering.dies`
| Columna | Tipo | Descripción |
|---------|------|-------------|
| `id` | UNIQUEIDENTIFIER | PK |
| `die_number` | VARCHAR | Número troquel (T-0001) |

### 2.4 `costing.machining_rate_factors` (4 instancias JOIN)
| Columna | Tipo | Descripción |
|---------|------|-------------|
| `operation_type` | VARCHAR | Tipo: 'desbaste', 'acabado', 'edm_hilo', 'rectificado' |
| `material_group` | VARCHAR | Grupo material: 'acero_herramienta' |
| `machine_type` | VARCHAR | Tipo máquina: 'cnc_3ejes', 'edm_hilo', 'rectificadora' |
| **`setup_time_minutes`** | DECIMAL | **Tiempo de preparación (fijo por operación)** |
| **`rate_per_unit`** | DECIMAL | **Tasa: min/cm³ (desbaste), min/cm² (acabado/rectificado), min/mm·mm (EDM)** |
| `is_active` | BIT | Filtro |

---

## 3. FÓRMULA MOLECULAR

### 3.1 Estimación Desbaste (CNC)
```
est_desbaste_min = setup_desbaste + (material_to_remove_cm3 × rate_desbaste)
```
- **Unidad rate**: min/cm³
- **Input**: volumen de material a arrancar (cm³)
- **Típico**: setup=30min, rate=8 min/cm³

### 3.2 Estimación Acabado (CNC)
```
est_acabado_min = setup_acabado + (total_surface_area_cm2 × rate_acabado)
```
- **Unidad rate**: min/cm²
- **Input**: superficie total a acabar (cm²)
- **Típico**: setup=20min, rate=2 min/cm²

### 3.3 Estimación EDM Hilo
```
                                    wire_cut_perimeter_mm × wire_cut_thickness_mm
est_edm_hilo_min = setup_edm + ─────────────────────────────────────────────── × rate_edm
                                                    100
```
- **Unidad rate**: min por (mm × mm / 100) = min por mm² de sección de corte
- **Input**: perímetro (mm) × espesor (mm) normalizado a cm²
- **Solo se calcula si** `wire_cut_perimeter_mm > 0`
- **Fallback espesor**: si `wire_cut_thickness_mm` es NULL, usa `bbox_z_mm`
- **Típico**: setup=45min, rate=0.8 min/mm²_norm

### 3.4 Estimación Rectificado
```
est_rectificado_min = setup_rectificado + (grinding_area_cm2 × rate_rectificado)
```
- **Unidad rate**: min/cm²
- **Input**: superficie a rectificar (cm²)
- **Típico**: setup=15min, rate=1.5 min/cm²

### 3.5 TOTAL ESTIMADO (fórmula final)
```
est_total_min = est_desbaste_min + est_acabado_min + est_edm_hilo_min + est_rectificado_min
```

**SQL exacto:**
```sql
ISNULL(mrf_d.setup_time_minutes, 0) + ISNULL(pa.material_to_remove_cm3 * mrf_d.rate_per_unit, 0)
+ ISNULL(mrf_a.setup_time_minutes, 0) + ISNULL(pa.total_surface_area_cm2 * mrf_a.rate_per_unit, 0)
+ CASE WHEN pa.wire_cut_perimeter_mm > 0 THEN
    ISNULL(mrf_w.setup_time_minutes, 0)
    + (pa.wire_cut_perimeter_mm * ISNULL(pa.wire_cut_thickness_mm, pa.bbox_z_mm) / 100.0)
      * ISNULL(mrf_w.rate_per_unit, 0)
  ELSE 0 END
+ ISNULL(mrf_r.setup_time_minutes, 0) + ISNULL(pa.grinding_area_cm2 * mrf_r.rate_per_unit, 0)
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango esperado | Descripción |
|-------|----------|--------|----------------|-------------|
| `est_desbaste_min` | DECIMAL | minutos | 30 - 2000 | Desbaste CNC 3 ejes |
| `est_acabado_min` | DECIMAL | minutos | 20 - 1500 | Acabado CNC alta velocidad |
| `est_edm_hilo_min` | DECIMAL | minutos | 0 - 4000 | EDM hilo (0 si no hay wire_cut) |
| `est_rectificado_min` | DECIMAL | minutos | 15 - 500 | Rectificado superficial |
| **`est_total_min`** | **DECIMAL** | **minutos** | **65 - 8000** | **Suma total 4 operaciones** |

**Conversión a horas**: est_total_min / 60 → rango típico 1h - 133h por componente.

---

## 5. JOINS Y RELACIONES

```
part_analysis (pa)
  ├─ JOIN engineering.die_components (dc) ON dc.id = pa.component_def_id
  ├─ JOIN engineering.dies (d) ON d.id = pa.die_id
  ├─ LEFT JOIN machining_rate_factors (mrf_d) ON operation_type='desbaste'
  │                                              AND material_group='acero_herramienta'
  │                                              AND machine_type='cnc_3ejes'
  ├─ LEFT JOIN machining_rate_factors (mrf_a) ON operation_type='acabado'
  │                                              AND material_group='acero_herramienta'
  │                                              AND machine_type='cnc_3ejes'
  ├─ LEFT JOIN machining_rate_factors (mrf_w) ON operation_type='edm_hilo'
  │                                              AND material_group='acero_herramienta'
  │                                              AND machine_type='edm_hilo'
  └─ LEFT JOIN machining_rate_factors (mrf_r) ON operation_type='rectificado'
                                                 AND material_group='acero_herramienta'
                                                 AND machine_type='rectificadora'
```

**NOTA**: machining_rate_factors se JOINea 4 veces (una por operación), cada vez con filtros distintos de `operation_type` y `machine_type`.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Efecto |
|---------|-------|--------|
| `trg_geometry_analysis_modified` | `engineering.geometry_analysis` | Al analizar geometría STEP/WKF, actualiza `part_analysis` con volúmenes y superficies que alimentan esta vista |

---

## 7. DEPENDENCIAS

| Motor | Dirección | Relación |
|-------|-----------|----------|
| **Geometry Service** → MC-05 | El servicio de análisis 3D genera `material_to_remove_cm3`, `total_surface_area_cm2`, `grinding_area_cm2`, `wire_cut_perimeter_mm` |
| MC-04 → **MC-05** | La tarifa horaria (MC-04) se aplica a est_total_min para obtener coste EUR |
| MC-05 → **MC-06** | El coste total del troquel (MC-06) incluye las horas estimadas por mecanizado |
| MC-05 → **Cotizaciones** | `commercial.quotation_lines` usa est_total_min × tarifa para líneas de presupuesto |

---

## 8. EJEMPLO NUMÉRICO

```
Componente: Punzón D1 del troquel T-0087

Geometría analizada:
  bbox:               120 × 80 × 45 mm
  raw_volume:         432.0 cm³
  finished_volume:    285.6 cm³
  material_to_remove: 146.4 cm³
  total_surface_area: 312.5 cm²
  grinding_area:      96.0 cm²
  wire_cut_perimeter: 280 mm
  wire_cut_thickness: 45 mm

Tasas (acero_herramienta, tabla machining_rate_factors):
  desbaste:    setup=30min, rate=8.0 min/cm³
  acabado:     setup=20min, rate=2.0 min/cm²
  edm_hilo:    setup=45min, rate=0.8 min/mm²_norm
  rectificado: setup=15min, rate=1.5 min/cm²

Cálculos:
  est_desbaste     = 30 + (146.4 × 8.0)                    = 30 + 1,171.2 = 1,201.2 min
  est_acabado      = 20 + (312.5 × 2.0)                    = 20 + 625.0   = 645.0 min
  est_edm_hilo     = 45 + (280 × 45 / 100 × 0.8)          = 45 + 100.8   = 145.8 min
  est_rectificado  = 15 + (96.0 × 1.5)                     = 15 + 144.0   = 159.0 min

  ═══════════════════════════════════════════════════════════════
  est_total_min = 1,201.2 + 645.0 + 145.8 + 159.0 = 2,151.0 minutos
  est_total_hours = 2,151.0 / 60 = 35.85 horas
  ═══════════════════════════════════════════════════════════════

  Con tarifa MC-04 de 69.33 EUR/h:
  Coste estimado mecanizado = 35.85 × 69.33 = 2,484.48 EUR
```

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Propósito |
|--------|-------|----------|-----------|
| PK | `part_analysis` | `id` | Acceso directo |
| `ix_pa_die` | `part_analysis` | `die_id` | Filtro por troquel |
| `ix_pa_component` | `part_analysis` | `component_def_id` | Filtro por componente |
| `ix_mrf_operation` | `machining_rate_factors` | `operation_type, material_group, machine_type` | JOIN rápido 4× |
| PK | `die_components` | `id` | JOIN componentes |
| PK | `dies` | `id` | JOIN troquel |

---

## 10. EXPERTO RESPONSABLE

| Experto | Rol | Validación |
|---------|-----|------------|
| **#26 — Mecanizado Precisión** | Tolerancias reales | Valida que las tasas min/cm³ son realistas para el material |
| **#25 — Diseño Troqueles** | Geometría 3D | Valida que el análisis geométrico captura bien superficies críticas |
| **#33 — VISI/CAM** | Colores VISI | Que el source_type='geometry_service' genera datos fiables del STEP |
| **#16 — Business Analyst** | Rentabilidad | Que la estimación sirve para presupuestar correctamente |

---

## DIAGRAMA DE FLUJO DE DATOS

```
VISI/STEP file
     │
     ▼
geometry_service.py  ──analyse_step()──▶  engineering.part_analysis
     │                                     (material_to_remove_cm3,
     │                                      total_surface_area_cm2,
     │                                      grinding_area_cm2,
     │                                      wire_cut_perimeter_mm)
     │
     ▼
costing.machining_rate_factors  ──4 JOINs──▶  v_machining_time_estimate
     (desbaste, acabado,                       (est_desbaste_min,
      edm_hilo, rectificado)                    est_acabado_min,
                                                est_edm_hilo_min,
                                                est_rectificado_min,
                                                est_total_min)
                                                   │
                                                   ▼
                                          × tarifa_horaria (MC-04)
                                                   │
                                                   ▼
                                          Coste mecanizado EUR
                                          → MC-06 (coste troquel)
                                          → Cotizaciones comerciales
```
