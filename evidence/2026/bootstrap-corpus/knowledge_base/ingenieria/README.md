---
type: knowledge_base_index
category: ingenieria
quality_score: 3
human_validated: false
status: PROVISIONAL_superseded_by_legacy_audit_2026_05_16
date: 2026-05-16
session: c847b650-ff5a-412b-b1e4-c1f85a57355b
warning: "Este README y los archivos 00-03 que enlaza fueron escritos ANTES de barrido completo de `F:/PaverBD/production/`. El Director detectó la omisión: hay docs legacy críticos (PROMPT_Definicion_Troquel, DEFINICION_DATOS_COMPONENTES, BIBLIA_MECANIZADOS_V26, BIBLIA_MANTENIMIENTO_TROQUELES_V26, Caja16_TALLER_GMAO, 16 motores MC-* que tocan Ingeniería, etc.) que no consideré. Reincidencia #4 norma [[feedback-explorar-corpus-existente]]. Estos archivos quedan como BORRADOR hasta reescritura post-auditoría."
related: [[00_modelo_organizativo]], [[01_oficina_tecnica]], [[02_taller_utillajes]], [[03_metrologia_calibracion]], [[04_codificacion_MDCT]], [[05_workflow_diseno_troquel]], [[06_workflow_lista_recambios]], [[07_ia_local_aplicada]], [[08_gaps_bd_ingenieria]]
---

# ⚠️ DOCUMENTO PROVISIONAL — SUPERSEDED PENDIENTE REESCRITURA

Ver warning en frontmatter. Conserva valor como borrador inicial pero NO usar como fuente autoritativa hasta auditoría completa de docs legacy en `F:/PaverBD/production/`.

---


# Departamento de Ingeniería — Corpus de conocimiento

**Fuente primaria**: Manual MDCT v6.3 + diálogo Director↔Opus 2026-05-16
**Aprobado**: Director Xavier Fontcuberta
**Destino BD**: `ai.few_shot_examples` + `ai.causal_patterns` + embeddings → Qdrant (cuando Qdrant esté instalado)

## Identidad del Departamento

**Ingeniería de PaverOS es el ÚNICO departamento COMPARTIDO entre las 3 empresas operativas** (Páver, Relem, Fontime). Todos los demás departamentos (Mantenimiento, Producción, Calidad, Comercial, Compras, RRHH, Logística) son propios de cada empresa.

Ver [[00_modelo_organizativo]] para implicaciones RLS.

## Tres caras del Departamento

```
INGENIERÍA (compartida Páver + Relem + Fontime)
├── CARA 1 — OFICINA TÉCNICA (CAD + escritorio)        → ver [[01_oficina_tecnica]]
│   └── 26 funciones (F1-F11 explícitas MDCT + FA-FO genéricas Páver)
├── CARA 2 — TALLER DE UTILLAJES DE CONTROL            → ver [[02_taller_utillajes]]
│   └── 3 funciones (F27.1 diseño + F27.2 fabricación + F27.3 liberación)
└── CARA 3 — METROLOGÍA Y CALIBRACIÓN                  → ver [[03_metrologia_calibracion]]
    └── 4 funciones (F27.4 MSA + F27.5 calibración periódica + F27.6 plan + F27.7 reparación)
```

**Total**: 33 funciones organizadas en 3 caras.

## Núcleo Fase 1 — Recambios

La función **F9 (consensuar lista de recambios — MDCT 4.3.36)** es el **CORAZÓN DEL DESPLIEGUE FASE 1**. Toda la BD existe hoy para soportar este flujo.

Ver [[06_workflow_lista_recambios]] para el workflow detallado.

## Codificación oficial (deuda crítica)

**Spec MDCT 4.2.6** declara codificación obligatoria: `POSICIÓN-Nº TROQUEL-REVISIÓN-LOTE DE FABRICACIÓN`.

**Realidad BD**: 4 codificaciones coexisten, NINGUNA cumple la spec. Auditoría OEM lo detectaría.

Ver [[04_codificacion_MDCT]] para detalles + estrategia migración.

## Workflow end-to-end Diseño Troquel

