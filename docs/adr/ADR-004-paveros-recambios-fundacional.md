# ADR-004 — PaverOS Fase 1 Recambios — Arquitectura Fundacional

- **Status:** `implemented_v1` — DESPLEGADO PROD 2026-05-17 por Xavier Fontcuberta (V001-V008 ejecutados en PaverBD, 5/5 invariantes PASS)
- **Firma textual literal:** *"Firmo ADR-004 fundacional PaverOS Recambios, con la posibilidad de realizar mejoras en el futuro"*
- **Fecha decisión:** 2026-05-16
- **Fecha firma:** 2026-05-17
- **Autor(es):** Opus (análisis + redacción) + 47 expertos del Concilio (dictamen) + Xavier Fontcuberta (Director, 23 decisiones tomadas)
- **Cláusula evolutiva:** Director reserva derecho a mejorar/extender el ADR mediante ADRs derivados (ADR-004.1, ADR-004.2, etc.) o supersede formal (ADR-XXX `supersede ADR-004`). Cambios sustantivos NO retroactivos — sprints en curso bajo este ADR no se retrabajan.
- **Concilio relevante:** Rol 1 Arquitecto, Rol 8 Calidad, Rol 9 Logística, Rol 13 Procesos, Rol 15 Ingeniería, Rol 24 Calidad Automotriz IATF, Rol 26 Mecanización, Rol 27 Mantenimiento, Rol 29 Calidad Externo
- **Drop / sunset date:** N/A (decisión permanente arquitectura PaverOS)

## Contexto y problema

PaverBD (BD actual) presenta 7 grietas críticas detectadas en Análisis Destructivo del Concilio 45 expertos (Feb 2026, `Fase_03_Engineering_Commercial.txt`) + 11 grietas específicas en dominio Recambios (`Fase_02_Recambios_Troqueles.txt`). Estado oficial: "PROTOTIPO FUNCIONAL NO APTO PARA PRODUCCIÓN. Requiere V2.0".

El Director declara 2026-05-16:
> "queremos mejorar PAverBD en PaverOS, vamos a continuar hablando de gestion de recambios"
> "vamos a empezar a construir toda la bd ahora ya"

Decisión: **PaverOS = nueva BD desde cero que hereda lo bueno de PaverBD + corrige grietas + cumple 7 Leyes Protección "Error Cero" + diseñada para 50 años** (norma constitucional [[../../../../C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/feedback_paveros_vs_paverbd_constitutional.md]]).

Fase 1 (alcance de este ADR): **dominio RECAMBIOS** únicamente. Otros dominios en ADRs posteriores.

## Decision drivers

1. **Obligación IATF 16949** §7.5.3, §7.1.5, §8.5.2.1, §8.5.6.1 (trazabilidad, MSA, recall, control cambios)
2. **Norma constitucional Zero-Typing** ([[../../../../C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/feedback_zero_typing_constitutional.md]])
3. **Norma constitucional IA ubicua aprendiendo** ([[../../../../C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/feedback_ia_ubicua_aprendiendo.md]])
4. **Norma de oro PaverOS**: automatización máxima + IA propone humano decide ([[../../../../C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/feedback_normas_oro_paveros.md]])
5. **7 Leyes Protección "Error Cero"** (BIBLIA_MECANIZADOS V26)
6. **Heredabilidad confirmada** del schema PaverBD (Smart-Coding V6.4, MC-17 ciclo vida, MC-42/43 motores)
7. **Camino B aprobado**: arrancar con dropdowns, hardware QR después
8. **21 decisiones cerradas con Director** 2026-05-16 (ver sección "Decisión")

## Opciones consideradas

1. **Opción A — Parchear PaverBD** in-situ: cerrar las grietas con migrations incrementales sobre la BD actual.
2. **Opción B — Crear PaverOS desde cero**: nueva BD, nuevas tablas, heredando lo bueno + corrigiendo grietas, migración progresiva.
3. **Opción C — Híbrido**: PaverOS lee de PaverBD inicialmente, refactoriza poco a poco.

## Decisión

**Elegida: Opción B — PaverOS desde cero, Fase 1 Recambios primero**

