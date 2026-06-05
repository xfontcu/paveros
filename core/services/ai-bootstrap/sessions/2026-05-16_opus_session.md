---
type: session
session_id: c847b650-ff5a-412b-b1e4-c1f85a57355b
model: claude-opus-4-7
date_start: 2026-05-15
date_end: 2026-05-16
director: Xavier Fontcuberta
key_decisions_count: 7
tables_created: 0
endpoints_created: 0
pages_created: 0
migrations_executed: 0
artifacts_generated: 12
mood: descubrimiento_masivo + 3_reincidencias + bootstrap_strategy
---

# Sesión Claude/Opus 2026-05-15 / 2026-05-16

## Resumen ejecutivo

Sesión larga centrada en **construir la visión arquitectónica de IA local en PaverBD**, con 3 grandes hallazgos:

1. **27 funciones del Departamento de Ingeniería en 3 caras** (oficina técnica + taller utillajes + metrología)
2. **Norma constitucional**: IA local debe estar presente en TODAS las acciones de la BD, aprender, proponer mejoras
3. **TRES reincidencias en 24h** descubriendo que la BD ya tiene mucha infraestructura IA construida (schema `ai` con 29 tablas, commercial.dna_match_*, engineering.product_versions.plano_sha256)

## Decisiones del Director (cronológicas)

### Decisión 1 — Trabajo en equipo Opus+Sonnet+Haiku+47 expertos
"podemos seguir donde lo dejamos, trabajando en equipo con opus, sonnet, haiku y los 47 expertos de la bd?"
→ Confirmado patrón de trabajo previo

### Decisión 2 — Pausar SQL, hablar a fondo de la BD
"que te parece si seguimos hablando de la bd, en todos sus departamentos antes de escribir una sola linea de sql"
→ Cambio prioridad: visión antes que implementación

### Decisión 3 — Función 27 confirmada
"ingenieria tiene todas esas funciones, más el diseño y fabricación de los utillajes de control para las piezas que fabrican los troqueles"
→ Ingeniería = 3 caras (oficina + taller + metrología)

### Decisión 4 — IA local ubicua aprendiendo (CONSTITUCIONAL)
"la IA local tiene que estar presente en todas las acciones de la BD, tiene que aprender de la Bd para poder realizar propuestas de mejora"
→ Nuevo pilar constitucional [[normas-oro-paveros]]

### Decisión 5 — Casos de uso prioritarios IA
"la idea es que pueda hacer propuesta de presupuestos de layout, detectar cambios en los planos de los clientes"
→ Caso 4 (presupuesto Layout) + Caso 5 (detección cambios planos)

### Decisión 6 — Cerrar 3 preguntas Ollama
"1 si, 2 de momento la IA local no la soporta mi equipo por eso tu vas a hacer de IA local y lo vas a documentar todo para que cuando pueda correr ya lo sepa todo 3 si"
→ Embeddings: SÍ instalar / Servidor: CLAUDE ES IA LOCAL INTERIM + bootstrap todo / Versiones: SÍ promover v3.1

### Decisión 7 — Cierre lo abierto
"vamos a cerrar lo que tenemos abierto, antes me has hecho 3 preguntas"
→ Disciplina perfección antes de avanzar [[feedback-perfection-first]]

## Hallazgos técnicos clave

### Hallazgo 1 — Manual MDCT v6.3
Spec contractual proveedores con codificación oficial `POSICIÓN-TROQUEL-REVISIÓN-LOTE` que NINGUNA de las 4 codificaciones BD cumple. Deuda crítica IATF.

### Hallazgo 2 — Schema `ai` con 29 tablas
La BD tiene una plataforma IA completa creada en 10 migraciones marzo-abril 2026:
- HITL completo (action_proposals + proposal_approvals + learning_feedback + model_knowledge_state)
- Razonamiento causal (decision_rationales + causal_patterns con human_validated)
- 5 niveles madurez modelo (novice → apprentice → competent → proficient → expert)
- Visión industrial autoaprendida (vision_inspections + vision_defect_patterns)
- SQL Sandbox seguro con risk_level
- M365 OAuth2 + Copilot audit one-way
- Few-shot learning + drift detection
- Predictivos (machine_health, die_failure, operator_fatigue)
- Document analysis tasks

### Hallazgo 3 — `commercial.dna_match_*` ya existe
Algoritmo "buscar troqueles similares + heredar costes" YA implementado en BD.
Tablas: `commercial.dna_match_criteria`, `commercial.dna_match_results`, `commercial.quotations.dna_match_die_id`.
Solo falta IA local que lo USE + UI.

### Hallazgo 4 — `engineering.product_versions.plano_sha256` ya existe
Versionado planos cliente con SHA256 ya implementado.
Falta: pipeline IA que detecte cambios SHA256 + clasifique delta + analice impacto.

### Hallazgo 5 — Stack Ollama (8 modelos, 125GB en disco)
- paverbd-experts:7b-v3.1 (custom, base qwen-coder)
- paverbd-experts:7b (legacy, a retirar)
- paverbd-unified:72b
- qwen2.5:72b
- qwen2.5-coder:7b
- mistral:7b
- llama3.2-vision:latest
- paverbd-vision:11b
Hardware: RTX A2000 8GB → insuficiente para 72B (CPU fallback 5-10s/consulta)
Servidor Ollama actualmente CAÍDO (puerto 11434 sin respuesta)

