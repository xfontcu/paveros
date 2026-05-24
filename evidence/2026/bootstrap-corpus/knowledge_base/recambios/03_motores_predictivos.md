---
type: knowledge_base
category: recambios
subcategory: motores_predictivos
quality_score: 4
human_validated: pending
date: 2026-05-16
related: [[README]], [[02_disparadores_y_workflows]], [[04_grietas_y_mejoras_paveros]]
---

# Motores predictivos de Recambios

## Inventario

| Motor | Path doc | Estado | Bloqueo |
|---|---|---|---|
| **MC-17** ciclo_vida_componente | `docs/motores/MC-17_ciclo_vida_componente.md` | ✅ Heredable | — |
| **MC-42** nonlinear_wear | `docs/motores/MC-42_nonlinear_wear.md` | ⚠️ Esqueleto | Sin telemetría |
| **MC-43** predictive_reorder | `docs/motores/MC-43_predictive_reorder.md` | ⚠️ Esqueleto | Sin histórico depurado |
| **MC-16** mtbf_troquel | `docs/motores/MC-16_mtbf_troquel.md` | ⚠️ PENDIENTE leer | — |
| **MC-18** inversion_troquel | `docs/motores/MC-18_inversion_troquel.md` | ⚠️ PENDIENTE leer | — |
| Weibull validation | SP + log | ✅ Framework | Falta calibración con datos reales |

## MC-17 — Ciclo de vida del componente (HEREDABLE)

### Función
Define 8 event_types canónicos del ciclo de vida + vista immutable + triggers append-only.

### 8 estados (heredados directamente en PaverOS)
1. `manufactured`
2. `installed`
3. `removed`
4. `regrind`
5. `replaced`
6. `inspected`
7. `repaired`
8. `scrapped`

### Vista canónica
`engineering.v_component_lifecycle`

### Propiedades
- Immutable
- Append-only
- Triggers INSTEAD OF UPDATE/DELETE bloquean modificación
- Hash chain SHA-256 (precedente: `security.notary_validations`)

### Heredabilidad PaverOS
**Patrón TEMPLATE reutilizable** para otros dominios:
- Máquinas (machine_lifecycle_log)
- Herramientas (tool_lifecycle_log)
- Utillajes control (fixture_lifecycle_log)
- Etc.

## MC-42 — Desgaste no-lineal (esqueleto sin datos)

### Fórmula del motor

```
wear_predicted = strokes × (1 + T_factor) × (1 + HRC_factor) × v^factor / (1 + lubricacion_factor)
```

Donde:
- `strokes` = golpes acumulados
- `T_factor` = factor temperatura (más caliente = más desgaste)
- `HRC_factor` = factor dureza chapa (más dura = más desgaste)
- `v` = velocidad estampación
- `lubricacion_factor` = factor lubricación (más lubricado = menos desgaste)

### Inputs necesarios (parte FALTA)

| Input | Fuente | Estado |
|---|---|---|
| `strokes` | `engineering.component_instances.total_strokes_used` | ✅ Existe |
| `T_factor` | `telemetry.machine_temperature` | ❌ NO existe |
| `HRC_factor` | `production.material_batch.hrc_value` | ⚠️ Parcial |
| `v` | Configuración prensa o telemetría | ⚠️ Parcial |
| `lubricacion_factor` | Telemetría caudal lubricación | ❌ NO existe |
| `vibracion_readings` | `telemetry.vibration_readings` | ❌ NO existe |

### Vista predictiva
`engineering.v_nonlinear_wear_prediction`

### Estado real
- Fórmula implementada en BD
- Modelo entrenado con datos sintéticos
- **Sin telemetría real → predicción no calibrada**

### Plan PaverOS
1. Sprint hardware IoT
2. Ingesta telemetría
3. Calibración modelo con datos reales 90 días mínimo
4. Validación A/B vs Min-Max estático

## MC-43 — Predictive Reorder

### Lógica

```python
if life_remaining_strokes < (lead_time_supplier_days × avg_strokes_per_day):
    generate_draft_purchase_order()
    require_HITL_approval(roles=[9, 25, 27])  # Logística + Compras + Mantenimiento
```

### Stored Procedure
`sp_predictive_reorder` ejecutado por job nocturno o on-demand

### HITL obligatorio (NORMA INVIOLABLE)
- Rol 9 (Logística): valida stock disponible + ubicación
- Rol 25 (Compras): valida proveedor + precio + condiciones
- Rol 27 (Mantenimiento): valida criticidad + alternativa

### Estado actual
- SP existe y funciona con histórico
- Genera drafts coherentes
- **Falta**: integración con telemetría real (depende MC-42 calibrado)
- **Falta**: política de "auto-aprobación" para casos triviales (¿stock crítico? ¿bajo coste?)

### Plan PaverOS
- Mantener SP + workflow HITL
- Añadir tabla `commercial.purchase_orders.draft_status` + audit trail aprobación
- Notificación push a 3 roles cuando draft generado
- Histórico de aprobaciones para calibrar modelo decisión humano

## Weibull validation log

### Función
Framework para validar distribución Weibull (β shape, η scale) de vida útil componentes.

### Tabla
`maintenance.weibull_validation_log` (mig152)

### Uso
- Por cada componente con datos suficientes (N > 30 instancias scrappeadas):
  - Ajustar Weibull a tiempos de fallo
  - Estimar β (forma) y η (escala vida característica)
  - Calcular MTBF + B10 life
- Calibración continua: cada nueva muerte componente actualiza estimación

### Estado
- Framework BD existe
- Endpoints `POST /spare_parts/weibull/validate`
- **Falta**: datos reales suficientes (mayoría componentes < 30 muertes registradas)

## Patrón "IA propone, humano decide" en motores predictivos

### Norma constitucional [[normas-oro-paveros]]

Todos los motores predictivos generan **propuestas**, no acciones:

1. MC-42 → predicción wear (NO modifica nada)
2. MC-43 → draft purchase order (NO compra automáticamente)
3. Weibull → estimación distribución (NO desecha componentes automáticamente)
4. Stock min-max dinámico → sugerencia ajuste (humano confirma)

### Tablas destino propuestas
- `ai.action_proposals` (existe en schema ai) con type:
  - `wear_alert` (componente próximo límite)
  - `reorder_recommendation` (recompra)
  - `scrap_recommendation` (desechar componente)
  - `min_max_adjustment` (ajustar stock min/max)

## Decisiones pendientes Director sobre motores

Ver [[06_decisiones_pendientes]] sección "Motores predictivos":

1. ¿Quién es responsable de calibrar MC-42 con datos reales cuando lleguen?
2. ¿Política de auto-aprobación: hay casos triviales para los que HITL es overkill?
3. ¿Roles 9/25/27 son los correctos para HITL reorder o falta alguien?
4. ¿Weibull se aplica por Smart-Code (todas instancias juntas) o por instancia individual?

Ver también [[02_disparadores_y_workflows]] (Disparador #5 usa estos motores), [[04_grietas_y_mejoras_paveros]] (qué falta).