Razón corta: las grietas estructurales son demasiado profundas (duplicidades, FK rotos, identidad débil, codificaciones divergentes) para parchear. Mejor diseñar limpio una vez heredando 70% bueno de PaverBD + 21 decisiones del Director.

## Decisiones específicas (21 cerradas con Director 2026-05-16)

| # | Decisión | Respuesta Director | Archivo decision_rationale |
|---|---|---|---|
| 1 | 8 estados MC-17 cubren ciclo vida recambio | "si" | `2026-05-16_estados_ciclo_vida_recambio.md` |
| 2 | 4 categorías formales BD: recambio/consumible/herramienta/utillaje_control | "si" | `2026-05-16_taxonomia_4_categorias.md` |
| 3 | Cada categoría su propio ciclo (no comparten) | "no, el utillaje de control tiene la misma vida util que la pieza que se estampa" | `2026-05-16_ciclos_vida_por_categoria.md` |
| 4 | Utillaje control se retira AUTOMÁTICAMENTE cuando pieza se da de baja | "si" | `2026-05-16_utillaje_retirada_automatica.md` |
| 5 | Consumibles distinguir DIRECTOS (lote fabricante) vs INDIRECTOS (lote compra) | "si, los indirectos por lote de compra" | `2026-05-16_consumibles_directos_vs_indirectos.md` |
| 6 | Herramientas: 3 estados (comprado/afilado/desechado) | "no, comprado, afilado y desechado" | `2026-05-16_herramientas_3_estados.md` |
| 7 | Herramientas: solo stock agregado + preparado para barcode individual futuro | "solo stock, aunque podemos dejarlo preparado para que tenga un codigo único" | `2026-05-16_herramientas_stock_agregado_preparado.md` |
| 8 | Consumibles: 4 estados (recibido/abierto/agotado/caducado) | "no, recibido, abierto, agotado, caducado" | `2026-05-16_consumibles_4_estados.md` |
| 9 | Auto-scrap si current_length < minimum_safe (sin intervención humana) | "si" | `2026-05-16_auto_scrap_por_seguridad.md` |
| 10 | Quality_Hold default todo recambio nuevo hasta liberación Calidad | "si" | `2026-05-16_quality_hold_default.md` |
| 11 | Quality_Hold también consumibles directos + herramientas calibre + utillajes control | "si" | `2026-05-16_quality_hold_extensible.md` |
| 12 | Regrind bloquea evento si no se proporciona nueva medición | "si" | `2026-05-16_grinding_update_obligatorio.md` |
| 13 | manufacturer_id NOT NULL desde día 1 (sin NULL transitorio) | "es obligatorio" | `2026-05-16_manufacturer_id_obligatorio.md` |
| 14 | Certificado calidad obligatorio para recambios externos | "si" | `2026-05-16_certificado_calidad_externo_obligatorio.md` |
| 15 | Tabla reconciliación Smart-Code interno ↔ MDCT contractual | "si" | `2026-05-16_reconciliacion_smart_code_mdct.md` |
| 16 | Min-Max stock manual decidido por Responsable Mantenimiento Troqueles (NO automatizado) | "no, lo coloca el responsable de mantenimiento de troqueles" | `2026-05-16_minmax_manual_responsable_mantenimiento.md` |
| 17 | Préstamos cross-empresa permitidos y auditables | "si" | `2026-05-16_prestamo_cross_empresa.md` |
| 18 | Fecha límite devolución obligatoria en préstamos | "si" | `2026-05-16_prestamo_fecha_limite_obligatoria.md` |
| 19 | IA sugiere intercambiabilidad cross-troquel por similitud; Ingeniería aprueba | "si" | `2026-05-16_ia_sugiere_intercambiabilidad.md` |
| 20 | Zero-Typing constitucional: empleados solo seleccionan de maestros (norma global) | "los empleados no escriben nada solo seleccionan datos de tablas maestras" | `feedback_zero_typing_constitutional.md` (memoria) |
| 21 | Bloqueo de operación si dato no en maestro + escalado automático al responsable | "bloquea la operación, y avisa al responsable para que lo solucione" | `2026-05-16_bloqueo_y_escalado_automatico.md` |
| 22 | Camino B: arrancar con dropdowns sin esperar Hardware QR | "vamos a empezar a construir toda la bd ahora ya" | `2026-05-16_empezar_construccion_paveros_ya.md` |
| 23 | Fase 1 alcance: SOLO dominio Recambios primero | "si" | (este ADR) |

