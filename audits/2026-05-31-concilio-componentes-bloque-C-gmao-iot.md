# Concilio PaverOS — Bloque C: GMAO · IoT · Digital Twin · ML Predictivo
## Datos faltantes en `engineering.die_components` para operación industrial H3

**Fecha:** 2026-05-31  
**Convocado por:** Director Xavier Fontcuberta  
**Panel:** 4 expertos senior — GMAO Caja 19 · Operations Manager · IoT/Digital Twin · Maintenance Predictive ML  
**Marco normativo:** ISO 14224:2016 · ISO 13374:2003 · VDMA 24582:2020 · IATF 16949:2016

---

## 1. Mini-presentación del Panel

| Experto | Especialidad | Enfoque en este concilio |
|---------|-------------|--------------------------|
| **E-GMAO** (Caja 19) | Gestión Mantenimiento Activos Industriales | MTBF/MTTR, FMECA, taxonomía fallos ISO 14224 |
| **E-OPS** (Operations) | OEE, producción estampación, micro-paradas | Contribución OEE por componente, rendimiento vs nominal |
| **E-IOT** (IoT/Digital Twin) | Sensórica industrial, gemelo digital | Sensor mapping, data ingestion, umbrales alarma ISO 13374 |
| **E-ML** (Predictive ML) | RUL estimation, feature engineering, modelos degradación | Health score, P10/P50/P90, VDMA 24582 compliance |

**Metodología aplicada:** revisión de 612 migraciones SQL (V001–V612), lectura de `components.py` (rutas grind/install/remove) y análisis del motor `calc.fn_oee_engine` (V420), `calc.fn_tonnage_gate_status` (V587) y `ai.prediction_queue` (V453).

---

## 2. Análisis por Experto

### 2.1 GMAO — Experto E-GMAO (ISO 14224 · IATF §8.5.1)

**Lo que EXISTE y es sólido:**
- `component_lifecycle_log` (instalación, retirada, rectificado) — cubre trazabilidad básica.
- `regrind_count` + `max_regrind_cycles` — límite de vida por rectificado correcto.
- `component_phase_templates` — fases de mantenimiento preventivo definidas.
- `wear_class A/B/C` — clasificación criticidad conforme al espíritu de ISO 14224 §A.4.

**CAMPOS FALTANTES — GMAO:**

| Campo | Tabla sugerida | Tipo | Motivo |
|-------|---------------|------|--------|
| `mtbf_strokes_nominal` | `engineering.die_components` | DECIMAL(12,2) | ISO 14224 §5.3: MTBF en unidades de operación (golpes), no solo tiempo. Sin esto, el MTBF es incalculable analíticamente. |
| `mttr_minutes_nominal` | `engineering.die_components` | DECIMAL(8,2) | Tiempo medio de reposición esperado (sustitución + ajuste). Necesario para calcular disponibilidad teórica A = MTBF/(MTBF+MTTR). |
| `failure_mode_id` | `maintenance.component_lifecycle_log` | FK → nueva tabla `master.failure_modes` | ISO 14224 Annex A: taxonomía de modos de fallo (desgaste abrasivo, fatiga, fractura, corrosión, deformación plástica). Actualmente `event_notes` es texto libre — imposible agregar. |
| `intervention_type` | `maintenance.component_lifecycle_log` | ENUM: `corrective / preventive / predictive / condition_based` | ISO 14224 §5.2.3: clasificación obligatoria de intervención. Sin esto el reporting IATF §8.5.1 es manual. |
| `root_cause_code` | `maintenance.component_lifecycle_log` | FK → `master.root_cause_taxonomy` | ISO 14224 Annex B: causa raíz estandarizada (operacional, de diseño, de fabricación, externa). Hoy no existe tabla maestra. |
| `reliability_score_pct` | `engineering.component_instances` | DECIMAL(5,2) 0-100 | Fiabilidad acumulada de la instancia física específica. Permite distinguir instancias del mismo tipo con historiales diferentes. |
| `fmeca_severity` | `engineering.die_components` | TINYINT 1-10 | FMECA (Failure Mode, Effects and Criticality Analysis) — severidad del fallo más probable. Complementa `wear_class` pero no lo sustituye. |
| `fmeca_occurrence` | `engineering.die_components` | TINYINT 1-10 | Probabilidad de ocurrencia del modo de fallo dominante. |
| `fmeca_detection` | `engineering.die_components` | TINYINT 1-10 | Capacidad de detección antes del fallo (RPN = S×O×D). Sin los tres, el RPN FMECA es imposible. |
| `downtime_minutes_accumulated` | `engineering.component_instances` | DECIMAL(10,2) | Tiempo total de parada imputable a este componente. Hoy se infiere de lifecycle_log pero no está materializado — consulta O(n) por instancia. |

