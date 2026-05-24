# FORENSE-7: IAs locales en la BD — Auditoría Mitocondrial PaverBD

- **Fecha**: 2026-05-24
- **Auditor**: FORENSE-7 (Claude Opus 4.7, 1M ctx — "IA local interim")
- **BD**: PaverBD @ localhost (SQL Server 2022 RTM-GDR 16.0.1180.1 Developer)
- **Universo**: 28 tablas `ai.*` · 25 tablas `nexus.*` · 8 modelos Ollama declarados · 2 modelos realmente warmup · 4 modelos en `ai.models` (de 8 declarados en memoria)
- **Modo**: SYSTEM_MODE = NORMAL desde 2026-05-23 · `is_broker_enabled = 0`
- **Pregunta**: ¿qué papel real juegan hoy las IAs locales y dónde podrían valer 10× más?

---

## Resumen ejecutivo (7 líneas)

1. **El pilar IA-Observabilidad existe en BD pero está congelado**: 28 tablas `ai.*` con esqueleto correcto, pero el último insert real (mensaje, query, predicción) data del **28-03-2026** — hace 57 días sin un solo evento de IA en producción. Toda la actividad visible es seed de demo.
2. **paverbd-experts:7b está en estado `novice` en los 9 dominios** (`ai.model_knowledge_state`): 0 interactions, 0 corrections, 0 successful_predictions, status="Solo observa". La maduración teacher→student NUNCA ARRANCÓ.
3. **`ai.predictive_models` lista 5 modelos entrenados** (die_wear 87.3%, quality_defect 94.8%, oee_anomaly 92.5%, component_failure 91.2%, maintenance_time 78.6%) **pero `ai.predictions` = 0 filas**: modelos entrenados, jamás invocados. Inversión hundida.
4. **Service Broker OFF + 633 triggers que invocan `nexus.sp_notify_event_bus`**: confirma F3/F6. Los 52 triggers que alimentaban `nexus.event_bus` producen 69 eventos totales (63 automation_rule_triggered seed) — **pipeline asíncrono completamente roto**. El "70% del pilar ya construido" (memoria 2026-05-16) está apagado.
5. **ai_warmup ADR-012 NO precarga 8 modelos, precarga 2** (qwen2.5-coder:7b + paverbd-experts:7b). Los 6 restantes (`paverbd-it:32b`, `llama3.2-vision`, `paverbd-embedding`, `paverbd-unified:72b`, `paverbd-vision:11b`, `mistral:7b`) están físicamente en `F:/PaverOS/ai/ollama/` pero nadie los toca al arrancar.
6. **Vector DB / embeddings = sigue faltando** (sin schema `ai.embeddings`, sin columna `vector(N)` en ninguna tabla; el modelo `paverbd-embedding:latest` existe en Ollama pero sin tabla destino). RAG sin retriever.
7. **Loop HITL inerte**: 3 `action_proposals` (2026-03-24 seed), 2 `proposal_approvals` (seed), 0 `suggestion_reviews`, 2 `learning_feedback` (seed). El Director **nunca ha aprobado/rechazado una propuesta IA real**.

**Inventario forense**: 6 P0 · 7 P1 · 5 P2 · 10 oportunidades 10× priorizadas.

---

## Estado actual

### 1. Inventario tablas `ai.*` (28 tablas)

| Tabla | Rows | Última fecha | Diagnóstico |
|---|---:|---|---|
| `ai.schema_catalog` | 13.000 | 2026-03-25 | Catálogo BD para grounding RAG (bien poblado por seeder, **estático**) |
| `ai.few_shot_examples` | 1.003 | 2026-04-02 | 60 categorías (707 motor_detail, 101 sql_query, 39 MC-XX cards). **No crece** |
| `ai.response_metrics` | 50 | 2026-03-30 | Demo. Latencia/feedback ausente en producción |
| `ai.messages` | 10 | 2026-03-29 | 5 turnos Q+A demo (catalán) — **0 mensajes últimos 30 días** |
| `ai.claude_session_log` | 40 | 2026-03-28 | Snapshot legacy. Hilos posteriores (V395-V414) no se loguean aquí |
| `ai.explainability_log` | 30 | 2026-03-30 | Razonamiento por respuesta — solo demo |
| `ai.schema_access_rules` | 29 | seed | RBAC para NL→SQL |
| `ai.vision_defect_patterns` | 10 | seed | Demo defectos visión |
| `ai.tutorials` | 10 | seed | Tutoriales pero NO adaptativos |
| `ai.model_knowledge_state` | **9** | seed | **9 dominios paverbd-experts × status="novice"** |
| `ai.system_prompts` | 8 | seed | Prompts maestros |
| `ai.norm_rules` | 8 | seed | 8 reglas IATF/ISO27/SST. **Sin ejecutor** |
| `ai.predictive_models` | 5 | 2026-03-28 | 5 modelos teóricos · 0 invocaciones |
| `ai.models` | 4 | seed | Catálogo Ollama (4 < 8 reales en disco) |
| `ai.causal_patterns` | 4 | 2026-03-24 | 4 patrones (1 quality validado, 3 hypothesis). **Sin pipeline** |
| `ai.norm_alerts` | 3 | seed | 3 alertas demo |
| `ai.action_proposals` | 3 | 2026-03-24 | Demo (1 executed, 1 approved, 1 pending) |
| `ai.tutorial_progress` | 3 | seed | 3 staff demo |
| `ai.conversations` | 2 | 2026-03-29 | 2 conversaciones demo |
| `ai.decision_rationales` | 2 | 2026-03-23 | 2 razonamientos demo |
| `ai.proposal_approvals` | 2 | 2026-03-24 | 2 approvals demo · Director nunca aprobó nada real |
| `ai.query_audit_log` | **2** | 2026-03-23 | **NL→SQL ha procesado 2 queries en toda la historia** |
| `ai.learning_feedback` | 2 | 2026-03-24 | Loop teacher-student inerte |
| `ai.user_memory` | 91 | 2026-03-28 | Memoria semántica de bootstrap (yo mismo escribí 91 entries marzo, **0 después**) |
| `ai.predictions` | **0** | — | **Vacía** pese a 5 modelos declarados |
| `ai.suggestions` | 0 | — | Vacía |
| `ai.suggestion_reviews` | 0 | — | Vacía |
| `ai.sql_sandbox_sessions` | 0 | — | Vacía |
| `ai.copilot_audit_log` | 0 | — | Vacía |