## Matriz de reutilización PaverBD → PaverOS

**Principio**: PaverOS HEREDA lo bueno de PaverBD (70-80%) + EXTIENDE para cerrar grietas + crea NUEVO solo lo que no existía.

### Schema `maintenance.*`

| Tabla PaverBD | Acción PaverOS | Justificación |
|---|---|---|
| `spare_part_inventory` (Smart-Code V6.4) | **HEREDA** sin cambios | Patrón #1 heredable (Concilio 2026-02-12) |
| `spare_part_movements` (Kardex) | **HEREDA** sin cambios | Funciona OK |
| `spare_part_minimum_stock` | **REEMPLAZA** por `master.minimum_stock_levels` | Decisión 16: añadir role enforcement + versionado append-only |
| `sharpening_records` (mig180) | **EXTIENDE** | Decisión 12: añadir `new_current_length_mm`, `measured_with_tool_id` obligatorios |
| `component_lifecycle_log` (MC-17 immutable) | **HEREDA** sin cambios | Patrón #2 heredable (8 estados validados decisión 1) |
| `inventory_cycle_counts` (mig179) | **HEREDA** sin cambios | — |
| `spare_obsolescence_reviews` (mig179) | **HEREDA** sin cambios | — |
| `weibull_validation_log` (mig152) | **HEREDA** sin cambios | — |

### Schema `engineering.*`

| Tabla PaverBD | Acción PaverOS | Justificación |
|---|---|---|
| `component_instances` (barcode immutable + current_length_mm) | **EXTIENDE** | Decisiones 9, 10, 13: añadir `grinding_offset_mm`, `quality_status` flag, `manufacturer_id NOT NULL` |
| `die_components` | **EXTIENDE + corrige grieta** | Cerrar grieta `normalized_component_id` NULL (1222/1222 detectados) |
| `component_interchangeable` (mig179 10 cols) | **EXTIENDE** | Decisión 19: añadir AI fields (`proposed_by_ai`, `ai_similarity_score`, `human_decision_*`) |
| `dies` | **HEREDA** sin cambios | — |
| `products` | **EXTIENDE + corrige grieta 1.5** | `part_uuid` NOT NULL en `dies` (cerrar grieta Análisis Destructivo) |
| `control_fixtures` | **NUEVO** | Decisión 4: NO EXISTE en PaverBD (agente confirmó vacío total) |
| `fixture_lifecycle_log` | **NUEVO** | Decisión 4 vinculado |

### Schema `quality.*`

| Tabla PaverBD | Acción PaverOS | Justificación |
|---|---|---|
| `certificates` (FK spare_part_id mig180) | **EXTIENDE** | Decisión 14: añadir `certificate_type`, `file_sha256`, `applies_to_instance_id/batch_id` |
| `amfe_documents` | **HEREDA** sin cambios | — |
| `control_plans` | **HEREDA** sin cambios | — |
| `non_conformances` | **HEREDA** sin cambios | — |
| `spc_measurements` | **HEREDA** sin cambios | — |

### Schema `master.*`

| Tabla | Acción PaverOS | Justificación |
|---|---|---|
| `normalized_components` (existe PaverBD) | **EXTIENDE + corrige grieta EN/ES** | Dedup spring/muelle + ítem canónico (mig187 base) |
| `suppliers` (existe PaverBD) | **HEREDA + integra en manufacturers** | — |
| `item_categories` (4 categorías) | **NUEVO** | Decisión 2: PaverBD NO tiene taxonomía formal |
| `manufacturers` (unifica internos+externos) | **NUEVO** | Decisión 13: PaverBD `suppliers` no separa internal_workshops |
| `code_translations` (Smart-Code ↔ MDCT) | **NUEVO** | Decisión 15: gap detectado, no existe |
| `notification_routes` (escalado Zero-Typing) | **NUEVO** | Decisiones 20, 21 |
| `master_data_requests` (solicitudes pendientes) | **NUEVO** | Decisión 21 |
| `minimum_stock_levels` (role-enforced) | **NUEVO (reemplaza)** `maintenance.spare_part_minimum_stock` | Decisión 16: migración + enriquecimiento |
| `inter_company_loans` (préstamos cross-empresa) | **NUEVO** | Decisiones 17, 18 |
| `consumable_batches` (4 estados + sub-type) | **NUEVO** | Decisiones 5, 8: distinción directo/indirecto + ciclo 4 estados |
| `consumable_movements` | **NUEVO** | — |
| `tools_inventory` (3 estados) | **NUEVO** | Decisiones 6, 7: separación herramientas vs recambios |
| `tool_instances` (preparado individual) | **NUEVO** | Decisión 7 |
| `tool_movements` | **NUEVO** | — |