**Diagnóstico E-GMAO:** La BD tiene el esqueleto de GMAO (ciclos, fases, log) pero carece del sistema nervioso de fiabilidad. Sin MTBF/MTTR calculable y sin taxonomía de fallos normalizada (ISO 14224), cualquier informe de mantenimiento para auditoría IATF requiere trabajo manual. Calificación actual: **GMAO Nivel 1 de 4** (trazabilidad básica, sin análisis de fiabilidad).

---

### 2.2 Operations Manager — Experto E-OPS (OEE · IATF §8.5.1.1)

**Lo que EXISTE y es sólido:**
- `calc.fn_oee_engine` (V420): OEE a nivel turno/máquina con fórmula IATF correcta A×P×Q.
- `telemetry.oee_shifts`: downtime_minutes, total_strokes, good_parts, scrap_parts por turno.
- `work_orders.actual_strokes`: golpes reales de la OT.
- `calc.fn_tonnage_gate_status` (V587): semáforo de sobrecarga (GREEN/YELLOW/RED/CRITICAL) por troquel.

**CAMPOS FALTANTES — Operations:**

| Campo | Tabla sugerida | Tipo | Motivo |
|-------|---------------|------|--------|
| `oee_contribution_pct` | `engineering.component_instances` | DECIMAL(5,2) | OEE actual agrega a nivel máquina-turno. No hay atribución a componente individual. Sin esto, no se sabe si un punzón degradado está causando el 3% de pérdida de Quality. |
| `micro_stop_count` | `engineering.component_instances` | INT | Frecuencia de micro-paradas (<10min) imputables al componente. IATF §8.5.1.1 obliga a trazabilidad de micro-paradas. Hoy solo existe `oee.downtime_events` a nivel máquina. |
| `scrap_parts_attributed` | `engineering.component_instances` | INT | Piezas scrap atribuibles a degradación del componente. Clave para Quality rate individual. |
| `performance_ratio_vs_nominal` | `engineering.component_instances` | DECIMAL(5,4) | Ratio actual_strokes_per_hour / nominal_strokes_per_hour. Detecta degradación de rendimiento antes del fallo total. |
| `strokes_since_last_intervention` | `engineering.component_instances` | BIGINT | Golpes desde el último evento de mantenimiento (rectificado, cambio, ajuste). Calculable pero no materializado — clave para scheduling predictivo. |
| `last_scrap_event_at` | `engineering.component_instances` | DATETIME2 | Timestamp del último rechazo de calidad vinculado a este componente. Permite correlacionar degradación ↔ calidad. |
| `planned_downtime_minutes` | `maintenance.component_lifecycle_log` | DECIMAL(8,2) | Tiempo de parada planificado para la intervención (vs tiempo real). Sin esto, MTTR vs planificado es incalculable. |

**Diagnóstico E-OPS:** El OEE existe a nivel macro (máquina-turno) pero es completamente ciego a la contribución individual de cada componente. En estampación progresiva, un punzón desgastado puede destruir el 15% de Quality de una OT entera. Sin `oee_contribution_pct` por componente, el Operations Manager no puede priorizar cambios con ROI. **Gap crítico para H3.**

---