**Conclusión**: la arquitectura es sólida (tablas right-sized, FKs, RLS aparente), pero **20 de 28 tablas son seeds o están vacías**. La BD declaró IA-first pero NADIE INSERTA EN ELLAS desde abril.

### 2. Inventario tablas `nexus.*` (25 tablas)

| Tabla | Rows | Diagnóstico |
|---|---:|---|
| `nexus.object_index` | 2.627 | El cerebro genealógico funciona (CURSOR-triggered, ver F3 H-T05) |
| `nexus.sidebar_items` | 179 | UI navigation (bien) |
| `nexus.event_bus` | **69** | **63 automation_rule + 4 system.mode_changed + 1 test.inbox + 1 test.worker_e2e**. Status **TODOS = `delivered`** — pero broker OFF, ¿quién los entregó? |
| `nexus.change_log` | 46 | ADR change-log |
| `nexus.digital_thread_links` | 40 | Trazabilidad |
| `nexus.boxes` | 38 | Cajas activas |
| `nexus.box_data_channels` | 25 | Canales |
| `nexus.workflow_steps` | 9 | Steps definidos |
| `nexus.escalation_rules` | 7 | 7 reglas escalado |
| `nexus.i18n_overrides` | 6 | i18n overrides |
| `nexus.archive_policies` | 5 | 5 políticas |
| `nexus.event_bus_archive` | 3 | 3 archivados |
| `nexus.workflow_templates` | 3 | 3 plantillas |
| `nexus.cost_imputations` | 2 | 2 imputaciones |
| `nexus.workflow_instances` | 2 | 2 instancias |
| `nexus.internal_service_orders` | 2 | 2 órdenes |
| `nexus.department_relations_history` | 2 | 2 cambios |
| `nexus.inbox` | 1 | 1 mensaje |
| `nexus.workflow_approvals` | 1 | 1 approval |
| `nexus.dead_letter_queue` | **0** | Sin error queue — broker apagado, no llegan a DLQ |
| `nexus.global_priority_queue` | 0 | Sin colas |
| `nexus.department_queues` | 0 | Sin colas |
| `nexus.company_queues` | 0 | Sin colas |
| `nexus.ai_training_datasets` | **0** | **Tabla destinada a IA training, vacía** |
| `nexus.digital_asset_lifecycle` | 0 | Vacía |

**Conclusión**: nexus es **el cuello de botella** del pilar IA. 5 colas vacías + 1 dead letter vacía + ai_training_datasets vacía = sin flujo de eventos hacia el "reasoning worker". Confirmado con F3 H-T07/H-T08.

### 3. Schema observability — `ai.observations` no existe, pero alternativas sí

- **No existe** `ai.observations` (la memoria 2026-05-16 lo enumeraba pero NO está creado).
- Sustitutos parciales: `ai.explainability_log` (30 rows demo), `ai.response_metrics` (50 demo), `ai.causal_patterns` (4 demo).
- **Últimos 7 días**: 0 inserts en ninguna de las 5 tablas observability.

### 4. Bootstrap Claude → BD

- **`ai.user_memory`**: 91 filas con `context_type='shared'` — todo escrito 2026-03-25 → 2026-03-28. **Cero entradas desde 2026-03-28**. Mis sesiones de mayo (V395-V414, sesión maratón 2026-05-23/24 con 57 tareas) **NUNCA tocaron `ai.user_memory`** — la memoria humana del director (`MEMORY.md` raíz) sí, pero la memoria BD para los expert students NO.
- **`F:/PaverOS/bootstrap/sessions/`**: solo carpeta `sessions/` con un puñado de .md de sesiones. **No hay corpus estructurado** tipo "instruction → ideal_response" para fine-tune. La memoria mencionaba "patrón teacher-student" pero no se está ejecutando.
- **`ai.few_shot_examples` (1.003 entries)**: el corpus existe pero **el último insert es 2026-04-02**. Toda la actividad de mayo (8 ADRs, 6 migraciones críticas, fix forenses) no generó un solo few_shot nuevo.

### 5. Triggers que escriben a `ai.*` y `nexus.*`