### Schema `production.*`

| Tabla PaverBD | Acción PaverOS |
|---|---|
| `downtime_events.spare_related` (mig179) | **HEREDA + USA** auto-consume |
| `work_orders` | **HEREDA** |

### Schema `ai.*` (HEREDA AL 100% — 29 tablas existentes)

| Tabla PaverBD | Acción PaverOS | Uso en Recambios |
|---|---|---|
| `action_proposals` | **HEREDA + USA** | Propuestas IA Min-Max, intercambiabilidad, scrap |
| `proposal_approvals` | **HEREDA + USA** | Workflow HITL |
| `decision_rationales` | **HEREDA + USA** | Por qué humano decidió |
| `causal_patterns` | **HEREDA + USA** | Patrones causa-efecto |
| `learning_feedback` | **HEREDA + USA** | Feedback loop calibración |
| `model_knowledge_state` | **HEREDA + USA** | Madurez modelo (novice→expert) |
| `vision_inspections` | **HEREDA + USA** | Inspección visual recambios |
| `vision_defect_patterns` | **HEREDA + USA** | Defectos autoaprendidos |
| `predictions` + `predictive_models` | **HEREDA + USA** | MC-42 wear, MC-43 reorder |
| `explainability_log` | **HEREDA + USA** | Audit IATF |
| Otras 19 tablas `ai.*` | **HEREDA disponibles** | A activar cuando se necesite |

### Triggers PaverBD heredados

| Trigger | Acción |
|---|---|
| `TR_PreventUnsafeInstallation` | **HEREDA** sin cambios |
| `TR_ValidateScrap` | **HEREDA** sin cambios |

### Triggers NUEVOS (12) — cierran grietas o materializan decisiones

`tr_regrind_requires_measurement`, `tr_auto_scrap_below_safe_length`, `tr_prevent_install_quality_hold`, `tr_quality_release_requires_certificate`, `tr_quality_release_requires_role`, `tr_products_eop_retires_fixtures`, `tr_prevent_use_of_expired_consumable`, `tr_minmax_requires_role`, `tr_minmax_append_only`, `tr_block_if_master_missing`, `tr_consumable_opened`, `tr_set_quality_hold_default`

### Backend `/spare_parts/` (17 módulos, ~35 endpoints)

| Acción | Cuáles |
|---|---|
| **HEREDA y mantiene** | 14 módulos (stock, consumption, wear, weibull, obsolescence, sharpening, reorder, dashboard, quality, kiosk, interchange, locations, lots_certs, cycle_counts, cost, analytics) |
| **REFACTORIZA** | `rules.py` — Min-Max enforcement Responsable Mantenimiento Troqueles |
| **AÑADE** | Endpoints nuevos: `/items/categories`, `/master-data-requests/*`, `/loans/*`, `/control-fixtures/*` |

### Motores cálculo

| Motor | Acción |
|---|---|
| MC-17 ciclo vida componente | **HEREDA al 100%** |
| MC-42 wear no-lineal | **HEREDA** (calibración pendiente datos IoT) |
| MC-43 predictive reorder | **HEREDA al 100%** |
| Weibull framework | **HEREDA al 100%** |

### Vistas heredadas

| Vista | Acción |
|---|---|
| `engineering.v_component_lifecycle` | **HEREDA al 100%** |
| `v_spare_lifecycle_status` | **HEREDA al 100%** |
| `v_nonlinear_wear_prediction` | **HEREDA al 100%** |

### Balance final

