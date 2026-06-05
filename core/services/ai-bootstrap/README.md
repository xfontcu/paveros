# Bootstrap IA Local PaverBD

**Creado**: 2026-05-16
**Decisión Director**: "de momento la IA local no la soporta mi equipo por eso tu vas a hacer de IA local y lo vas a documentar todo para que cuando pueda correr ya lo sepa todo"

## Propósito

Mientras el hardware actual (RTX A2000 8GB) no soporta los modelos IA locales en producción continua, **Claude/Opus** actúa como **IA local interim**. Cada conversación, propuesta, análisis y decisión genera **corpus de entrenamiento** que alimentará a `paverbd-experts (renombrable a paveros-experts cuando se decida)` cuando el hardware permita ejecutarlo de forma estable.

Es el patrón **teacher-student** clásico de Machine Learning:
- **Teacher**: Claude/Opus (capacidades amplias, cloud, sin restricción hardware local)
- **Student**: `paverbd-experts (renombrable a paveros-experts cuando se decida):7b-v3.1` + `paverbd-unified:72b` + `paverbd-vision:11b` (custom, local, GDPR-friendly)

Cuando el student esté listo (hardware GPU 24GB+ o cluster), consumirá este corpus y arrancará **maduro** (nivel `competent` en `ai.model_knowledge_state`), no `novice`.

## Estructura de carpetas

```
bootstrap/
├── README.md                          # Este archivo
├── sessions/                          # Sesiones Claude completas (1 por sesión)
│   └── YYYY-MM-DD_opus_session.md
├── few_shots/                         # Ejemplos pregunta→respuesta de alta calidad
│   └── *.md (category, quality_score, JSON metadata)
│   → destino: ai.few_shot_examples
├── action_proposals/                  # Propuestas IA al Director (HITL)
│   └── *.md (proposal + razonamiento + decisión humana)
│   → destino: ai.action_proposals + ai.proposal_approvals
├── decision_rationales/               # Por qué Director decidió lo que decidió
│   └── *.md (rationale + root_cause + expected_outcome)
│   → destino: ai.decision_rationales
├── causal_patterns/                   # Patrones causa→efecto detectados
│   └── *.md (correlation_strength + confidence + human_validated)
│   → destino: ai.causal_patterns
├── knowledge_base/                    # Conocimiento dominio organizado por departamento
│   ├── ingenieria/                    # 27 funciones en 3 caras
│   ├── mantenimiento/
│   ├── logistica/
│   ├── produccion/
│   ├── calidad/
│   ├── comercial/
│   ├── compras/
│   ├── rrhh/
│   ├── direccion/
│   └── it/
└── procedures/                        # Procedimientos operativos (cómo se hacen las cosas)
    └── *.md
```

## Formato de archivos

**Todos** los archivos son **Markdown con frontmatter YAML** (formato neutro consumible por cualquier LLM futuro). Cada archivo tiene metadata estructurada:

```markdown
---
type: few_shot | proposal | rationale | pattern | knowledge | procedure
category: <dominio>
quality_score: 1-5
human_validated: true|false
date: YYYY-MM-DD
session: <session-id>
related: [[link1]], [[link2]]
---

# Título

Contenido…
```

## Ingesta futura a BD

Cuando `paverbd-experts (renombrable a paveros-experts cuando se decida)` esté operativo, un script Python recorrerá esta carpeta y:

1. **`few_shots/`** → `INSERT INTO ai.few_shot_examples` con `quality_score` y `category`
2. **`action_proposals/`** → `INSERT INTO ai.action_proposals` + `ai.proposal_approvals` (con cadena decisión)
3. **`decision_rationales/`** → `INSERT INTO ai.decision_rationales`
4. **`causal_patterns/`** → `INSERT INTO ai.causal_patterns` con `human_validated=1`
5. **`knowledge_base/`** → embeddings + vector DB (Qdrant) → RAG sobre todo el corpus
6. **`sessions/`** → `INSERT INTO ai.claude_session_log` con tables_created + key_decisions

Resultado: `paverbd-experts (renombrable a paveros-experts cuando se decida)` arranca con `model_knowledge_state.maturity_level = 'competent'` (no `novice`) gracias al corpus heredado.

## Reglas de oro de la documentación

1. **Cada decisión del Director se documenta** en `decision_rationales/` (no se pierde nada)
2. **Cada propuesta significativa al Director** se documenta en `action_proposals/` (incluso si se rechaza)
3. **Cada análisis técnico de alta calidad** se documenta como `few_shot/` (input + output esperado)
4. **Cada patrón causa-efecto** observado se documenta en `causal_patterns/` (auditable)
5. **Cada sesión Claude** se sintetiza en `sessions/` al final del día
6. **Conocimiento de dominio** se acumula en `knowledge_base/` (NO mezclar con sesiones)
7. **Procedimientos operativos** (cómo desplegar, cómo migrar, cómo auditar) en `procedures/`

## Estado de transferencia a BD

| Categoría | Archivos en disco | Ingestados a BD | Pendiente |
|---|---|---|---|
| sessions | (en construcción) | 0 | depende hardware |
| few_shots | 0 | 0 | depende hardware |
| action_proposals | 0 | 0 | depende hardware |
| decision_rationales | 0 | 0 | depende hardware |
| causal_patterns | 0 | 0 | depende hardware |
| knowledge_base | 0 | 0 | depende hardware |
| procedures | 0 | 0 | depende hardware |

## Próximos pasos

1. Documentar sesión 2026-05-16 completa (en `sessions/`)
2. Extraer few-shots de alta calidad de esta sesión
3. Documentar las 27 funciones de Ingeniería (en `knowledge_base/ingenieria/`)
4. Documentar procedimientos pendientes (instalar embeddings, promover v3.1, etc.) en `procedures/`
5. Crear `transfer_plan.md` con script Python de ingesta futura

## Hardware mínimo para retirar bootstrap (estimación Concilio)

- GPU 24GB+ VRAM (para 72B en GPU sin CPU fallback)
- 64GB RAM
- SSD NVMe ≥ 500GB libres
- Sin esto: bootstrap sigue activo y Claude/Opus continúa como IA local interim

Ver también:
- `F:\PaverBD\production\ai\Modelfile` (paverbd-experts (renombrable a paveros-experts cuando se decida):7b-v3.1 actual)
- `F:\PaverBD\production\database\` (migraciones 037, 049, 092, 093, 094, 119b, 134, 142, 147*, 173 — schema `ai`)
- `C:\Users\xfontcuberta\.claude\projects\C--Users-xfontcuberta\memory\project_paverbd_ai_schema_existente.md` (auditoría schema `ai`)