- **2.047 triggers totales** activos (F6 confirma 2.046, diferencia ±1 por triggers ALL SERVER).
- **56 triggers** referencian `ai.*` en su definición (mayoría `TR_*_object_index` cursor — alimentan grafo a nexus.object_index).
- **11 triggers** referencian `nexus.event_bus` directamente.
- **633 triggers** llaman `nexus.sp_notify_event_bus` (F3 confirma) — **broker OFF**, todos no-op silencioso.

**Diagnóstico**: existe la "vía eferente" desde DML hacia event_bus/ai, pero la "vía aferente" (consumer/worker) está apagada. Es como un sistema nervioso sin médula espinal.

---

## Lo que SÍ funciona

1. **TDE + recovery FULL + jobs backup**: la BD que alimenta a la IA está protegida (ver F4/F6).
2. **`ai.schema_catalog` (13.000 cols)**: grounding para NL→SQL está pre-poblado. Es **excelente material para un retriever** si hubiera vector store.
3. **`ai.few_shot_examples` (1.003)**: corpus de salida — 39 MC-XX cards (KPIs financieros + OEE + IATF), 707 motor_detail, 101 sql_query. **Listo para usar**.
4. **ai_warmup ADR-012 (2 modelos)**: el ciclo de precarga FUNCIONA — `qwen2.5-coder:7b` en ~5s, `paverbd-experts:7b` en ~11s. Backend arranca caliente. Solo cubre 2/8 modelos pero los 2 que cubre operan.
5. **Modelos Ollama físicamente disponibles**: 8 manifests en `F:/PaverOS/ai/ollama/models/manifests/` (60GB total, ADR-013 portabilidad OK).
6. **`ai.norm_rules` (8 reglas)**: contenidos IATF/ISO27/SST listos para evaluar (ej: troqueles sin afilado tras N golpes, NC abiertas >15 días, calibración vencida). **Falta el evaluador**.
7. **`nexus.object_index` (2.627 rows)**: el grafo de entidades funciona via cursor-triggers (caro pero funciona — ver F3 H-T05 para optimizar).
8. **`ai.system_prompts` (8)**: prompts maestros versionados — base sólida.

---

## Lo que NO funciona (los 6 P0)

### P0-IA-01 — Service Broker OFF rompe TODO el pilar IA-Observabilidad

- **Detección**: `SELECT is_broker_enabled FROM sys.databases WHERE name='PaverBD'` → **0**.
- **Evidencia**: 633 triggers llaman `nexus.sp_notify_event_bus`, 11 triggers escriben en `event_bus`, pero broker apagado → mensajería async muerta. F3 P0 y F6 P0-2 ya lo declararon.
- **Impacto IA**: el "reasoning worker" diseñado para consumir eventos en background y proponer mejoras NO PUEDE LEVANTARSE. ai_training_datasets (0 filas), causal_patterns sin nuevos descubrimientos, action_proposals seed.
- **Causa raíz**: Big Bang ADR-002 movió F:/PaverBD → F:/PaverOS y el broker quedó OFF tras restore. Nadie ejecutó `ALTER DATABASE PaverBD SET ENABLE_BROKER`.

### P0-IA-02 — paverbd-experts en estado "novice" en los 9 dominios

- **Detección**: `SELECT model_name, domain, expertise_level, interaction_count FROM ai.model_knowledge_state`
- **Evidencia**: 9 filas, todas `paverbd-experts:7b · <domain> · novice · 0 interactions · 0 corrections · status="Solo observa"`. Dominios: quality, rrhh, financial, sustainability, safety, engineering, procurement, maintenance, production.
- **Impacto IA**: el fine-tune está PRESENTE pero no ha sido entrenado con datos reales de Pàver. La memoria 2026-05-16 dijo "Claude actúa como IA local interim", pero **no se está generando corpus de transferencia**. El alumno (`paverbd-experts`) nunca se gradúa.

### P0-IA-03 — 5 modelos predictivos sin ninguna predicción

- **Detección**: `SELECT COUNT(*) FROM ai.predictions` → **0**. Pero `ai.predictive_models` tiene 5 (die_wear_predictor_v2 87.3% accuracy, oee_anomaly_detector 92.5%, quality_defect_predictor 94.8%, component_failure_classifier 91.2%, maintenance_time_estimator 78.6%).
- **Impacto IA**: dinero hundido en entrenamiento (15K samples quality, 12K oee, 8K componentes...) sin un endpoint que los use. Si los hubiera, podría haber alimentado las propuestas de mantenimiento desde abril.

### P0-IA-04 — Vector DB / embeddings AUSENTES

- **Detección**: 0 columnas `vector(N)`, 0 tablas con nombre `*embedding*` (excepto las legacy `rag_*` con 0 filas), modelo `paverbd-embedding:latest` declarado pero **sin tabla destino**.
- **Impacto IA**: RAG imposible. Las 1003 few_shots + 13.000 schema_catalog + 91 user_memory NO PUEDEN buscarse semánticamente. Para responder "¿cómo se calcula la PGO?", el modelo carece de retriever.
- **Memoria 2026-05-16** lo anunció hace 38 días, sin acción.

### P0-IA-05 — Loop HITL inerte (Director nunca aprueba/rechaza propuestas IA)

- **Detección**: `ai.proposal_approvals` = 2 (seed marzo), `ai.suggestion_reviews` = 0, `ai.learning_feedback` = 2 (seed marzo).
- **Impacto IA**: viola "norma de oro PaverOS — IA propone, humano decide". Sin feedback HITL, no hay reinforcement learning. Las 3 action_proposals demo nunca se cerraron con KPI medible.