| Métrica | Conteo | % |
|---|---|---|
| **Hereda sin cambios** | ~20 tablas + 29 ai.* + 6 vistas + 3 SPs + 2 triggers + 14 módulos backend + 4 motores | **~70%** |
| **Extiende** (corrige grieta o añade columnas) | 5 tablas + 1 módulo backend | **~10%** |
| **Nuevo** (no existe en PaverBD) | ~9 tablas + 12 triggers + 4 endpoints | **~20%** |

**Conclusión**: PaverOS aprovecha ~80% de PaverBD. El 20% nuevo se justifica por:
1. Cierre de 11 grietas Análisis Destructivo Feb 2026
2. 21 decisiones nuevas del Director hoy 2026-05-16
3. Norma Zero-Typing constitucional (requiere notification_routes + master_data_requests)
4. Norma IA ubicua (requiere extensiones uso ai.*)
5. Caso utillajes control (Cara 2+3 Ingeniería NO modelada antes)

### Triggers críticos

- `tr_regrind_requires_measurement` (bloquea afilado sin medición)
- `tr_auto_scrap_below_safe_length` (auto-scrap por seguridad)
- `tr_prevent_install_quality_hold` (bloquea install sin liberación)
- `tr_quality_release_requires_certificate` (bloquea release externo sin certificado)
- `tr_quality_release_requires_role` (solo Rol 8/24 puede liberar)
- `tr_products_eop_retires_fixtures` (retira utillaje auto al EOP pieza)
- `tr_prevent_use_of_expired_consumable` (bloquea uso caducado)
- `tr_minmax_requires_role` (solo Responsable Mantenimiento Troqueles)
- `tr_minmax_append_only` (versionado histórico)
- `tr_block_if_master_missing` (Zero-Typing + escalado automático)

### Vistas + SPs

- `v_component_lifecycle` (8 estados MC-17 cronológico)
- `v_spare_lifecycle_status` (estado actual cada instance)
- `v_current_min_stock` (Min-Max vigente)
- `v_code_lookup` (Smart-Code ↔ MDCT bidireccional)
- `sp_mark_expired_consumables` (job nocturno)
- `sp_mark_overdue_loans` (job nocturno)
- `sp_notify_responsible_via_route` (escalado Zero-Typing)
- `sp_predictive_reorder` (MC-43, heredado PaverBD)

## Fuentes de datos PaverOS

> **Regla canónica Director 2026-05-17**:
> *"Los componentes entran desde VISI o entradas manuales."*

Solo 2 canales únicos para crear/modificar componentes de troqueles. Cualquier otro mecanismo está prohibido (norma [[feedback-zero-typing-constitutional]]).

### Implementación

- **Canal A — VISI (automático)**: parser Cortex_Bridge Python + BOM CSV import → `engineering.die_components` con `source='visi_import'`
- **Canal B — Manual (ingeniero)**: UI dropdowns Zero-Typing → `engineering.die_components` con `source='manual_entry'` + biometría usuario obligatoria

### Trazabilidad obligatoria

```sql
ALTER TABLE engineering.die_components ADD
    source NVARCHAR(20) NOT NULL CHECK IN ('visi_import', 'manual_entry'),
    entered_by_user_id UNIQUEIDENTIFIER NULL FK → master.users, -- NOT NULL si source='manual_entry'
    entered_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME();
```

### Fuentes operativas continuas (heredadas PaverBD, sin cambios)

- M365 (emails clientes — `ai.m365_tokens`)
- Sage ERP (invoices + suppliers + customers — `integration.sage_sync_log`)
- IA local cuando paverbd-experts operativo (proposals → `ai.action_proposals`)
- IoT futuro (telemetría vibración pendiente hardware — `telemetry.vibration_readings` por crear en sprint hardware)

### Migración PaverBD → PaverOS

Progresiva (no big-bang). Tablas heredadas con datos se mantienen. Tablas nuevas arrancan vacías + workflow operativo las pobla. Detalle en `bootstrap/knowledge_base/recambios/00_inventario_paverbd_actual.md`.

## Consecuencias

### Positivas