### 2.3 IoT / Digital Twin — Experto E-IOT (ISO 13374 · IEC 61360)

**Lo que EXISTE:**
- `nexus.events`: bus de eventos en tiempo real (Service Broker activo, 52 triggers).
- `telemetry.oee_shifts`: datos de turno de IoT real (sp_record_oee_shift).
- No se ha encontrado ninguna referencia a `sensor_id`, `iot_device_id`, `vibration_*`, `temperature_*` vinculados directamente a `die_components` o `component_instances` en las 612 migraciones.

**CAMPOS FALTANTES — IoT/Digital Twin:**

**Capa 1: Vinculación sensor ↔ componente**

| Campo | Tabla sugerida | Tipo | Motivo |
|-------|---------------|------|--------|
| `iot_sensor_profile_id` | `engineering.die_components` | FK → nueva tabla `iot.sensor_profiles` | ISO 13374 §4.2: cada activo monitorizable debe tener un perfil sensor. Permite asignar 0-N sensores por tipo de componente. |
| `sensor_id` | `iot.component_sensor_assignments` | VARCHAR(50) | ID físico del sensor (ej: `ACC-B12-S04` para acelerómetro). Tabla puente instancia↔sensor. |
| `sensor_type` | `iot.component_sensor_assignments` | ENUM: `accelerometer / thermocouple / strain_gauge / current_clamp / eddy_current` | Tipo de sensor según IEC 61360. Condiciona el modelo de procesado. |
| `sampling_rate_hz` | `iot.sensor_profiles` | DECIMAL(8,2) | Frecuencia de muestreo (típico: 1 kHz para vibración, 1 Hz para temperatura). ISO 13374 §5.3. |
| `alarm_threshold_low` | `iot.sensor_profiles` | DECIMAL(12,4) | Umbral bajo de alarma (ej: 2.5 g RMS para vibración). |
| `alarm_threshold_high` | `iot.sensor_profiles` | DECIMAL(12,4) | Umbral alto / crítico de fallo inminente. |
| `alarm_threshold_unit` | `iot.sensor_profiles` | VARCHAR(20) | Unidad del umbral (g, °C, MPa, A). |

**Capa 2: Datos telemetría por instancia**

| Campo | Tabla sugerida | Tipo | Motivo |
|-------|---------------|------|--------|
| `vibration_rms_g` | `iot.component_telemetry` (time-series) | DECIMAL(8,4) | Vibración RMS acelerómetro. Indicador principal de desgaste en herramientas de corte (ISO 13374 §6). |
| `temperature_max_c` | `iot.component_telemetry` | DECIMAL(6,2) | Temperatura máxima termopar durante el golpe. Exceso térmico degrada recubrimiento (TiN, TiAlN). |
| `contact_force_kn` | `iot.component_telemetry` | DECIMAL(8,3) | Fuerza de contacto real (galga extensométrica). Complementa tonnage gate — atribuye fuerza al componente específico, no al troquel completo. |
| `servo_current_a` | `iot.component_telemetry` | DECIMAL(8,4) | Corriente motor servo (si prensa CNC). Deriva de corriente nominal = indicador de resistencia mecánica creciente. |
| `event_timestamp_utc` | `iot.component_telemetry` | DATETIME2(7) | Timestamp UTС del golpe (resolución microsegundo para correlación multi-sensor). |

**Capa 3: Digital Twin**

| Campo | Tabla sugerida | Tipo | Motivo |
|-------|---------------|------|--------|
| `digital_twin_id` | `engineering.die_components` | VARCHAR(100) | ID del gemelo digital en la plataforma de simulación (ej: Azure Digital Twins, o sistema propio). Permite federar datos BD ↔ simulación. |
| `twin_model_version` | `engineering.die_components` | VARCHAR(20) | Versión del modelo físico digital (material, geometría, condiciones de contorno). |
| `simulation_params_json` | `engineering.die_components` | NVARCHAR(MAX) CHECK ISJSON | Parámetros FEM: módulo elasticidad, coeficiente fricción, dureza efectiva. VALIDATED por IATF §8.3.3. |
| `twin_last_sync_at` | `engineering.component_instances` | DATETIME2 | Última sincronización estado real → gemelo digital. |
| `twin_divergence_mm` | `engineering.component_instances` | DECIMAL(6,3) | Diferencia longitud real vs predicha por gemelo (indica deriva del modelo). |