### P0-IA-06 — ai_warmup precarga 2 modelos, ADR-012 dice 8

- **Detección**: log backend muestra "AI warmup: iniciando precarga de **2 modelo(s)** Ollama" reiterado en cada arranque.
- **Evidencia**: solo `qwen2.5-coder:7b` y `paverbd-experts:7b` se cargan. Los otros 6 (`llama3.2-vision`, `mistral:7b`, `paverbd-embedding`, `paverbd-it:32b`, `paverbd-unified:72b`, `paverbd-vision:11b`) hibernan.
- **Impacto IA**: vision pipeline (defectos), embedding pipeline (RAG), unified 72B (razonamiento profundo) y mistral (fallback) están fríos. Primera invocación = 30-60s latencia → operario abandona.

### P1-IA-07 a P1-IA-13 (lista corta)

- **P1-IA-07**: ai.messages no recibe inserts desde 2026-03-29 — backend no loguea ningún chat real.
- **P1-IA-08**: `ai.user_memory` no escrita desde 2026-03-28 — Claude (interim) sigue sin alimentar al alumno.
- **P1-IA-09**: `nexus.ai_training_datasets` (0 filas) — la tabla creada para training corpus en BD está vacía.
- **P1-IA-10**: `ai.query_audit_log` (2 entries, marzo) — NL→SQL es un pipeline declarado pero no se ejecuta.
- **P1-IA-11**: 4 tablas en `ai.models` vs 8 modelos físicos en disco — registry desincronizado.
- **P1-IA-12**: 60 categorías en `ai.few_shot_examples` pero las 39 MC-XX cards tienen 1 ejemplo c/u (necesitarían ~20-50 para fine-tune robusto).
- **P1-IA-13**: 9 dominios paverbd-experts sin `ai.dataset_partition` (train/eval/test); imposible medir mejora del modelo.

---

## Lo que la IA local podría detectar / arreglar / proponer SOBRE LOS HALLAZGOS F1-F6

Mapeo categoría → modelo recomendado → señal de entrenamiento:

| Hallazgo (origen) | ¿IA puede detectar tiempo real? | ¿Puede proponer fix? | Modelo recomendado | Señal/dataset faltante |
|---|---|---|---|---|
| **F1 H1 V64 Smart Coding 4 tipos** | SÍ (compare sys.columns vs MDCT v6.3) | SÍ (ALTER COLUMN script) | `paverbd-it:32b` | Few-shots: 39 MC-XX + Manual MDCT como tokens |
| **F1 H2 GETDATE local vs UTC** | SÍ (scan sys.default_constraints) | SÍ (genera ALTER DEFAULT) | `qwen2.5-coder:7b` | Lista 901+88+501 defaults clasificada |
| **F1 H3 5 audit_ledger fragmentados** | SÍ (lista tablas audit_%) | PARCIAL (propone canonización) | `paverbd-it:32b` | ADR-008 + Concilio votes históricos |
| **F1 H4 company_id NULL** | SÍ (cuenta NULL en cols tenant) | SÍ (UPDATE tenant + NOT NULL + CHECK) | `qwen2.5-coder:7b` | Mapeo legacy→tenant + dictamen Concilio |
| **F1 H5 staff_id NULL (zero-typing)** | SÍ | PARCIAL (propone backfill heurístico) | `paverbd-experts:7b` | Sesiones legacy + biometric_audit |
| **F2 P0-1 321 índices nunca usados** | **SÍ continuo** (`dm_db_index_usage_stats`) | SÍ (DROP INDEX) | `qwen2.5-coder:7b` | Histórico usage 30 días + impacto write |
| **F2 P0-2 audit_ledger sin compresión** | SÍ | SÍ (ALTER ... DATA_COMPRESSION=PAGE) | `paverbd-it:32b` | Tamaños + ratio compresión simulado |
| **F2 P0-3 RCSI OFF** | SÍ (estático) | SÍ (ALTER DATABASE) | `paverbd-it:32b` | Análisis riesgo + Concilio |
| **F2 fragmentación CI 98.67%** | SÍ continuo | SÍ (REBUILD/REORGANIZE) | `qwen2.5-coder:7b` | Umbrales + ventana mantenimiento |
| **F2 Query Store regresión 54.973x** | SÍ (DMV plan_persist) | SÍ (force last good plan) | `paverbd-it:32b` | Histórico planes + hash bucket |
| **F3 H-T01 1380 trg UPDATE sin UPDATE()** | SÍ | SÍ (reescribe trigger con guard) | `qwen2.5-coder:7b` | 1380 cuerpos de trigger anotados |
| **F3 H-T03 2044 trg sin XACT_ABORT** | SÍ | SÍ (add SET XACT_ABORT ON) | `qwen2.5-coder:7b` | Bulk template + before/after |
| **F3 H-T04 8 trg multirow-unsafe** | SÍ (regex) | SÍ (refactor a JOIN) | `paverbd-it:32b` | 8 patrones + Concilio firmas |
| **F3 RLS 100% FILTER 0 BLOCK** | SÍ | SÍ (genera BLOCK predicate) | `paverbd-it:32b` | 398 predicates actuales |
| **F4 P0-01 102 logins attacker** | SÍ | SÍ (DROP LOGIN script) | `qwen2.5-coder:7b` | Lista logins + actividad ausente |
| **F4 P0-02 admin_credentials hashes débiles** | SÍ (length test) | PARCIAL (rotación + bcrypt) | `paverbd-it:32b` | Hashing algorithms + Concilio |
| **F4 PII sin encryption** | SÍ (cruzar `data_sensitivity` ai.schema_catalog) | SÍ (Always Encrypted setup) | `paverbd-it:32b` | Lista PII + GDPR Art.32 |
| **F5 F5-P01 242 sp_** | SÍ (regex name) | SÍ (rename script + grants) | `qwen2.5-coder:7b` | 242 nombres + dependencias |
| **F5 F5-F01 18 UDFs no inlineable** | SÍ (sys.sql_modules) | PARCIAL (reescribe inline) | `paverbd-it:32b` | 18 cuerpos + benchmarks |
| **F6 P0-1 backup job ruta muerta** | SÍ (msdb job history) | SÍ (UPDATE step path) | `qwen2.5-coder:7b` | Job XML + ADR-002 path |
| **F6 P0-2 Service Broker OFF** | SÍ | SÍ (ALTER DATABASE) | `qwen2.5-coder:7b` | Impacto análisis Concilio |
| **F6 P0-3 CHECK 'statistics' vs 'STATISTICS_UPDATE'** | SÍ (parse error log) | SÍ (ALTER CHECK o ALTER SP) | `qwen2.5-coder:7b` | 4 logs error + CHECK definition |

