# MC-40: Auto-Learning Rate Factors

**Motor de Cálculo:** MC-40
**Tribunal:** 1 — Costes y Rentabilidad
**Versión:** V27 (2026-05-12)
**Engine code:** `AUTOLEARN_RATES`

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Auto-Learning Rate Factors |
| **Objeto SQL** | `costing.sp_autolearn_rate_factors` (Stored Procedure) |
| **Schema** | `costing` |
| **Engine type** | `stored_procedure` |
| **Refresh mode** | `event_driven` |
| **IATF clause** | 8.5.1.1 |
| **Propósito** | Recalibra automáticamente los factores de tarifa máquina/operario a partir del histórico real de fases cerradas. Cuando el sistema detecta sesgo sistemático (real > estimado en más de un X% durante N fases) ajusta los `machine_rate_factors` para que las estimaciones futuras converjan a la realidad observada. |

---

## 2. ENTRADAS

| Fuente | Uso |
|---|---|
| `maintenance.phase_time_logs` | Histórico de duraciones reales por fase |
| `maintenance.of_component_phases` | `estimated_minutes` (denominador del sesgo) |
| `costing.machining_rate_factors` | Factores actuales (objeto de actualización) |
| `costing.rate_factor_feedback` | Feedback humano que puede vetar el ajuste automático |

---

## 3. ALGORITMO (resumen)

1. Para cada `phase_type_id` con ≥ N (umbral configurable) fases cerradas en los últimos T días:
   - Calcular sesgo = AVG(actual_minutes - estimated_minutes) / AVG(estimated_minutes).
   - Si |sesgo| > threshold (default 15%), proponer ajuste al factor correspondiente.
2. Si existe veto humano en `rate_factor_feedback` para ese phase_type_id, abortar.
3. Aplicar ajuste suavizado (EMA, alpha ≈ 0.3) sobre `machining_rate_factors`.
4. Registrar evento en `dome_core.engine_execution_log` con `success`, `avg_exec_ms`, sesgo anterior y nuevo.

---

## 4. SALIDAS

- Actualiza `costing.machining_rate_factors.factor_value`.
- Inserta fila en `dome_core.engine_execution_log` con resultado.
- Si activa veto: registra evento en `nexus.global_priority_queue` para revisión humana.

---

## 5. DEPENDENCIAS

- **Alimenta a:** `GCT_HOURLY_RATE` (MC-04), `DIE_TCO`, MC-06 — todos los motores de coste leen los factores actualizados en la siguiente ejecución.
- **Consume:** `phase_time_logs.duration_minutes` (calculado por trigger `trg_ptl_autocalc_cost_on_close`).

---

## 6. INVARIANTES IMPLICADOS

- INV-019 (snapshot tarifa máquina inmutable) — el ajuste NO modifica filas históricas, solo recalibra el factor vigente para sesiones futuras.
- INV-039 (CHR > 0) — el factor calculado nunca produce tarifa ≤ 0.

---

## 7. EXPERTO RESPONSABLE

**Rol 21 (Analista Financiero ROI)** + **Rol 33 (CAD/CAM)** — combinación de feedback técnico y financiero.

---

## 8. NOTAS

- Creado en migración `152_calculation_engines.sql` línea 552.
- Hasta V375 era **invisible** en la documentación de motores (no tenía ficha MC). Cubierto por esta ficha V27.
- El motor se ejecuta event-driven: triggers de cierre de fases lanzan evento que activa el SP cuando se acumulan suficientes datos.