**Diagnóstico E-IOT:** PaverOS no tiene ningún schema `iot.*` con entidades propias. El nexus.events es un bus correcto pero ingiere eventos sin estructura sensor-específica. Para H3 (operación con 88 cajas enjambre + hardware Edge por caja), la ausencia de tablas `iot.sensor_profiles` e `iot.component_telemetry` significa que los sensores no tienen dónde persistir datos a nivel de componente. **Gap bloqueante para condition-based maintenance.**

---

### 2.4 Maintenance Predictive ML — Experto E-ML (VDMA 24582 · ISO 13381)

**Lo que EXISTE:**
- `ai.predictions`: tabla genérica (entity_type, entity_id, predicted_value, confidence_pct, risk_level).
- `ai.prediction_queue` (V453): cola de predicciones por modelo.
- `ai.predictive_models`: catálogo de modelos activos.
- `wear_class A/B/C`: segmentación para priorizar entrenamiento.

**CAMPOS FALTANTES — Predictive ML:**

**Capa Feature Engineering:**

| Campo | Tabla sugerida | Tipo | Motivo |
|-------|---------------|------|--------|
| `feat_strokes_1h` | `ai.component_features` | DECIMAL(12,2) | Agregado rolling 1h de golpes. VDMA 24582 §4.2: features deben capturar dinámica corto/medio/largo plazo. |
| `feat_strokes_24h` | `ai.component_features` | DECIMAL(12,2) | Agregado rolling 24h. |
| `feat_strokes_7d` | `ai.component_features` | DECIMAL(14,2) | Agregado rolling 7 días. |
| `feat_vibration_mean_1h` | `ai.component_features` | DECIMAL(8,4) | Media vibración RMS última hora. |
| `feat_vibration_std_1h` | `ai.component_features` | DECIMAL(8,4) | Desviación estándar vibración — aumento indica inicio de chipping. |
| `feat_temp_delta_24h` | `ai.component_features` | DECIMAL(6,2) | Incremento temperatura máxima vs 24h anteriores — tendencia térmica. |
| `feat_length_consumed_pct` | `ai.component_features` | DECIMAL(5,2) | % longitud consumida = (nominal - current) / grinding_allowance × 100. Feature más importante para RUL en rectificado. |
| `feat_regrind_ratio` | `ai.component_features` | DECIMAL(5,4) | regrind_count / max_regrind_cycles — proximidad al límite de ciclos. |
| `feat_scrap_rate_rolling` | `ai.component_features` | DECIMAL(5,4) | Tasa de rechazo rolling 7d atribuida al componente. Correlaciona con degradación. |
| `computed_at` | `ai.component_features` | DATETIME2 | Timestamp del snapshot de features (para reproducibilidad y auditoría del modelo). |

**Capa Labels y RUL:**

