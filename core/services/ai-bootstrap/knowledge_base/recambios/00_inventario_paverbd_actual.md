---
type: knowledge_base
category: recambios
subcategory: inventario_paverbd_actual
quality_score: 5
human_validated: pending
date: 2026-05-16
source: "Agente Sonnet barrido exhaustivo F:/PaverBD/production/"
related: [[README]], [[01_modelo_conceptual]], [[04_grietas_y_mejoras_paveros]]
---

# Inventario PaverBD actual — Dominio Recambios

**Estado**: VERIFICADO por agente Sonnet contra archivos reales y migraciones. Esta es la realidad de PaverBD hoy.

## 15 Tablas BD del dominio Recambios

### Schema `maintenance` (8 tablas)

| Tabla | Propósito | Migración origen | Estado |
|---|---|---|---|
| `spare_part_inventory` | Master recambios con Smart-Coding V6.4 | 131 (V6.4 comprehensive) | ✅ Activa |
| `spare_part_movements` | Kardex entrada/salida | Ampliada en 179 | ✅ Activa |
| `spare_part_minimum_stock` | Min-Max estático stock | Pre-179 | ⚠️ Sin estacionalidad |
| `sharpening_records` | Registro afilados con FK `spare_part_id` | 180 (mig nueva) | ✅ Pero sin `grinding_offset` |
| `component_lifecycle_log` | Eventos ciclo vida MC-17 immutable | 131 | ✅ Append-only |
| `inventory_cycle_counts` | Conteos por zona | Mejorada 179 | ✅ |
| `spare_obsolescence_reviews` | Obsolescencia detectada | 179 (nueva) | ✅ |
| `weibull_validation_log` | Validaciones Weibull predictivos | 152 (nueva) | ✅ |

### Schema `engineering` (4 tablas relacionadas)

| Tabla | Propósito | Migración | Estado |
|---|---|---|---|
| `component_instances` | **Instancias físicas con `barcode_id` immutable + `current_length_mm`** | 131 | ✅ Cuaderno vida instancia |
| `die_components` | Definición genómica componentes troquel | 004 + 131 | ⚠️ `normalized_component_id` mostly NULL |
| `component_interchangeable` | Intercambiabilidad cross-troquel + aprobación | 179 (10 cols nuevas) | ✅ Nueva infra |
| `dies` | Troqueles padre | 004 | ✅ Fundamental |

### Schema `quality` (1 tabla relacionada)

| Tabla | Propósito | Migración | Estado |
|---|---|---|---|
| `certificates` (con FK `spare_part_id`) | IATF certificados recambios | 180 (FK añadida) | ✅ |

### Schema `production` (1 tabla relacionada)

| Tabla | Propósito | Migración | Estado |
|---|---|---|---|
| `downtime_events` (con `spare_related` + `spare_part_id`) | Paradas vinculadas a recambio (auto-consume) | 179 (5 cols nuevas) | ✅ |

### Schema `master` (1 tabla relacionada)

| Tabla | Propósito | Migración | Estado |
|---|---|---|---|
| `normalized_components` | Catálogo componentes normalizados estándar | Pre-187 | ⚠️ **Duplicación EN/ES sin resolver** (spring/muelle, screw/tornillo) |

## Backend modular `/spare_parts/` (17 módulos, ~35 endpoints)

**Path**: `F:/PaverBD/production/backend/app/api/routes/spare_parts/`

### Inventario módulos

| Módulo | Endpoints clave | Dependencia BD |
|---|---|---|
| `__init__.py` | Router assembly | Importa 9 módulos |
| `stock.py` | `GET/POST /spare_parts/inventory`, movements | `spare_part_inventory` |
| `consumption.py` | `POST /spare_parts/consume` (kiosk + WO auto) | `spare_part_movements` |
| `wear.py` | `GET /spare_parts/{id}/wear`, life remaining | `component_instances.current_length_mm` |
| `weibull.py` | `POST /spare_parts/weibull/validate` | `weibull_validation_log` |
| `obsolescence.py` | `GET/POST /spare_parts/obsolescence` | `sp_detect_obsolescence` SP |
| `sharpening.py` | `POST /spare_parts/sharpen` + min_safe_length | `sharpening_records` |
| `reorder.py` | `POST /spare_parts/reorder` (draft PO) | `sp_predictive_reorder` SP (MC-43) |
| `dashboard.py` | `GET /spare_parts/lifecycle-status` | `v_spare_lifecycle_status` view |
| `quality.py` | Quality hold + release | `certificates` |
| **`kiosk.py`** | **One-click QR check-out** | `KioskSpareMove` schema |
| `interchange.py` | Intercambiabilidad + aprobación | `component_interchangeable` |
| `locations.py` | Gestión ubicaciones | `locations` (Spec_Recambios v1.5) |
| `lots_certs.py` | Lotes + certificados | `quality.certificates` |
| `cycle_counts.py` | Conteos por zona | `inventory_cycle_counts` |
| `cost.py` | Costing live `cost_total_live_eur` computed | `spare_part_cost_entries` |
| `analytics.py` | Reportes consumo/stock | Vistas dimensionales (mig174) |
| `rules.py` | Min-Max estático | ⚠️ Sin integración MC-13 |

