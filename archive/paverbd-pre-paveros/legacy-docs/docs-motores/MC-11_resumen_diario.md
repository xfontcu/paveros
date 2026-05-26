# MC-11: Resumen Diario OEE

> Motor Molecular de la agregación diaria de turnos OEE por máquina.

---

## 1. IDENTIDAD

| Campo | Valor |
|-------|-------|
| **Nombre** | Resumen Diario OEE |
| **Objeto SQL** | `telemetry.sp_generate_daily_summary` (Stored Procedure) |
| **Schema** | `telemetry` |
| **Propósito** | Agregar todos los turnos de un día en un resumen diario por máquina, calculando OEE medio ponderado por uptime, totales de producción, costes y troqueles utilizados. Operación MERGE (UPSERT) idempotente. |

---

## 2. TABLAS FUENTE

| Schema.Tabla | Columnas utilizadas | Rol |
|---|---|---|
| `telemetry.oee_shifts` | machine_id, company_id, shift_date, total_strokes, uptime_minutes, downtime_minutes, setup_minutes, total_parts_produced, good_parts, scrap_parts, machine_cost_eur, oee_pct, availability_pct, performance_pct, quality_pct, die_id, is_active | Datos por turno (origen) |
| `telemetry.daily_summaries` | id, machine_id, company_id, summary_date, total_strokes, total_uptime_minutes, total_downtime_minutes, total_setup_minutes, shifts_worked, total_parts_produced, total_good_parts, total_scrap_parts, oee_daily_pct, availability_daily_pct, performance_daily_pct, quality_daily_pct, total_machine_cost_eur, dies_used_json, generated_at, is_active | Tabla destino (MERGE) |

---

## 3. FÓRMULA MOLECULAR

### Paso 1: Agregación directa (SUM por máquina y día)
```
total_strokes          = SUM(total_strokes)
total_uptime           = SUM(uptime_minutes)
total_downtime         = SUM(downtime_minutes)
total_setup            = SUM(setup_minutes)
shifts_worked          = COUNT(*)
total_parts            = SUM(total_parts_produced)
total_good             = SUM(good_parts)
total_scrap            = SUM(scrap_parts)
total_cost             = SUM(machine_cost_eur)
```

### Paso 2: OEE medio ponderado por uptime
```
                    Σ (oee_pct_i × uptime_minutes_i)
oee_daily_pct = ─────────────────────────────────────────
                  Σ (uptime_minutes_i)  [donde oee_pct IS NOT NULL]
```

Mismo patrón para `availability_daily_pct`, `performance_daily_pct`, `quality_daily_pct`.

**Justificación:** La media ponderada por uptime evita que un turno de 30 minutos tenga el mismo peso que uno de 480 minutos.

### Paso 3: JSON de troqueles utilizados
```sql
dies_used_json = (
    SELECT die_id, SUM(total_strokes) AS strokes
    FROM telemetry.oee_shifts
    WHERE machine_id = @machine_id AND shift_date = @summary_date
      AND die_id IS NOT NULL AND is_active = 1
    GROUP BY die_id
    FOR JSON PATH
)
```

### Paso 4: MERGE (UPSERT)
- **MATCHED:** Actualiza todos los campos + `generated_at = GETDATE()`
- **NOT MATCHED:** Inserta nuevo registro

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango |
|-------|----------|--------|-------|
| `oee_daily_pct` | DECIMAL(5,2) | % | 0.00 – 200.00 |
| `availability_daily_pct` | DECIMAL(5,2) | % | 0.00 – 100.00 |
| `performance_daily_pct` | DECIMAL(5,2) | % | 0.00 – 200.00 |
| `quality_daily_pct` | DECIMAL(5,2) | % | 0.00 – 100.00 |
| `shifts_worked` | TINYINT | turnos | 1 – 3 |
| `total_machine_cost_eur` | DECIMAL(18,4) | EUR | 0.00 – ∞ |
| `dies_used_json` | NVARCHAR(MAX) | JSON | Array de {die_id, strokes} |