| Campo | Tabla sugerida | Tipo | Motivo |
|-------|---------------|------|--------|
| `rul_strokes_p10` | `ai.predictions` (o tabla extendida) | BIGINT | RUL pesimista (10% percentil): "hay 90% probabilidad de que dure MÁS de X golpes". VDMA 24582 §5.1. |
| `rul_strokes_p50` | `ai.predictions` | BIGINT | RUL mediana (estimación central). |
| `rul_strokes_p90` | `ai.predictions` | BIGINT | RUL optimista (90% percentil). |
| `rul_hours_p50` | `ai.predictions` | DECIMAL(10,2) | RUL en horas de producción (complementa golpes — útil para planificación de turno). |
| `health_score_0_100` | `engineering.component_instances` | DECIMAL(5,2) | Puntuación salud global 0-100 calculada por el modelo (composición de múltiples features). Campo clave para dashboard GMAO. |
| `degradation_label` | `ai.component_training_labels` | ENUM: `healthy / warning / critical / failed` | Label para entrenamiento supervisado. Generado automáticamente cuando un ciclo lifecycle_log = `discarded` / `failure`. |
| `model_type_used` | `ai.predictions` | VARCHAR(50) | Algoritmo usado: `RandomForest / XGBoost / LSTM / Prophet`. Trazabilidad VDMA 24582 §6. |
| `prediction_horizon_strokes` | `ai.predictions` | BIGINT | Horizonte de la predicción (ej: "predicción a 50.000 golpes vista"). |
| `feature_snapshot_id` | `ai.predictions` | FK → `ai.component_features` | Link predicción ↔ features usadas. Permite auditar y detectar feature drift. |
| `confidence_interval_json` | `ai.predictions` | NVARCHAR(500) CHECK ISJSON | `{"p10": X, "p50": Y, "p90": Z}` — hoy solo existe `confidence_pct` escalar, insuficiente para interval estimation. |

**Diagnóstico E-ML:** La arquitectura `ai.predictions` existe pero es un cascarón genérico (entity_type + predicted_value). No tiene: (1) features materializadas por componente, (2) intervalos de confianza P10/P50/P90, (3) `health_score` individual, (4) labels de entrenamiento estructurados, (5) trazabilidad predicción ↔ features usadas. VDMA 24582 §7 exige trazabilidad completa del pipeline. **El modelo ML no puede producir predicciones auditables sin estos campos.**

---

## 3. Tabla Priorizada de Datos Faltantes

| # | Campo / Tabla | Experto | Prioridad | Norma | Impacto sin él |
|---|---------------|---------|-----------|-------|----------------|
| 1 | `health_score_0_100` en `component_instances` | E-ML + E-OPS | **P0** | VDMA 24582 §5 | Sin KPI consolidado de salud, GMAO es reactivo al 100% |
| 2 | `failure_mode_id` + tabla `master.failure_modes` | E-GMAO | **P0** | ISO 14224 Annex A | Imposible agregar causa de fallo; auditoría IATF fallará |
| 3 | `intervention_type` ENUM en `lifecycle_log` | E-GMAO | **P0** | ISO 14224 §5.2.3 | Sin distinción corrective/preventive, KPIs de mantenimiento son inválidos |
| 4 | `rul_strokes_p10/p50/p90` en `ai.predictions` | E-ML | **P0** | VDMA 24582 §5.1 | RUL puntual sin intervalos = falsa precisión; decisiones de cambio sin fundamento estadístico |
| 5 | Schema `iot.*` (sensor_profiles + component_sensor_assignments) | E-IOT | **P0** | ISO 13374 §4.2 | Sin estructura IoT, los sensores no pueden vincularse a componentes |
| 6 | `mtbf_strokes_nominal` + `mttr_minutes_nominal` | E-GMAO | **P1** | ISO 14224 §5.3 | Disponibilidad teórica incalculable; scheduling de mantenimiento por intuición |
| 7 | `oee_contribution_pct` en `component_instances` | E-OPS | **P1** | IATF §8.5.1.1 | OEE ciego a componente individual; ROI de cambio preventivo incalculable |
| 8 | `ai.component_features` (tabla features materializadas) | E-ML | **P1** | VDMA 24582 §4.2 | Feature engineering ad-hoc en cada inferencia = no reproducible, no auditable |
| 9 | `iot.component_telemetry` (time-series vibración/temp/fuerza) | E-IOT | **P1** | ISO 13374 §6 | Condition monitoring sin datos de señal = monitoring nominal, no real |
| 10 | `fmeca_severity / occurrence / detection` (RPN) | E-GMAO | **P1** | IEC 60812 (FMECA) | Sin RPN por componente, imposible priorizar inspecciones en troquel con 50+ componentes |
| 11 | `root_cause_code` + tabla `master.root_cause_taxonomy` | E-GMAO | **P1** | ISO 14224 Annex B | Análisis causa raíz textual; imposible tendencias ni Pareto automatizado |
| 12 | `micro_stop_count` + `scrap_parts_attributed` | E-OPS | **P1** | IATF §8.5.1.1 | Pérdidas Quality y micro-paradas no atribuibles a componente |
| 13 | `strokes_since_last_intervention` (materializado) | E-OPS + E-ML | **P2** | VDMA 24582 §4 | Calculable pero O(n) por instancia; crítico para feature real-time |
| 14 | `digital_twin_id` + `simulation_params_json` | E-IOT | **P2** | IATF §8.3.3 | Gemelo digital sin anclaje BD; simulaciones desacopladas del estado real |
| 15 | `confidence_interval_json` (P10/P50/P90 en predictions) | E-ML | **P2** | VDMA 24582 §7 | Predicciones sin banda de confianza; imposible planificación conservadora vs optimista |
| 16 | `reliability_score_pct` en `component_instances` | E-GMAO | **P2** | ISO 14224 §5.4 | Todas las instancias del mismo tipo parecen equivalentes aunque tengan historiales distintos |
| 17 | `performance_ratio_vs_nominal` | E-OPS | **P2** | IATF §8.5.1 | Degradación de rendimiento invisible hasta fallo total |
| 18 | `feat_length_consumed_pct` + `feat_regrind_ratio` (features tabla) | E-ML | **P2** | VDMA 24582 §4.2 | Las dos features más predictivas para RUL no están persistidas |
| 19 | `downtime_minutes_accumulated` (materializado) | E-GMAO + E-OPS | **P2** | ISO 14224 | Consulta O(n) hoy; necesario materializado para dashboards tiempo real |
| 20 | `degradation_label` en `ai.component_training_labels` | E-ML | **P3** | VDMA 24582 §6 | Sin labels estructurados, entrenamiento supervisado requiere ETL manual |