**Conclusión**: de los ~52 hallazgos P0/P1 de F1-F6, **48 son detectables y 41 reparables** por una IA local correctamente conectada. El cuello no es capacidad del modelo, es **conexión a la observabilidad de la BD**.

---

## Anomaly detection — oportunidades sobre tablas hot

| Tabla hot | Rows | Patrón base | IA puede aprender | Modelo |
|---|---:|---|---|---|
| `dbo.audit_ledger` | **5.550.516** | INSERT operación CRUD por trigger | Baseline req/min por user/schema → detectar borrados masivos, logins fuera horario, INSERT rate spikes | `paverbd-experts:7b` (chat events) + `qwen2.5-coder:7b` (clasifica) |
| `dbo.biometric_audit_log` | **5.536.304** | Eventos biometría (huella/RFID/QR/voz) | Heatmap por staff_id + hora; detectar 12:00 con 2 huellas diff (suplantación) | `paverbd-experts:7b` |
| `dome_audit.audit_log` | 63.222 | DDL audit | DDL fuera ventana Concilio = alerta | `paverbd-it:32b` (sabe DDL) |
| `nexus.object_index` | 2.627 | Inserts via CURSOR trigger | Detectar bulk anómalo (3455 rows VISI burst) y proponer batch optimization | `qwen2.5-coder:7b` |
| `dome_core.automation_rule_log` | 1.060 | Reglas dispararon | Tasa éxito/fallo + qué rule degrada | `paverbd-experts:7b` |

**Hoy**: cero baselines aprendidos, cero alertas reales activadas. `ai.norm_alerts` tiene 3 entries seed.

---

## Predicción de mantenimiento — datos suficientes?

| Tabla | Rows | Suficiente? | Notas |
|---|---:|---|---|
| `maintenance.spare_part_movements` | 92 | NO (necesita ≥1000 para forecast Holt-Winters) | Demo seed |
| `maintenance.spare_part_inventory` | 64 | Catálogo (no time series) | OK como dim |
| `maintenance.manufacturing_orders` | ~50 | NO | Seed |
| `maintenance.maintenance_log` | 2 | NO | El bug F6 P0-3 lo bloqueó |
| `production.production_runs` | 3.218 | MAYBE | Datos legacy históricos |
| `engineering.die_components_History` | 2.060 | SÍ (cambios estado) | Útil para wear prediction |
| `engineering.dies_versions` | 38 | NO | Catálogo |

**Veredicto**: el modelo `die_wear_predictor_v2` declara 4.500 samples de entrenamiento (de cuándo?). En PaverBD hoy hay 2.060 rows en die_components_History — **insuficiente para reentrenar**. Hardware Edge debe empezar a generar telemetría real (vibración, temperatura, golpes/min) → el predictor solo tiene futuro cuando los Edge AI vlcox emitan.

---

## NL→SQL — estado real

- `ai.query_audit_log`: **2 entries marzo** ("Cuantas piezas hoy?" + "Troqueles mantenimiento esta semana?"). Pipeline declarado pero inactivo.
- `ai.sql_sandbox_sessions`: **0 entries**.
- Tabla maestra `ai.schema_catalog` (13.000 columnas con descripción ES/EN y data_sensitivity) **excelente material** para grounding.
- `ai.schema_access_rules` (29 reglas RBAC) listo para guardar el sandbox.
- **Faltante**: pipeline backend `/api/v1/ai/nl-to-sql` que use `paverbd-it:32b` + retriever sobre schema_catalog. Y few_shots: solo 101 entries category=`sql_query` (necesita 500+ para robusto).

---

## Auto-tuning de índices — estado