---

## 5. JOINS Y RELACIONES

```
telemetry.oee_shifts os
    GROUP BY machine_id, company_id
    WHERE shift_date = @summary_date AND is_active = 1

    ↓ MERGE INTO

telemetry.daily_summaries tgt
    ON tgt.machine_id = src.machine_id
    AND tgt.summary_date = @summary_date
```

No hay JOINs adicionales. La agregación es pura sobre `oee_shifts`.

---

## 6. TRIGGERS ASOCIADOS

| Trigger | Tabla | Función |
|---------|-------|---------|
| `trg_oee_shifts_append_only` | `telemetry.oee_shifts` | Protege los datos fuente del resumen |
| `trg_oee_shifts_no_tamper` | `telemetry.oee_shifts` | Impide alteración de datos consolidados |

No hay triggers propios en `daily_summaries`.

---

## 7. DEPENDENCIAS

| Dependencia | Dirección | Descripción |
|-------------|-----------|-------------|
| MC-11 ← MC-09 | Recibe | `sp_record_oee_shift` genera los turnos que este SP agrega |
| MC-11 → Frontend | Alimenta | Gráficos de tendencia OEE diaria, semanal, mensual |
| MC-11 → Reporting | Alimenta | Informes gerenciales de productividad |
| MC-11 → MC-10 | Complementa | El dashboard puede mostrar resumen del día actual |

---

## 8. EJEMPLO NUMÉRICO

**Turnos del día 2026-03-24 para prensa PE-003:**

| Turno | Uptime (min) | OEE % | Strokes | Good | Scrap | Coste EUR |
|-------|-------------|-------|---------|------|-------|-----------|
| 1 | 420 | 82.50 | 29,400 | 14,100 | 350 | 315.00 |
| 2 | 390 | 75.20 | 26,100 | 12,800 | 500 | 292.50 |
| 3 | 380 | 71.00 | 24,700 | 11,900 | 600 | 285.00 |

**Cálculo OEE ponderado:**
```
oee_daily = (82.50×420 + 75.20×390 + 71.00×380) / (420 + 390 + 380)
          = (34,650 + 29,328 + 26,980) / 1,190
          = 90,958 / 1,190
          = 76.44%
```

**Resultado final:**
```
total_strokes          = 80,200
total_uptime           = 1,190 min
total_downtime         = (dato agregado)
shifts_worked          = 3
total_parts            = 40,250
total_good             = 38,800
total_scrap            = 1,450
total_machine_cost_eur = 892.50 EUR
oee_daily_pct          = 76.44%
dies_used_json         = [{"die_id":"xxx","strokes":80200}]
```

---

## 9. ÍNDICES CRÍTICOS

| Índice | Tabla | Columnas | Tipo |
|--------|-------|----------|------|
| `UQ_daily_summary_unique` | `telemetry.daily_summaries` | machine_id, summary_date | UNIQUE NONCLUSTERED |
| `IX_daily_summaries_date` | `telemetry.daily_summaries` | machine_id, oee_daily_pct, total_parts_produced, summary_date, company_id | NONCLUSTERED |
| `NCSI_daily_summaries_analytics` | `telemetry.daily_summaries` | (13 columnas) | COLUMNSTORE NONCLUSTERED |
| `UQ_oee_shift_unique` | `telemetry.oee_shifts` | machine_id, shift_date, shift_number | UNIQUE NONCLUSTERED |

---

## 10. EXPERTO RESPONSABLE

| # | Experto | Justificación |
|---|---------|---------------|
| **16** | **Analista de Negocio / Business Analyst** | Define qué KPIs agregar y cómo presentarlos para decisiones estratégicas. Obsesión: relevancia del dato. |
| 13 | Ingeniero de Procesos | Valida que la media ponderada refleje realidad física |
| 30 | Experto Organizador Industrial | Consume resúmenes diarios para optimización Lean |
| 10 | Desarrollador Backend | Implementa la lógica MERGE idempotente |