**Total endpoints**: ~35 operativos (comentado en `spare_parts.py.bak_pre_split` línea 3)

## Vistas BD (consultables)

- `engineering.v_component_lifecycle` — vista canónica ciclo vida (8 event_types)
- `v_spare_lifecycle_status` — estado actual cada spare
- `v_nonlinear_wear_prediction` — predicción wear MC-42
- Vistas dimensionales en migración 174

## Stored Procedures clave

- `sp_detect_obsolescence` — detección automática obsolescencia
- `sp_predictive_reorder` — MC-43 genera draft PO si `life_remaining < lead_time × strokes/día`
- Procedures Weibull (validación + ajuste)

## Triggers de blindaje (Spec v1.5)

- `TR_PreventUnsafeInstallation` — bloquea instalación si `current_length < minimum_safe_length`
- `TR_ValidateScrap` — exige razón en `scrap_reasons` antes de scrappear

## Migraciones cronológicas dominio Recambios

| Migración | Fecha aprox | Concepto |
|---|---|---|
| 131 | 2026-03-?? | Repuestos V6.4 comprehensive (Smart-Coding) |
| 152 | 2026-04-?? | Weibull validation log |
| 174 | 2026-04-?? | Vistas dimensionales |
| 179, 179b, 179c | 2026-05-?? | Ampliación movements + interchange + cycle counts + obsolescence + auto-consume downtime |
| 180 | 2026-05-?? | spare_lifecycle blindaje (FK sharpening + certificates + 7 GAPs cerrados) |
| 181 | 2026-05-?? | Refinamiento |
| 187 | 2026-05-?? | Componentes normalizados + adjuntos |
| 246 | 2026-05-?? | Última identificada |

## Resumen ejecutivo: ¿qué está implementado?

### ✅ FUNCIONA hoy
- Smart-Coding V6.4 (codificación componentes)
- Kardex movimientos
- Afilados con FK
- Ciclo vida MC-17 immutable (8 event_types)
- Auto-consume desde OT producción
- Intercambiabilidad cross-troquel
- Conteos cíclicos por zona
- Detección obsolescencia
- Certificados IATF con FK
- Costing live computed
- Kiosk One-Click (lógica backend, sin hardware)
- Triggers blindaje seguridad
- Weibull validation framework

### ⚠️ ESQUELETO sin datos
- MC-42 wear no-lineal (sin telemetría IoT vibración)
- MC-43 predictive reorder (sin histórico depurado)
- Min-Max stock (estático, sin estacionalidad)
- Predictivo IA general (sin training data limpio)

### ❌ NO existe
- `telemetry.vibration_readings` (bloquea disparador #2 IoT)
- `grinding_offset_mm` en `component_instances` (Rol 26 lo pidió)
- Taxonomía formal recambio/consumible/herramienta
- Regla automática de desecho (cuándo se decide scrap)
- Hardware Edge en planta (QR readers, bluetooth, edge caching)

## Resumen sobre las grietas Análisis Destructivo Feb 2026

| Grieta | Estado tras V228-V248 |
|---|---|
| 1.1 Duplicidad clientes (`commercial.customers` ↔ `crm.customers`) | PENDIENTE verificar |
| 1.2 Duplicidad piezas (`engineering.products` ↔ `engineering.parts`) | PENDIENTE verificar |
| 1.3 Identidad débil DMS (`digital_assets.uploaded_by NULL`) | PENDIENTE verificar |
| 1.5 Troquel sin pieza obligatoria | PENDIENTE verificar |
| Específicas Recambios (Fase 02) — 11 críticas | Ver [[04_grietas_y_mejoras_paveros]] |

Ver también [[01_modelo_conceptual]] (Smart-Coding + ciclo vida), [[02_disparadores_y_workflows]] (5 disparadores estado).