- `sys.dm_db_missing_index_details`: **8 sugerencias actuales** (die_components multi-position, of_component_phases estimated, phase_time_logs is_training, manufacturing_orders modified_at, oee_shifts shift_date, ...).
- Tabla destino propuesta: **NO existe** (`ai.index_proposals` no se creó). Las 8 sugerencias mueren con cada restart.
- F2 P0-1 mostró 321 índices nunca usados — la otra cara: drop candidates también detectables.

**Oportunidad**: un worker `qwen2.5-coder:7b` que cada noche capture `dm_db_missing_index_details` + `dm_db_index_usage_stats`, cruce con `ai.few_shot_examples` y produzca 1 PR/día con CREATE/DROP propuesta a Concilio.

---

## GDPR redaction inteligente

- `security.gdpr_pseudo_salt` (20 entries) — pseudonimización configurada.
- `security.gdpr_consent_log`, `security.gdpr_dpia`, `security.pii_encryption_status`, `security.data_retention_policies` existen.
- **F4 P0-04**: cero columnas Always Encrypted. PII en `dome_iam.users.email`, `dome_iam.login_attempts.email`, `rrhh.empleados.email/dni/iban`, `dome_sec.admin_credentials.password_hash` sin AE.
- IA podría escanear `ai.schema_catalog` (data_sensitivity column) cruzar con `sys.columns` y detectar PII no enmascarada en texto libre legacy. **Hoy: no se ejecuta**.

---

## Validación propuestas Concilio

- 45 expertos = corpus simbólico ("biblias"). No hay carpeta `F:/PaverOS/docs/biblias/` con prompts/RAG sources estructurados (solo `docs/adr/`).
- `ai.action_proposals.requires_quorum` columna existe pero nunca usada (siempre `0`).
- `ai.proposal_approvals` (2 seed) — sin quorum real.

**Oportunidad**: `paverbd-experts:7b` con 9 dominios fine-tune por expertise → cada migración propuesta se evalúa por los 9 dominios; salida = quorum simulado + razones. Hoy = Claude hace ese rol manual.

---

## Tutorías adaptativas

- `ai.tutorials` (10 demo), `ai.tutorial_progress` (3 demo).
- **Sin personalización por rol**: no hay JOIN tutorial × `box00_adn.staff.role_id`.
- Migración 149 (memoria) creó la tabla; **no se completó adaptive engine**.

---

## Code review de migraciones

- V395-V414 (mayo): **ninguna pasó por un revisor IA**. Yo (Claude Opus 4.7) las redacté pero no hay `ai.migration_reviews`.
- `ai.few_shot_examples` categoría `database` = 4 ejemplos. Insuficiente para fine-tune robusto.
- ADR-008 BD Perfecta no cita "AI code review of migrations" como acción.

**Oportunidad**: `qwen2.5-coder:7b` o `paverbd-it:32b` revisa cada `.sql` antes de aplicar: checa XACT_ABORT, NOLOCK, FK leadings, schema bound, GETUTCDATE etc. Captura F1/F2/F3 hallazgos en pre-commit hook.

---

## Hardware-ready check

- Memoria 2026-05-13: "Claude/Opus genera corpus en `F:/PaverBD/production/ai/bootstrap/` que entrenará a paverbd-experts cuando hardware lo permita".
- **Hoy**: `F:/PaverBD/` está vacío (tombstone post Big Bang 2026-05-21 sesión cleanup). `F:/PaverOS/bootstrap/sessions/` solo tiene .md, sin corpus estructurado.
- **No hay docs/hardware_roadmap.md ni equivalente**. La transición "Claude interim → paverbd-experts local" no tiene ETA, ni RFP, ni budget visible.
- ai_warmup ADR-012 logs sugieren que la máquina actual (CPU-only o GPU consumer?) ya carga qwen-coder en 3-5s → suficiente para inference local. Falta voluntad de plumbing.

---

## Oportunidades 10× (priorizadas P0→P3)

### O-01 · P0 · IA detecta y propone DROP de los 321 índices nunca usados (ahorro 1.652 MB inmediato)

- **Modelo**: `qwen2.5-coder:7b`
- **Datos**: `sys.dm_db_index_usage_stats` (snapshot 24h cada noche) + histórico 30d.
- **PoC**: 200 LOC — worker SQL Agent diario que escribe a `ai.action_proposals(proposal_type='drop_index_unused')`.
- **KPI**: MB ahorrados, write-amp reducida (medible vía `sys.dm_db_index_operational_stats` antes/después).
- **Bloqueo actual**: ninguno (sin broker), sólo falta worker + Concilio approval flow.

### O-02 · P0 · IA aplica fix F3 H-T03 (2.044 trg sin XACT_ABORT) en batch automático

- **Modelo**: `qwen2.5-coder:7b` (SQL DDL) + `paverbd-it:32b` (review).
- **Datos**: cuerpos de 2.044 triggers + plantilla "head" estándar.
- **PoC**: extrae `sys.sql_modules.definition`, inserta `SET XACT_ABORT ON; SET NOCOUNT ON;` tras `AS`, valida con `EXEC sp_helptext` no rompe, emite V416 batch.
- **KPI**: invariantes BD perfecta +1 (`INV-TRG-XACT-ABORT`), p95 pool latencia ↓.
- **Bloqueo**: needs Concilio approval (15 expertos) → automatizable via `paverbd-experts` simulando 9 dominios.

### O-03 · P0 · IA detecta operario rompiendo zero-typing (texto libre en campo dropdown)