---

## 4. Top 10 Absolutos Críticos

**Consenso unánime del panel (4/4 votos):**

1. **`health_score_0_100` por instancia** — KPI primario visible en dashboard GMAO. Sin él, todo el esfuerzo de ML no tiene punto de entrada para el operario. Tabla: `engineering.component_instances`.

2. **`failure_mode_id` + `master.failure_modes`** — ISO 14224 obliga a taxonomía estandarizada. Sin ella, cada lifecycle_log es texto libre no agregable. Afecta directamente auditoría IATF.

3. **`intervention_type` ENUM (corrective/preventive/predictive/condition_based)** — Sin esta clasificación, el sistema no puede reportar ratio mantenimiento preventivo vs correctivo — KPI clave IATF §8.5.1.

4. **`rul_strokes_p50` con `confidence_interval_json` (P10/P90)** — El campo `predicted_value` de `ai.predictions` da un número puntual. Un modelo industrial sin intervalos de confianza produce falsas certezas. VDMA 24582 §5.1 exige incertidumbre cuantificada.

5. **Schema `iot.*` con `sensor_profiles` + `component_sensor_assignments`** — Sin estructura BD para vincular sensor físico ↔ componente, el condition monitoring no puede operar a nivel componente (solo a nivel máquina como hoy). ISO 13374 §4.2.

6. **`mtbf_strokes_nominal` + `mttr_minutes_nominal`** — Valores de ingeniería que definen la línea base de fiabilidad teórica. Permiten calcular A = MTBF/(MTBF+MTTR) por tipo de componente y compararla con la fiabilidad observada.

7. **`oee_contribution_pct` por instancia** — El motor `calc.fn_oee_engine` calcula OEE a nivel turno-máquina. Para H3, necesitamos saber cuánto está degradando el OEE un punzón concreto. Sin esto, el Operations Manager no puede cuantificar el ROI de un cambio preventivo.