### Hallazgo 6 — Gaps reales verificados (5)
1. Vector DB + embeddings (sin Qdrant, sin nomic, sin bge-m3)
2. Mecanismo desaprendizaje automático sobre `ai.causal_patterns`
3. SLA latencia por context_type (300s default es absurdo)
4. Worker refresh tokens M365
5. 4 conectores Python (RFQ listener + diff planos + DNA Match→IA + won/lost→learning_feedback)

## Aprendizajes meta (3 reincidencias en 24h)

### Reincidencia 1 — ADR-003 sobre audit
Propuse rediseño completo audit sin saber que `nexus.change_log` ya era canónica (AUDIT_TRAIL_ARCHITECTURE.md 15-abr).

### Reincidencia 2 — Pilar IA-Observabilidad
Propuse 5 capas sin saber que schema `ai` con 29 tablas ya implementaba 95% del pilar.

### Reincidencia 3 — Caso Layout + Planos cliente
Propuse 12 tablas sin saber que 8 ya existían (commercial.dna_match_*, engineering.product_versions.plano_sha256, etc).

**Lección consolidada en [[feedback-protocolo-barrido-obligatorio]]**: antes de proponer cualquier arquitectura nueva, barrido 5 fases obligatorio del schema BD.

## Artefactos generados en esta sesión

| # | Artefacto | Path |
|---|---|---|
| 1 | Memoria: 27 funciones Ingeniería | `memory/project_paverbd_ingenieria_funciones.md` |
| 2 | Memoria: IA local en Ingeniería | `memory/project_paverbd_ia_local_ingenieria.md` |
| 3 | Memoria: IA ubicua (norma constitucional) | `memory/feedback_ia_ubicua_aprendiendo.md` |
| 4 | Memoria: Pilar IA-Observabilidad (SUPERSEDED) | `memory/project_paverbd_pilar_ia_observabilidad.md` |
| 5 | Memoria: Schema `ai` existente | `memory/project_paverbd_ai_schema_existente.md` |
| 6 | Memoria: Commercial+Engineering existente | `memory/project_paverbd_commercial_engineering_existente.md` |
| 7 | Memoria: Protocolo barrido obligatorio | `memory/feedback_protocolo_barrido_obligatorio.md` |
| 8 | Norma constitucional reforzada (reincidencias) | `memory/feedback_explorar_corpus_existente.md` |
| 9 | Bootstrap README | `F:/PaverBD/production/ai/bootstrap/README.md` |
| 10 | Esta sesión documentada | `F:/PaverBD/production/ai/bootstrap/sessions/2026-05-16_opus_session.md` |
| 11 | Procedimiento embeddings (pendiente) | `F:/PaverBD/production/ai/bootstrap/procedures/instalar_embeddings.md` |
| 12 | Procedimiento promoción v3.1 (pendiente) | `F:/PaverBD/production/ai/bootstrap/procedures/promover_v31_retirar_legacy.md` |

## Hitos adicionales del día (extensión 2026-05-16 tarde)

### Hito A — Norma constitucional descubierta: PaverOS ≠ PaverBD
Director clarifica: PaverOS = NUEVA BD (mejora de PaverBD), no parche. Persistido en `feedback_paveros_vs_paverbd_constitutional.md`. Marco mental reformulado.

### Hito B — Dominio Recambios documentado completo
Bootstrap `knowledge_base/recambios/` con 7 archivos verificados:
- README + 00_inventario + 01_modelo + 02_disparadores + 03_motores + 04_grietas + 05_patrones + 06_decisiones

### Hito C — Análisis Destructivo Fase 02 leído + sintetizado
11 críticas Concilio 45 expertos sobre Caja 16 Recambios. Persistidas como mejoras PaverOS.

### Hito D — Confirmación: PaverBD tiene 70% recambios construido
15 tablas + 17 módulos backend + 35 endpoints + 2 motores predictivos + 8 estados MC-17. PaverOS hereda + corrige 3 grietas reales.

### Hito E — Carpeta `lessons_learned/` creada en bootstrap
Estructura: grietas / patrones_heredables / antipatrones_evitar / ambiguos.

## Tareas pendientes próxima sesión

1. Conversación de departamentos restantes (Mantenimiento, Logística, Producción, Calidad, Comercial, Compras, RRHH, Dirección, IT) — pausada por descubrimiento masivo
2. Auditoría Fase 0: qué tablas `ai.*` tienen datos reales vs vacías
3. Decidir: hardware upgrade (GPU 24GB+) o seguir con bootstrap Claude indefinido
4. Investigar 2 dudas pendientes: ¿dónde vive clave Fernet de `ai.m365_tokens`? + ¿quién mantiene `Check List` MDCT?
5. ADR-005 audit consolidación (post bootstrap suficiente conocimiento)
6. Caso utillajes de control: crear `engineering.control_fixtures` + `metrology.*` (Cara 2+3 Ingeniería)
7. Rescatar "Ley del Vínculo de Calibración" en legacy

## Próxima sesión: pregunta primera al Director

Tras este descubrimiento masivo, mi recomendación para próxima sesión:
> "¿Continuamos conversación departamentos (Mantenimiento siguiente) o priorizamos auditoría Fase 0 del schema `ai` para entender qué está vivo vs muerto?"

Ver también [[memory/MEMORY.md]] (índice memoria Opus completo).