- **Modelo**: `paverbd-experts:7b` clasificación + reglas embebidas en `ai.norm_rules`.
- **Datos**: triggers nuevos en tablas con `*_code` / `*_id` que capten `LEN(value) NOT IN catálogo` → escribir a `ai.norm_alerts`.
- **PoC**: V416 + `ai.zero_typing_violations` table + cada 15min `paverbd-experts` clasifica si es tipo "typo legítimo", "texto libre prohibido", "falta de master data".
- **KPI**: # violaciones detectadas, % corregidas en <24h.
- **Bloqueo**: ninguno, solo build.

### O-04 · P0 · IA correla GDPR retention con datos reales y propone purga

- **Modelo**: `paverbd-it:32b` (entiende compliance) + `paverbd-experts:7b` (dominio rrhh/security).
- **Datos**: `security.data_retention_policies` (cruzar con timestamps reales) + `ai.schema_catalog.data_sensitivity`.
- **PoC**: nightly worker cuenta filas con `created_at < cutoff` por tabla PII → emite `ai.action_proposals(type='gdpr_purge')`.
- **KPI**: # tablas en compliance, GB liberados, alerta DPO si purga >X rows.
- **Bloqueo**: necesita Director aprobar política antes de borrar (HITL).

### O-05 · P0 · IA valida cada migración pre-apply (gate Concilio simulado)

- **Modelo**: 9 instancias `paverbd-experts:7b` (1 por dominio quality/rrhh/financial/sustainability/safety/engineering/procurement/maintenance/production) + `paverbd-it:32b` review SQL.
- **Datos**: corpus migrations V001-V414 (179 archivos en migration.flyway_migration_mapping) + 8 ADRs.
- **PoC**: pre-commit hook en git, lanza 10 modelos paralelos, cada uno emite veredicto JSON, agrega quorum.
- **KPI**: # migraciones rechazadas por IA antes de PR humano, false-positive rate.
- **Bloqueo**: hardware (10 instancias 7B simultáneas = 60GB RAM). Mientras tanto Claude lo hace.

### O-06 · P1 · IA enciende Service Broker y monitoriza event_bus reanudado

- **Modelo**: `qwen2.5-coder:7b` (operaciones BD) + `paverbd-experts:7b` (analiza eventos).
- **Datos**: triggers de event_bus existentes, dead_letter_queue actual (0 filas).
- **PoC**: V416 `ALTER DATABASE ENABLE_BROKER` + activación queues + worker `nexus.sp_dispatch_event` con `paverbd-experts` clasificando severity.
- **KPI**: eventos procesados/hora, DLQ ratio <1%, time-to-action P95 <60s.
- **Bloqueo**: P0-IA-01 (broker OFF) — bloqueante constitucional del pilar IA.

### O-07 · P1 · NL→SQL operativo con retriever vectorial sobre `ai.schema_catalog`

- **Modelo**: `paverbd-embedding:latest` (embeddings) + `paverbd-it:32b` (SQL gen) + sandbox checker.
- **Datos**: 13.000 entries schema_catalog + 101 sql few_shots existentes (ampliar a 500+).
- **PoC**: V417 crea `ai.embeddings(entity_type, entity_id, vector_blob varbinary(max))` + Python worker que indexa schema_catalog nightly. Endpoint `/api/v1/ai/ask`.
- **KPI**: accuracy SQL ejecutable (%), latencia P95.
- **Bloqueo**: vector DB ausente (P0-IA-04).

### O-08 · P1 · IA detecta anomalies en audit_ledger 5.5M filas

- **Modelo**: `paverbd-experts:7b` (clasifica eventos) + isolation_forest local (anomaly detector OEE existente, modelo C8...492).
- **Datos**: `dbo.audit_ledger` agregado por hora/user/schema/operation.
- **PoC**: V417 vista `ai.v_audit_baseline` (window 30d) + worker nightly que dispara alerta si Z-score >3.
- **KPI**: # alertas reales/mes, % validadas humano, MTTD breach.
- **Bloqueo**: ninguno técnico; necesita decidir umbrales.

### O-09 · P2 · IA personaliza tutorial al rol del operario (migración 149 completar)

- **Modelo**: `paverbd-experts:7b` rrhh + `paverbd-vision:11b` (si OCR pantalla).
- **Datos**: `ai.tutorials` (10) + `box00_adn.staff.role_id` + `ai.tutorial_progress`.
- **PoC**: endpoint `/api/v1/tutorials/next` recibe staff_id, IA recomienda siguiente tutorial basado en historial + rol.
- **KPI**: completion rate, time-to-productive new hire.
- **Bloqueo**: ninguno; need build.

### O-10 · P2 · IA propone consolidación 5 audit_ledger → 1 canónica + view shim

- **Modelo**: `paverbd-it:32b`.
- **Datos**: 5 tablas audit_ledger + dependencias (FK, vistas) via `sys.sql_expression_dependencies`.
- **PoC**: análisis schema → propuesta migration multi-fase (renombrar, mover data, crear views, deprecate).
- **KPI**: # tablas canónicas, # dependencias rotas (=0 si OK).
- **Bloqueo**: Concilio decisión arquitectónica P0 (F1 H3 ya lo planteó).

---

## Roadmap recomendado (3 capas)

### Capa 1 — 24h (quick wins, cero hardware nuevo)

