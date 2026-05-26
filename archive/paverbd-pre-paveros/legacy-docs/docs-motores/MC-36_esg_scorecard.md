# MC-36: ESG Scorecard

**Motor de Calculo:** MC-36
**Tribunal:** 6 — Sostenibilidad y Finanzas
**Fecha documentacion:** 2026-03-25

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Cuadro de Mando ESG (Environmental, Social, Governance) |
| **Vista SQL** | `sustainability.v_esg_scorecard` |
| **Schema** | `sustainability` |
| **Proposito** | Evaluar el progreso de cada objetivo de sostenibilidad (ambiental, social, gobernanza) comparando valor actual vs baseline vs target. Determina automaticamente si el objetivo esta alcanzado, en camino, retrasado o sin datos. Incluye alineacion con ODS (Objetivos de Desarrollo Sostenible de la ONU). |

---

## 2. TABLAS FUENTE

### 2.1 sustainability.sustainability_targets

| Columna | Tipo | Nullable | Uso |
|---|---|---|---|
| target_code | varchar | NO | Codigo objetivo (ej: ENV-001) |
| category | varchar | NO | E (Environmental) / S (Social) / G (Governance) |
| description | nvarchar | NO | Descripcion del objetivo |
| metric_unit | varchar | NO | Unidad de medida (kg CO2, %, MWh) |
| baseline_value | decimal | NO | Valor base de referencia |
| target_value | decimal | NO | Valor objetivo a alcanzar |
| current_value | decimal | SI | Valor actual medido |
| reduction_pct | decimal | SI | Porcentaje de reduccion logrado |
| target_year | int | NO | Ano objetivo |
| sdg_alignment | varchar | SI | ODS alineados (ej: "7,12,13") |

---

## 3. FORMULA MOLECULAR — Paso a paso

```sql
SELECT
    t.target_code,
    t.category,
    t.description,
    t.metric_unit,
    t.baseline_value,
    t.target_value,
    t.current_value,
    t.reduction_pct,
    t.target_year,

    -- ESTADO DE PROGRESO (calculado)
    CASE
        WHEN t.current_value IS NULL THEN 'NO DATA'
        WHEN t.current_value <= t.target_value THEN 'ACHIEVED'
        WHEN t.reduction_pct >= 0 THEN 'ON TRACK'
        ELSE 'BEHIND'
    END AS progress_status,

    t.sdg_alignment

FROM sustainability.sustainability_targets t;
```

### Logica de progress_status:

| Condicion | Estado | Significado |
|---|---|---|
| current_value IS NULL | NO DATA | Sin medicion disponible |
| current_value <= target_value | ACHIEVED | Objetivo alcanzado |
| reduction_pct >= 0 | ON TRACK | En camino (reduccion positiva) |
| else | BEHIND | Retrasado (reduccion negativa = empeorando) |

**Nota:** La logica asume que "menor es mejor" (ej: menos CO2, menos residuos). Para metricas inversas (ej: % reciclaje donde mas es mejor), el campo reduction_pct ya viene ajustado.

---

## 4. CAMPOS CALCULADOS

| Campo | Tipo SQL | Unidad | Rango | Descripcion |
|---|---|---|---|---|
| target_code | varchar | - | - | Codigo objetivo |
| category | varchar | enum | E/S/G | Pilar ESG |
| description | nvarchar | - | - | Descripcion |
| metric_unit | varchar | - | - | Unidad (kg CO2, %, MWh) |
| baseline_value | decimal | variable | - | Valor base |
| target_value | decimal | variable | - | Objetivo |
| current_value | decimal | variable | - | Valor actual |
| reduction_pct | decimal | % | -100 a 100 | Reduccion lograda |
| target_year | int | ano | 2025-2035 | Ano objetivo |
| **progress_status** | varchar | enum | NO DATA/ACHIEVED/ON TRACK/BEHIND | **Estado calculado** |
| sdg_alignment | varchar | lista | "7,12,13" | ODS alineados |

---

## 5. JOINS Y RELACIONES

No hay JOINs. SELECT directo de `sustainability.sustainability_targets` con columna calculada `progress_status`.

---

## 6. TRIGGERS ASOCIADOS

No hay triggers directos.

---

## 7. DEPENDENCIAS

```
MC-36 (ESG Scorecard)
  |
  |-- depende de --> sustainability.sustainability_targets (objetivos)
  |-- depende de (indirectamente) --> MC-34/MC-35 (carbon data para current_value)
  |
  |-- alimenta a --> Sustainability Dashboard (semaforo ESG)
  |-- alimenta a --> Reportes ISO 14067
  |-- alimenta a --> Informes ESG para clientes OEM
```

---

## 8. EJEMPLO NUMERICO

| Codigo | Categoria | Descripcion | Baseline | Target | Actual | Reduccion | Estado |
|---|---|---|---|---|---|---|---|
| ENV-001 | E | Emisiones CO2 (t/ano) | 450.0 | 350.0 | 380.0 | 15.6% | ON TRACK |
| ENV-002 | E | Consumo electrico (MWh) | 2800 | 2400 | 2350 | 16.1% | ACHIEVED |
| SOC-001 | S | Accidentes laborales | 12 | 5 | 8 | 33.3% | ON TRACK |
| SOC-002 | S | Horas formacion/persona | 20 | 40 | NULL | NULL | NO DATA |
| GOV-001 | G | Auditorias aprobadas (%) | 80 | 95 | 72 | -10.0% | BEHIND |

**Interpretacion:** ENV-002 ya alcanzado. GOV-001 retrasado (empeoro de 80% a 72%). SOC-002 sin datos todavia.

---

## 9. INDICES CRITICOS

| Indice | Tabla | Tipo | Uso |
|---|---|---|---|
| `PK__sustaina__57D3816E5D4CF950` | sustainability_targets | CLUSTERED | Base |
| `UQ__sustaina__7BE1BD1E15F86DA6` | sustainability_targets | UNIQUE | Unicidad target_code |

---

## 10. EXPERTO RESPONSABLE

| Experto | # | Rol |
|---|---|---|
| **Experto en Sostenibilidad Industrial** | **#17** | Propietario: estrategia ESG |
| Analista de Negocio | #16 | Alineacion KPIs con estrategia |
| Experto en Industria 5.0 | #42 | Marco de sostenibilidad humana |

**Justificacion:** El Experto #17 es el guardian de la eficiencia y la sostenibilidad. El scorecard ESG es su instrumento para dejar un mundo mejor a los companeros de 2075.
