---
type: knowledge_base
category: recambios
subcategory: disparadores_workflows
quality_score: 5
human_validated: pending
date: 2026-05-16
related: [[README]], [[00_inventario_paverbd_actual]], [[03_motores_predictivos]]
---

# 5 Disparadores de Recambios + Workflows end-to-end

## Visión general

PaverBD detectó 5 disparadores activos hoy que originan necesidad de recambio. Director confirmó 2026-05-15. Estado verificado por agente Sonnet 2026-05-16:

| # | Disparador | Estado | Bloqueo |
|---|---|---|---|
| 1️⃣ | Mantenedor detecta fallo | ✅ Operativo | — |
| 2️⃣ | Alarma IoT automática | ❌ Bloqueado | `telemetry.vibration_readings` NO existe |
| 3️⃣ | Orden producción auto-consume | ✅ Operativo | — |
| 4️⃣ | Calendario preventivo | ⚠️ Esqueleto | Min-Max sin estacionalidad |
| 5️⃣ | Predictivo IA (Weibull) | ⚠️ Esqueleto | Sin datos IoT reales |

## Disparador #1 — Mantenedor detecta fallo (reactivo)

### Flujo end-to-end actual
```
1. Mantenedor en planta detecta fallo (pieza producida no conforme, sonido anómalo, golpes, etc.)
       ↓
2. Mantenedor abre OT (Orden de Trabajo) desde tablet/terminal
       ↓
3. Sistema sugiere: ¿cuál recambio necesitas? (auto-completado desde catálogo + smart-code)
       ↓
4. Mantenedor escanea QR del recambio que va a usar (kiosk.py)
       ↓
5. POST /spare_parts/movement → spare_part_movements (salida)
       ↓
6. Sistema actualiza:
   - spare_part_inventory.current_stock -= 1
   - component_lifecycle_log: evento 'removed' del componente viejo
   - component_lifecycle_log: evento 'installed' del componente nuevo
   - downtime_events.spare_part_id (vinculación)
   - work_orders.actual_consumption
       ↓
7. Si stock < min_qty → trigger reorder (manual o predictivo)
```

### Tablas y endpoints involucrados
- `maintenance.spare_part_movements` (kardex)
- `production.work_orders`
- `engineering.component_lifecycle_log`
- `production.downtime_events.spare_part_id`
- Endpoint: `POST /spare_parts/movement` (mig179)

### Estado: ✅ OPERATIVO

## Disparador #2 — Alarma IoT automática

### Flujo end-to-end propuesto (NO IMPLEMENTADO)
```
1. Sensor vibración en prensa detecta patrón anómalo (frecuencia, amplitud)
       ↓
2. IoT gateway publica a telemetry.vibration_readings (NO EXISTE)
       ↓
3. Stream processor analiza señal vs baseline machine-learning
       ↓
4. Si anomalía supera threshold → genera evento downtime_events tipo 'iot_alert'
       ↓
5. Sistema correlaciona: ¿qué componente del troquel actual probablemente?
       ↓
6. Notificación push a mantenedor + sugerencia recambio preventivo
       ↓
7. Mantenedor acepta o descarta + flujo Disparador #1
```

### Bloqueo crítico
- ❌ Tabla `telemetry.vibration_readings` NO EXISTE
- ❌ Sin gateway IoT desplegado en planta
- ❌ Sin baseline ML entrenado (necesita histórico telemetría)

### Plan PaverOS
- Sprint 0: hardware IoT (sensores Brankamp PROKOS PK4U mencionados en MDCT 4.3.31)
- Sprint 1: ingesta `telemetry.vibration_readings` con TimescaleDB-style particionado
- Sprint 2: stream processor (Kafka? Service Broker? Edge?)
- Sprint 3: modelo ML baseline + threshold dinámico

## Disparador #3 — Orden producción auto-consume

### Flujo end-to-end actual
```
1. Producción crea OF (Orden de Fabricación) con troquel asignado
       ↓
2. Sistema lee BOM expandida del troquel + lista consumibles esperados
       ↓
3. Al iniciar OF (firma biométrica Token de Vida):
   - Bloquea stock necesario (reserved)
   - Crea downtime_events anticipados (mantenimientos preventivos)
       ↓
4. Durante OF activa, si se consume componente:
   - POST /spare_parts/auto-consume (mig179)
   - spare_part_movements automático
   - downtime_events.spare_related = TRUE
       ↓
5. Al cerrar OF:
   - Reconciliación: ¿stock consumido vs esperado?
   - Si discrepancia → ticket ACR (Análisis Causa Raíz) — BIBLIA_MECANIZADOS sec 7
```