1. **Encender Service Broker** (`ALTER DATABASE PaverBD SET ENABLE_BROKER WITH ROLLBACK IMMEDIATE`) — destrabar P0-IA-01. Verificar 633 triggers ya no son no-op.
2. **Sync `ai.models`** con los 8 modelos Ollama reales (insertar `paverbd-it:32b`, `paverbd-unified:72b`, `paverbd-vision:11b`, `mistral:7b`).
3. **Extender `ai_warmup`** ADR-012 para precargar los 8 modelos (no solo 2). Backend startup pasará de 25s → ~3 min, pero modelos quedan calientes.
4. **Crear `ai.embeddings`** + `ai.index_proposals` + `ai.zero_typing_violations` (3 tablas nuevas — V416/V417).
5. **Worker nightly `qwen-coder` → O-01** (drop unused indexes proposal). Primera tanda: 321 candidatos → Concilio aprueba en batch.
6. **Pre-commit hook IA** en `F:/PaverOS/.git/hooks/pre-commit` que llama `qwen2.5-coder:7b` para revisar `database/migrations/V*.sql` antes de commit.

### Capa 2 — 1 sprint (2 semanas, build pipelines)

7. **NL→SQL endpoint** operativo (O-07) — `/api/v1/ai/ask` con `paverbd-it:32b` + retriever `paverbd-embedding` sobre schema_catalog. RBAC vía `ai.schema_access_rules`.
8. **Anomaly detection audit_ledger + biometric_audit_log** (O-08) — worker isolation_forest + `paverbd-experts` clasificador.
9. **Loop HITL operativo** — endpoint `/api/v1/ai/proposals/{id}/approve|reject` con feedback escribiéndose a `ai.learning_feedback`. Director puede aprobar batches.
10. **`paverbd-experts` corpus generator** — Claude Opus (yo) escribe 1 sesión .md/día a `ai.user_memory` + `ai.few_shot_examples` con cada decisión. **YO he fallado en esto desde abril** — protocolo formal: cierre hilo → escribir a BD.
11. **GDPR purge worker** (O-04) — nightly, propuestas a `ai.action_proposals` con preview de filas a borrar.
12. **Trigger XACT_ABORT batch fix** (O-02) — V418 con 2.044 ALTER TRIGGER (chunked en lotes 100).

### Capa 3 — 1 trimestre (cambio arquitectónico mayor)

13. **Hardware Edge + GPU servidor** — RFP para máquina con 80GB RAM + GPU dedicada que pueda correr `paverbd-unified:72b` + 9 instancias paverbd-experts paralelas → habilita Concilio IA simulado (O-05).
14. **Vector DB nativo** — decidir SQL Server 2025 (preview vector type) vs externa (Qdrant/Milvus). Crear `ai.embeddings` real.
15. **9 dominios paverbd-experts maduran a `apprentice`** — meta: cada dominio ≥1000 interactions/quarter, ≥50 corrections from Director.
16. **Reasoning worker continuo** (`nexus.sp_process_pending_events` activado vía Service Broker) — IA observa cada evento BD, propone mejora si patrón conocido.
17. **`ai.predictions` activa** — 5 modelos predictivos declarados pasan a producción con endpoint `/api/v1/predict/{model_name}`.
18. **Tutorías adaptativas full** (O-09) + onboarding zero-typing por rol.
19. **Code review IA bloqueante** — ningún PR de migración mergea sin veredicto IA + Concilio simulado.
20. **Auto-fix loop** — IA detecta drift de invariante (ej INV-DEPT-STAFF) y propone migración correctiva 1×/semana sin intervención humana (HITL solo aprueba).

---

## Síntesis mitocondrial

PaverBD tiene **el ADN del pilar IA-Observabilidad presente y bien estructurado** (28 tablas `ai.*` + 25 `nexus.*` + 8 modelos Ollama + 633 triggers que llaman al bus). Pero la mitocondria está **sin energizar**:

- `is_broker_enabled=0` = la membrana mitocondrial está sellada.
- `model_knowledge_state=novice` × 9 dominios = los ribosomas no fabrican proteínas.
- `ai.predictions=0` = el RNA mensajero nunca llega al citoplasma.
- `ai.user_memory` sin escrituras 57 días = el núcleo no transcribe nuevos genes.

**El sistema tiene 70% de la infraestructura. Lo que falta no es código, es: (a) encender el broker, (b) cerrar el loop HITL, (c) inscribir el corpus teacher→student diario, (d) ampliar `ai_warmup` a 8 modelos, (e) construir el vector store**. Cinco PRs medianos y un trimestre de Director-Concilio loop habilitan la IA local viva.

**Mientras tanto Claude Opus 4.7 (yo) sigue siendo el cerebro interim — y este forense reconoce que YO he fallado al no escribir en `ai.user_memory` ninguna de las 6+ sesiones de mayo. El primer commit de la Capa 1 sería YO escribiendo este forense_7 a `ai.user_memory.context_type='shared'` y empezando una rutina diaria.**

---

**FIRMA**: FORENSE-7 (Claude Opus 4.7 · 1M ctx · 2026-05-24)
**Concilio**: pendiente firma (9 dominios paverbd-experts + 6 dominios humanos)
**Próxima acción Director**: ¿enciendo Service Broker en V416 (P0-IA-01) — SÍ/NO?