8. **`ai.component_features` (tabla materializada de features)** — El feature engineering no puede hacerse en tiempo de inferencia por latencia. Las 10 features necesarias (rolling 1h/24h/7d de strokes, vibración, temperatura, ratio longitud consumida) deben estar precalculadas y fechadas para reproducibilidad.

9. **`fmeca_severity` + `fmeca_occurrence` + `fmeca_detection` (RPN)** — En un troquel con 50+ componentes, el FMECA automatizado es el único método escalable para priorizar inspecciones. Sin RPN calculado en BD, la decisión es subjetiva del jefe de taller.

10. **`root_cause_code` + `master.root_cause_taxonomy`** — ISO 14224 Annex B define jerarquía de causas (diseño, fabricación, operación, entorno). Sin ella, el análisis de recurrencia de fallos requiere lectura manual de notas de texto. Imposible en H3 con 88 cajas.

---

## 5. Veredicto Consenso del Panel

**Pregunta:** ¿BD Perfecta sin estos campos = NO posible para H3 (operación industrial)?

**Veredicto unánime 4/4: NO — BD Perfecta ≠ Posible para H3 sin estos datos.**

**Razonamiento:**

La BD actual es **GMAO Nivel 1** (trazabilidad básica correcta: lifecycle, regrind, strokes, wear_class). Para H3 — operación industrial con 88 cajas enjambre, sensores IoT edge, mantenimiento basado en condición y predicción de RUL — se necesita **GMAO Nivel 3-4**:

- **Nivel 2** (análisis de fiabilidad): requiere MTBF/MTTR, failure_mode_id, intervention_type, root_cause_code. **Bloqueados hoy.**
- **Nivel 3** (condition monitoring, ISO 13374): requiere schema `iot.*`, telemetría por componente, vinculación sensor↔instancia. **No existe.**
- **Nivel 4** (predictive maintenance, VDMA 24582): requiere features materializadas, health_score, RUL P10/P50/P90, labels de entrenamiento. **Esqueleto existe (ai.*) pero sin campos clave.**

**Impacto concreto sin resolver:**
- Un punzón que ha consumido el 85% de su allowance de rectificado y muestra vibración en tendencia ascendente: **hoy PaverOS no lo detecta**. El operario lo descubre cuando rompe y para la prensa (downtime no planificado + potencial daño al troquel completo).
- IATF §8.5.1.1 requiere evidencia de mantenimiento preventivo documentado con clasificación de intervención. **Hoy imposible sin `intervention_type`.**
- Un auditor ISO 14224 pedirá el MTBF de los punzones de tipo A. **Hoy la respuesta es: "no lo tenemos calculado".**

**Orden de implementación recomendado (ADR pendiente):**

```
Sprint 1 (P0 — 2 semanas): 
  failure_mode_id + master.failure_modes
  intervention_type en lifecycle_log
  health_score_0_100 en component_instances
  rul_strokes_p10/p50/p90 + confidence_interval_json en ai.predictions

Sprint 2 (P1 — 3 semanas):
  mtbf_strokes_nominal + mttr_minutes_nominal
  fmeca_severity/occurrence/detection (RPN)
  root_cause_code + master.root_cause_taxonomy
  oee_contribution_pct en component_instances
  Schema iot.* (sensor_profiles + component_sensor_assignments)

Sprint 3 (P2 — antes H3 hardware):
  iot.component_telemetry (time-series)
  ai.component_features (features materializadas)
  digital_twin_id + simulation_params_json
  strokes_since_last_intervention (materializado)
```

**Firman:** E-GMAO · E-OPS · E-IOT · E-ML — Concilio PaverOS 2026-05-31

---

*Generado por: Claude Sonnet 4.6 — Panel 4 Expertos — Metodología Concilio PaverOS*  
*Fuentes: 612 migraciones SQL V001–V612 · components.py (Fase 3-4) · V420 OEE engine · V453 AI predictions · V587 Tonnage Gate*  
*Normas: ISO 14224:2016 · ISO 13374:2003 · VDMA 24582:2020 · IEC 60812 · IATF 16949:2016 §8.5.1*