### Tablas y endpoints
- `production.work_orders` (OF)
- `production.downtime_events.spare_related`
- `maintenance.spare_part_movements`
- Endpoint: `POST /spare_parts/auto-consume` (mig179)

### Estado: ✅ OPERATIVO

## Disparador #4 — Calendario preventivo

### Flujo end-to-end actual
```
1. Componente acumula golpes (incrementado por OF cerradas)
       ↓
2. Cada noche: job verifica si componente próximo a límite preventivo
       ↓
3. Si componente.total_strokes_used > preventive_threshold:
   - Genera alerta calendario
   - Sugiere reemplazo en próxima ventana mantenimiento
       ↓
4. Mantenedor recibe en su bandeja
       ↓
5. Acepta/aplaza/rechaza
```

### ⚠️ Grieta operativa (Rol 9 Logística)
> *"El 'Min-Max' es estático. No tiene en cuenta la 'Estacionalidad de Rotura'. Hay meses con materiales más duros que rompen más punzones."*

### Mejora PaverOS
- Vincular `spare_part_minimum_stock` con **Motor 13 (Estampación Dinámica)**
- Min-Max DINÁMICO basado en:
  - Golpes previstos próximos 30 días (desde planning Comercial)
  - Material de la chapa estampada (duro vs blando)
  - Estacionalidad histórica (winter spike, etc.)

### Tablas
- `maintenance.spare_part_minimum_stock` (estático actual)
- `engineering.component_instances.total_strokes_used`

### Estado: ⚠️ ESQUELETO (estático sin estacionalidad)

## Disparador #5 — Predictivo IA (Weibull + MC-42 wear)

### Flujo end-to-end propuesto
```
1. Motor MC-42 calcula desgaste no-lineal por instancia:
   wear_predicted = strokes × (1+T_factor) × (1+HRC_factor) × v^factor / (1+lubricacion_factor)
       ↓
2. Modelo Weibull estima distribución vida útil (β shape, η scale)
       ↓
3. Cuando life_remaining_strokes < lead_time_proveedor × strokes_per_day:
   - Motor MC-43 genera draft PO automático
       ↓
4. HITL obligatorio: Roles 9 + 25 + 27 validan draft
       ↓
5. Si aprobada → orden compra → cuando llega → estado 'manufactured' + Quality_Hold
       ↓
6. Calidad libera → released_by_quality = TRUE
       ↓
7. Disponible para ser usado (Disparador #1 o #3)
```

### Modelo predictivo
- `weibull_validation_log` (validaciones del modelo vs realidad — calibración continua)
- `v_nonlinear_wear_prediction` (vista predictiva)
- SP `sp_predictive_reorder` (genera draft PO)

### ⚠️ Bloqueo
- Modelo entrenado con datos sintéticos / históricos limitados
- Sin telemetría real (Disparador #2 bloqueado) → motor no se calibra bien
- HITL siempre obligatorio (norma de oro IA propone, humano decide)

### Estado: ⚠️ ESQUELETO

## Estado consolidado de los 5 disparadores

```
Estado infra hoy:
  ✅✅✅⚠️⚠️
  1  2  3  4  5
  ↑     ↑
  └─────┴──── operativos
        ↑
        ❌ bloqueado (IoT no existe)
            ↑  ↑
            └──┴── esqueleto (sin datos)
```

## Prioridad PaverOS Fase 1

| Sprint | Prioridad | Disparador |
|---|---|---|
| Sprint 1 | P0 | #1 + #3 ya operativos → solo refinamiento UI Kiosk (Edge hardware) |
| Sprint 2 | P1 | #4 vincular Min-Max con Motor 13 (estacionalidad dinámica) |
| Sprint 3 | P1 | Sprint 0 hardware IoT + crear `telemetry.vibration_readings` |
| Sprint 4 | P2 | #2 stream processor IoT |
| Sprint 5 | P2 | #5 calibrar predictivo con datos IoT reales |

Ver también [[03_motores_predictivos]] (detalles MC-42 + MC-43 + Weibull), [[04_grietas_y_mejoras_paveros]] (qué falta para que disparadores funcionen al 100%).
