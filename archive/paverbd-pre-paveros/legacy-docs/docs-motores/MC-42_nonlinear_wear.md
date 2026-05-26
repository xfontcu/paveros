# MC-42: Nonlinear Wear Prediction

**Motor de Cálculo:** MC-42
**Tribunal:** 3 — Troqueles y Mantenimiento
**Versión:** V27 (2026-05-12)
**Engine code:** `NONLINEAR_WEAR`

---

## 1. IDENTIDAD

| Campo | Valor |
|---|---|
| **Nombre** | Modelo de Desgaste No Lineal |
| **Objeto SQL** | `engineering.v_nonlinear_wear_prediction` (Vista) |
| **Schema** | `engineering` |
| **Engine type** | `view` |
| **Refresh mode** | `realtime` |
| **IATF clause** | 8.5.1.3 |
| **Propósito** | Predice el desgaste acumulado de un componente de troquel aplicando un modelo no lineal (potencia + tratamientos térmicos) en lugar del proxy lineal "strokes consumidos". Los factores son temperatura del taller, dureza HRC del material trabajado, lubricación y velocidad de prensa. Da una estimación más realista del fin de vida útil. |

---

## 2. ENTRADAS

| Fuente | Uso |
|---|---|
| `engineering.die_components.total_strokes_lifetime` | Strokes acumulados |
| `engineering.die_wear_counters.total_hits` | Histórico granular |
| `engineering.wear_model_params` | Coeficientes del modelo (factor_temperatura, factor_dureza, factor_lubricacion, factor_velocidad) |
| `engineering.process_parameters.lubrication_amount_ml` | Lubricación real |
| `telemetry.daily_summaries` | Temperatura promedio del taller |

---

## 3. FÓRMULA MOLECULAR (resumen)

```
wear_predicted = total_strokes_lifetime
                 * (1 + factor_temperatura * (T - T_ref))
                 * (1 + factor_dureza * (HRC_material - HRC_ref))
                 * pow(velocidad_normalizada, factor_velocidad)
                 / (1 + factor_lubricacion * lubricacion_ratio)

life_remaining_strokes = sharpen_limit_strokes - wear_predicted
```

Si `life_remaining_strokes < threshold` → alerta a `MC-43` (PREDICTIVE_REORDER).

---

## 4. CAMPOS DE SALIDA

- `predicted_wear_strokes` — desgaste predicho (no lineal)
- `linear_wear_strokes` — comparativa lineal (proxy clásico)
- `divergence_pct` — cuánto difiere la predicción no lineal del proxy lineal
- `life_remaining_strokes` — strokes que faltan hasta `sharpen_limit`
- `confidence` — `HIGH/MEDIUM/LOW` según número de muestras y volatilidad

---

## 5. DEPENDENCIAS

- **Alimenta a:** `MC-16` (MTBF), `MC-43` (PREDICTIVE_REORDER), `DIE_TCO`.
- **Consume:** `MC-17` (ciclo vida componente).

---

## 6. INVARIANTES IMPLICADOS

- INV-021 (quantities sin negativos).
- INV-DOC-100 (todas las columnas documentadas).

---

## 7. EXPERTO RESPONSABLE

**Rol 7 (Mantenimiento Predictivo)** + **Rol 13 (Procesos Estampación)**.

---

## 8. NOTAS

- Creado en migración `152_calculation_engines.sql` línea 430.
- **Gap conocido (Anexo D auditoría 2026-05-12):** falta ingesta de datos de vibración IoT para refinar el modelo. Tabla `telemetry.vibration_readings` propuesta pero no creada.
- La Biblia Mecanizados §5 ya menciona "Motor Predictivo (Caja 16)" — este motor cumple esa función.
