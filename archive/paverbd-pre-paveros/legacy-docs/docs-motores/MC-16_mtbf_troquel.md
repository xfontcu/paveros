# MC-16: MTBF Científico del Troquel

> Motor Molecular del análisis de fiabilidad (Mean Time Between Failures) y desgaste del troquel.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | MTBF Científico del Troquel |
| **Objeto SQL** | `engineering.v_die_mtbf_analysis` (Vista) |
| **Schema** | `engineering` |
| **Propósito** | Calcular indicadores de fiabilidad del troquel: MTBF en golpes, media de golpes entre afilados, índice de desgaste actual, índice de vida útil consumida, incidencias totales y de calidad. Alimenta decisiones de mantenimiento predictivo. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `engineering.dies` | id, die_number, num_stages, is_active | Identificación del troquel |
| `engineering.die_wear_counters` | die_id, total_hits, hits_since_sharpen, hits_before_sharpen, total_sharpens, max_sharpens, wear_index_pct, life_index_pct, status, last_sharpen_at, updated_at | Contadores de desgaste |
| `maintenance.of_incidents` | die_id, severity | Incidencias operativas |
| `quality.die_quality_incidents` | die_id | Incidencias de calidad |
| `master.press_adjustments` | die_id, created_at | Ajustes de prensa |

---

## 3. FÓRMULA MOLECULAR

### MTBF en golpes (Mean Time Between Failures)
```
                  total_hits
mtbf_hits = ─────────────────────
              total_incidents

Si total_incidents = 0 → mtbf_hits = total_hits (sin fallos registrados)
```

### Media de golpes entre afilados
```
                            total_hits
hits_per_sharpen_avg = ─────────────────
                         total_sharpens

Si total_sharpens = 0 → hits_per_sharpen_avg = total_hits
```

### Índice de desgaste actual (%)
```
                        hits_since_sharpen
wear_index_pct = ───────────────────────────── × 100
                      hits_before_sharpen

Precalculado en die_wear_counters (trigger trg_die_wear_status_auto)
```

### Índice de vida útil consumida (%)
```
                       total_sharpens
life_index_pct = ──────────────────── × 100
                      max_sharpens

Precalculado en die_wear_counters
```

### Incidencias críticas
```
critical_incidents = COUNT(*)
    WHERE oi.die_id = d.id
      AND oi.severity IN ('high', 'critical')
```

### Ajustes de prensa
```
total_adjustments = COUNT(*) FROM master.press_adjustments WHERE die_id = d.id
last_adjustment_at = MAX(created_at)
```

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripción |
|-------|----------|--------|-------|-------------|
| `mtbf_hits` | BIGINT | golpes | 0 – ∞ | Golpes medios entre fallos |
| `hits_per_sharpen_avg` | BIGINT | golpes | 0 – ∞ | Golpes medios entre afilados |
| `wear_index_pct` | FLOAT | % | 0.0 – 100.0+ | Desgaste actual desde último afilado |
| `life_index_pct` | FLOAT | % | 0.0 – 100.0 | Vida útil total consumida |
| `wear_status` | VARCHAR | enum | green, yellow, orange, red | Semáforo de desgaste |
| `total_incidents` | INT | incidencias | 0 – ∞ | Total de incidencias operativas |
| `critical_incidents` | INT | incidencias | 0 – ∞ | Incidencias high + critical |
| `quality_incidents` | INT | incidencias | 0 – ∞ | Incidencias de calidad del troquel |
| `total_adjustments` | INT | ajustes | 0 – ∞ | Ajustes de prensa realizados |
| `total_repairs` | SMALLINT | afilados | 0 – ∞ | Sinónimo de total_sharpens |

---

## 5. JOINS Y RELACIONES