RFQ → Cotización → Adjudicación → Planificación → Layout → Pre-proyecto → Construcción proveedor → Buy off proveedor → Recepción Páver → Try out 2000 piezas → Aceptación.

Ver [[05_workflow_diseno_troquel]] para detalle de cada fase.

## IA local en Ingeniería

Mapa IA→tarea con 8 modelos Ollama + 5 Quick Wins priorizados.

Ver [[07_ia_local_aplicada]] para mapa completo.

## Gaps de BD detectados

5 gaps reales verificados que bloquean la "BD perfecta" para Ingeniería:

1. Utillajes de control NO modelados (Cara 2+3 vacía)
2. Calibración solo para máquinas, no utillajes
3. RAG sin vector DB (norma constitucional IA ubicua violada)
4. Codificación 4 formatos divergentes vs spec MDCT
5. Documentación interna mínima (manual MDCT es spec proveedores, no interno)

Ver [[08_gaps_bd_ingenieria]] para acciones correctivas.

## Tablas BD relevantes (descubiertas)

| Schema.Tabla | Función |
|---|---|
| `engineering.dies` | Troqueles |
| `engineering.die_revisions` | Revisiones troquel (rev A/B sync VISI) |
| `engineering.die_components` | Componentes del troquel |
| `engineering.products` | Piezas (output del troquel) |
| `engineering.product_versions` | Versionado piezas con `plano_file_path` + `plano_sha256` + `tolerances_json` |
| `engineering.customers` | 47 clientes seed (customer_type: OEM/Tier1/Tier2) |
| `engineering.external_projects` | Troqueles fabricados externamente |
| `engineering.cam_templates` | Plantillas CAM |
| `master.normalized_components` | Catálogo normalizados (deuda EN/ES) |
| `commercial.dna_match_*` | Algoritmo similitud troqueles (heredar costes) |
| `commercial.quotations` | Cotizaciones con `won_lost_*` feedback IA |
| `maintenance.calibration_results` | Calibración (solo máquinas) |
| `quality.amfe_documents` | FMEA (control cambios IATF) |
| `quality.control_plans` | Planes control pre_serie/producción |
| `quality.spc_measurements` | Mediciones SPC dimensionales |
| `quality.non_conformances` | NCR con flujo 8D |
| `ai.action_proposals` | **Propuestas IA HITL** (núcleo activación) |
| `ai.causal_patterns` | Patrones causa-efecto detectados |
| `ai.document_analysis_tasks` | Análisis docs (cubre Caso 4 RFQ + Caso 5 planos) |
| `ai.vision_inspections` | Inspección visual industrial |
| `ai.vision_defect_patterns` | Catálogo defectos autoaprendido |

## Cómo consumir este corpus

1. **Lectura humana**: empezar por este README → seguir links semánticos `[[...]]`
2. **Ingesta BD (futura)**: script Python recorre estos archivos → INSERT en `ai.*` tables
3. **Embeddings**: cuando Qdrant esté operativo, indexar TODOS los archivos `.md` de esta carpeta + `bootstrap/` entero
4. **RAG**: paverbd-experts consulta este corpus para responder preguntas Ingeniería con base sólida

## Versionado y mantenimiento

- Este corpus se **actualiza** cada vez que el Director aporta nuevo conocimiento de Ingeniería
- Cada cambio significativo → nueva sesión en `bootstrap/sessions/`
- Vista incremental: ver `git log` de esta carpeta si se versiona

## Estado validación humana

- [x] 27 funciones MDCT confirmadas por Director 2026-05-15
- [x] 3 caras del Departamento confirmadas por Director 2026-05-16 (función 27 añadida)
- [x] Codificación oficial MDCT validada contra archivo manual
- [ ] FA-FO (15 funciones genéricas Páver) — confirmadas por Director pero PENDIENTE matizar cuáles delega
- [ ] Workflow end-to-end — escrito por Opus, PENDIENTE validación Director punto por punto
- [ ] Gaps BD — verificados con agentes Sonnet/Haiku, PENDIENTE plan de cierre

Ver también [[../../../sessions/2026-05-16_opus_session.md]] (sesión origen completa).