- ✅ Cierra 7 grietas Análisis Destructivo Feb 2026
- ✅ Cumplimiento IATF 16949 desde día 1 (trazabilidad + recall + PPAP)
- ✅ Norma Zero-Typing inviolable (operario no puede crear datos sucios)
- ✅ Norma IA propone + humano decide enforced en BD (no solo guideline)
- ✅ Cadena de seguridad cerrada (imposible instalar componente inseguro o sin liberación)
- ✅ Cross-empresa auditable (préstamos + intercambiabilidad)
- ✅ Reconciliación Smart-Code ↔ MDCT auditable
- ✅ Bootstrap corpus `F:/PaverBD/production/ai/bootstrap/` listo para entrenar paverbd-experts

### Negativas / Trade-offs

- ⚠️ Migración progresiva PaverBD → PaverOS requiere coexistencia temporal
- ⚠️ Throughput inicial reducido (Quality_Hold default → Calidad debe revisar todo nuevo)
- ⚠️ Operarios pueden experimentar bloqueos al inicio (catálogo maestros incompleto) — mitigación: workflow escalado < 15 min SLA
- ⚠️ Hardware QR sin desplegar → operarios usan dropdowns inicialmente (más lento que QR)

### Deuda técnica generada

- DT-PAVEROS-001: hardware Edge Sprint 0 pendiente — cierre estimado: 2027-Q1
- DT-PAVEROS-002: telemetría IoT vibration_readings (bloquea disparador #2) — cierre estimado: 2027-Q2
- DT-PAVEROS-003: paverbd-experts hardware-ready (RTX A2000 8GB insuficiente para 72B) — cierre estimado: cuando upgrade hardware

## Pros y cons por opción

### Opción A — Parchear PaverBD
- ✅ No requiere migrar datos / código
- ✅ Cambios incrementales menos disruptivos
- ❌ Grietas estructurales no parcheables (duplicidad products/parts requiere refactor)
- ❌ Deuda acumulada continuará creciendo
- ❌ NO cumple [[feedback-paveros-vs-paverbd-constitutional]] (Director declara PaverOS = nueva BD)

### Opción B — PaverOS desde cero (ELEGIDA)
- ✅ Diseño limpio sin compromiso histórico
- ✅ Cumple norma constitucional Director
- ✅ Aprovecha 70% bueno PaverBD + corrige 30% malo
- ✅ Heredabilidad confirmada: schema `ai` 29 tablas + Smart-Coding + MC-17 reusables
- ❌ Requiere ADRs por dominio (esto es ADR-004 Recambios, vendrán más)
- ❌ Migración datos PaverBD → PaverOS (proyecto sustancial)

### Opción C — Híbrido (lectura cross-DB)
- ✅ Sin migración datos inicial
- ✅ Progresivo
- ❌ Complejo: 2 BD activas simultáneamente
- ❌ Inconsistencias durante transición
- ❌ Coste mantenimiento dual

## Verificación / Compliance

### Antes de marcar este ADR como `accepted`
- [ ] Director firma textualmente (norma [[feedback-firma-textual]])
- [ ] 47 expertos del Concilio firman cada uno (mini-dictamen documentado)
- [ ] Verificar que las 21 decisiones individuales están persistidas en `bootstrap/decision_rationales/`

### Después de implementación SQL (Sonnet)
- [ ] 8 SSMS checks completados (norma [[reference-reglas-sistema-paver]])
- [ ] 4 Frontend checks completados
- [ ] Smoke test E2E: crear instance → quality_hold → release → install → regrind → scrap
- [ ] Smoke test cross-empresa: préstamo Páver → Relem → devolución
- [ ] Smoke test Zero-Typing: intentar texto libre → bloqueo + notificación

### Compliance continuo
- INV-PAVEROS-001: 100% de `component_instances` tienen `manufacturer_id` NOT NULL
- INV-PAVEROS-002: 100% de recambios externos tienen certificado adjunto
- INV-PAVEROS-003: 0 instancias con `current_length < minimum_safe` y status != 'scrapped'
- INV-PAVEROS-004: 100% de eventos `regrind` tienen `new_current_length_mm`
- INV-PAVEROS-005: 0 préstamos con `expected_return_date` NULL
- INV-PAVEROS-006: 0 operaciones registradas con texto libre en columnas FK (Zero-Typing)

## Plan de implementación

### Fase 1.1 — Schemas + tablas maestras (Sprint 1)
- Crear schemas (`master` extensión, `engineering` extensión)
- Tablas `item_categories`, `manufacturers`, `code_translations`, `notification_routes`
- Carga inicial datos maestros (4 categorías, suppliers conocidos)

### Fase 1.2 — Instancias + ciclo vida (Sprint 2)
- Tablas `component_instances`, `component_lifecycle_log`
- Triggers ciclo vida + auto-scrap + regrind validation
- Vistas `v_component_lifecycle`

### Fase 1.3 — Calidad + certificados (Sprint 3)
- Tabla `certificates` extender
- Triggers Quality_Hold default + release validation
- Workflow notificación Calidad

### Fase 1.4 — Stock + Min-Max (Sprint 4)
- Tabla `minimum_stock_levels` con role enforcement
- Movimientos kardex
- IA action_proposals para sugerencias Min-Max

### Fase 1.5 — Cross-empresa (Sprint 5)
- Tabla `inter_company_loans` + RLS dinámico
- Workflow préstamo + escalado
- Factura interna auto-generada al consumir

### Fase 1.6 — Consumibles + Herramientas + Utillajes (Sprint 6)
- Tablas específicas con sus ciclos vida
- Triggers categoría-específicos

### Fase 1.7 — Zero-Typing enforcement (Sprint 7)
- `master_data_requests` + `notification_routes`
- Triggers bloqueo + escalado en TODAS las tablas operativas
- UI dropdowns con autocomplete

### Fase 1.8 — Verificación + Sign-off (Sprint 8)
- 8 SSMS checks + 4 Frontend checks
- Concilio 47 firma cada uno
- 47/47 sign-off → `accepted`

## Más información

- **Sesión origen**: `bootstrap/sessions/2026-05-16_opus_session.md`
- **Decisiones individuales**: `bootstrap/decision_rationales/2026-05-16_*.md` (21 archivos)
- **Knowledge base recambios**: `bootstrap/knowledge_base/recambios/` (7 archivos)
- **Lessons learned**: `bootstrap/lessons_learned/` (estructura preparada)
- **Memorias Opus**:
  - [[../../../../C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/feedback_paveros_vs_paverbd_constitutional.md]]
  - [[../../../../C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/feedback_zero_typing_constitutional.md]]
  - [[../../../../C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/feedback_ia_ubicua_aprendiendo.md]]
  - [[../../../../C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/feedback_normas_oro_paveros.md]]
  - [[../../../../C:/Users/xfontcuberta/.claude/projects/C--Users-xfontcuberta/memory/project_paverbd_recambios_inventario.md]]
- **PaverBD legacy referencia**:
  - `docs/legacy/Documentacio/BIBLIA_MANTENIMIENTO_TROQUELES_V26_EXCELENCIA_ABSORUTA.md` (NO LEÍDO AÚN — pendiente lectura próxima sesión)
  - `docs/legacy/Documentacio/BIBLIA_MECANIZADOS_V26_EXCELENCIA_ABSORUTA.md` (leído)
  - `docs/legacy/Knowledge_Base/01-Documentacio/Especificaciones_Tecnicas/Spec_Recambios_Troqueles.txt` (NO LEÍDO — pendiente)
  - `docs/legacy/Knowledge_Base/01-Documentacio/Analisis_Destructivo/Fase_02_Recambios_Troqueles.txt` (leído)
  - `docs/legacy/Knowledge_Base/01-Documentacio/Analisis_Destructivo/Fase_03_Engineering_Commercial.txt` (leído)
- **ADRs relacionados**:
  - ADR-002 (política cero parches) — refuerza Opción B elegida
  - ADR-003 (rediseño audit) — SUPERSEDED, lección incorporada
- **MDCT v6.3**: `C:/Users/xfontcuberta/Downloads/MANUALv6.4.txt` (spec contractual proveedores)

---

## Firma textual del Director (pendiente)

Para que este ADR pase de `proposed` a `accepted`, el Director Xavier Fontcuberta debe **firmar textualmente** confirmando las 21 decisiones formalizadas. Ejemplo de firma:

> "Firmo ADR-004 fundacional PaverOS Recambios con las 21 decisiones del 2026-05-16"

Hasta esa firma, este ADR queda en `proposed` y NO se implementa SQL.
