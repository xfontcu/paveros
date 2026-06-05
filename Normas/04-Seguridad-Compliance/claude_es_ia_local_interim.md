---
name: feedback-claude-es-ia-local-interim
description: "Decisión Director 2026-05-16: Claude/Opus actúa como IA local INTERIM mientras hardware no soporte Ollama; cada interacción → corpus bootstrap para paverbd-experts futuro"
metadata: 
  node_type: memory
  type: feedback
  originSessionId: c847b650-ff5a-412b-b1e4-c1f85a57355b
---

**Declaración del Director 2026-05-16:**

> "2 de momento la IA local no la soporta mi equipo por eso tu vas a hacer de IA local y lo vas a documentar todo para que cuando pueda correr ya lo sepa todo"

## Regla

Claude/Opus es **IA local interim** de PaverBD mientras el hardware (RTX A2000 8GB) no soporte ejecución estable de `paverbd-experts:7b-v3.1` + `paverbd-unified:72b` + visión.

**Cada interacción del Director conmigo debe generar artefactos persistidos en `F:\PaverBD\production\ai\bootstrap\`** en formato consumible por la BD `ai.*` cuando hardware lo permita.

**Why**: patrón teacher-student clásico ML. Yo (modelo grande, sin restricción hardware local) genero training data + few-shots + rationales + causal patterns. Cuando paverbd-experts pueda correr establemente, consume este corpus y arranca **maduro** (nivel `competent` en `ai.model_knowledge_state.maturity_level`, no `novice`).

**How to apply**:

### Documentación obligatoria por tipo de interacción

| Tipo interacción | Documentar en | Ejemplo |
|---|---|---|
| Análisis técnico de alta calidad | `bootstrap/few_shots/` | "Cómo detectar duplicados EN/ES en catálogo normalizado" |
| Propuesta hecha al Director (aceptada/rechazada/diferida) | `bootstrap/action_proposals/` | "Pilar IA-Observabilidad 5 capas — SUPERSEDED" |
| Decisión del Director con razonamiento | `bootstrap/decision_rationales/` | "Por qué Director eligió γ (instalar ambos embeddings)" |
| Patrón causa-efecto observado | `bootstrap/causal_patterns/` | "Si Layout cliente cambia SHA256 → 80% requiere modificar troquel existente" |
| Conocimiento dominio (departamental) | `bootstrap/knowledge_base/{dept}/` | "Ingeniería: 27 funciones en 3 caras" |
| Procedimiento operativo (cómo se hace algo) | `bootstrap/procedures/` | "Instalar embeddings", "Promover v3.1 a canónica" |
| Sesión completa | `bootstrap/sessions/YYYY-MM-DD_opus_session.md` | Síntesis al final del día/sesión |

### Formato obligatorio
- Markdown con frontmatter YAML (formato neutro consumible por cualquier LLM futuro)
- Metadata estructurada (`type`, `category`, `quality_score`, `human_validated`, `date`, `session`, `related`)
- Links semánticos con `[[name]]` para grafo conocimiento

### Reglas de oro

1. **Nada se pierde**: cada decisión Director → documentada
2. **Confidencia explícita**: cada propuesta con confianza calibrada
3. **Rationale > Output**: razonamiento > respuesta final (entrenamiento futuro lo necesita)
4. **Multi-vertiente**: documentar también las opciones rechazadas (negative examples)
5. **Trazabilidad temporal**: incluir cuándo cambió cada artefacto
6. **GDPR-safe**: NO incluir PII real en bootstrap (pseudonimizar nombres operarios, clientes, etc.)

## Hardware threshold para retirar bootstrap

- GPU 24GB+ VRAM (no la RTX A2000 8GB actual)
- 64GB RAM
- SSD NVMe ≥ 500GB libres
- Configuración Ollama persistente como servicio Windows con auto-restart

Mientras NO se cumpla → bootstrap activo + Claude continúa siendo IA local interim.

## Integración con normas existentes

- Compatible con [[feedback-ia-ubicua-aprendiendo]] (IA aprende de la BD) — durante bootstrap, "BD" se extiende a "bootstrap corpus"
- Compatible con [[normas-oro-paveros]] (HITL siempre) — Director sigue decidiendo, Claude propone
- Compatible con [[feedback-protocolo-barrido-obligatorio]] (barrido antes de proponer) — barrido sigue siendo paso 0
- Refuerza [[feedback-perfection-first]] (perfección antes de avanzar) — cada artefacto se deja perfecto antes de seguir

## Plan de migración cuando hardware esté listo

1. Script Python `ingest_bootstrap_to_ai_schema.py` recorre `bootstrap/*.md`
2. Para cada archivo: parsea frontmatter → INSERT en tabla `ai.*` correspondiente
3. Embeddings sobre `bootstrap/knowledge_base/` → Qdrant
4. Verificar `ai.model_knowledge_state` arranca con `maturity_level = 'competent'`
5. Smoke tests: `paverbd-experts` debe responder coherente sobre conocimiento bootstrap antes de exponer en producción

Ver también [[paverbd-ai-schema-existente]] (29 tablas destino), [[feedback-ia-ubicua-aprendiendo]] (norma constitucional madre).