```
engineering.dies d
    ├── LEFT JOIN engineering.die_wear_counters dwc
    │       ON dwc.die_id = d.id
    ├── OUTER APPLY (
    │       SELECT COUNT(*) AS total_incidents,
    │              SUM(CASE WHEN severity IN ('high','critical') THEN 1 ELSE 0 END) AS critical_incidents
    │       FROM maintenance.of_incidents oi
    │       WHERE oi.die_id = d.id
    │   ) inc
    ├── OUTER APPLY (
    │       SELECT COUNT(*) AS quality_incidents
    │       FROM quality.die_quality_incidents qi
    │       WHERE qi.die_id = d.id
    │   ) dqi
    └── OUTER APPLY (
            SELECT COUNT(*) AS total_adjustments, MAX(created_at) AS last_adjustment_at
            FROM master.press_adjustments pa2
            WHERE pa2.die_id = d.id
        ) pa
```

**OUTER APPLY:** Se utiliza en lugar de LEFT JOIN para las subconsultas agregadas (COUNT, SUM, MAX) correlacionadas con cada troquel. Devuelve exactamente una fila por troquel.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `trg_die_wear_status_auto` | `engineering.die_wear_counters` | Recalcula automáticamente `wear_index_pct`, `life_index_pct` y `status` al actualizar contadores |
| `TR_dies_immutable_die_number` | `engineering.dies` | Protege la inmutabilidad del `die_number` |
| `TR_sharpening_reset_strokes` | `maintenance.sharpening_records` | Resetea `hits_since_sharpen` al registrar afilado |

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-16 ← MC-09 | Recibe | `sp_record_oee_shift` actualiza golpes del troquel |
| MC-16 → MC-13 | Alimenta | Pre-production gate usa `die_sharpen_needed` |
| MC-16 → MC-10 | Alimenta | OEE dashboard muestra `die_sharpen_needed` |
| MC-16 → MC-18 | Relaciona | Incidencias impactan en inversión total |
| MC-16 ← die_wear_counters | Requiere | Contadores precalculados y actualizados |
| MC-16 → Frontend | Alimenta | Panel MTBF en ingeniería de troqueles |

---

## 8. EJEMPLO NUMÉRICO

**Troquel M-2024-045 (progresivo 8 estaciones):**
```
total_hits            = 12,500,000 golpes acumulados
hits_since_sharpen    = 850,000 golpes desde último afilado
hits_before_sharpen   = 1,200,000 golpes (límite afilado)
total_sharpens        = 14
max_sharpens          = 20
total_incidents       = 5 (2 high, 1 critical, 2 low)
quality_incidents     = 3
total_adjustments     = 28
```

**Cálculos:**
```
mtbf_hits            = 12,500,000 / 5 = 2,500,000 golpes entre fallos
hits_per_sharpen_avg = 12,500,000 / 14 = 892,857 golpes/afilado
wear_index_pct       = 850,000 / 1,200,000 × 100 = 70.83%
life_index_pct       = 14 / 20 × 100 = 70.00%
critical_incidents   = 3 (high + critical)
wear_status          = 'orange' (70.83% ≥ 60% umbral)
```

**Interpretación:** Troquel con 70% de vida consumida, 70.83% hacia el próximo afilado. MTBF de 2.5M golpes indica fiabilidad aceptable. Se esperan 6 afilados más antes de fin de vida.

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `pk_dies` | `engineering.dies` | id | CLUSTERED |
| `uq_dies_die_number` | `engineering.dies` | die_number | UNIQUE NONCLUSTERED |
| `uq_dwc_die` | `engineering.die_wear_counters` | die_id | UNIQUE NONCLUSTERED |
| `pk_die_wear_counters` | `engineering.die_wear_counters` | id | CLUSTERED |
| `ix_of_incidents_die_id` | `maintenance.of_incidents` | die_id | NONCLUSTERED |
| `ix_of_incidents_severity` | `maintenance.of_incidents` | severity | NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **7** | **Especialista en Mantenimiento Predictivo** | MTBF es el pilar del mantenimiento por estado real. Obsesión: integridad de señales, avería cero. |
| 25 | Experto en Diseño de Troqueles | Define los límites de afilado y vida útil máxima |
| 13 | Ingeniero de Procesos de Estampación | Interpreta los datos de desgaste en contexto de producción |
| 2 | Científico de Datos | Modelos predictivos basados en curvas MTBF históricas |
